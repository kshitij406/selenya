import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/contraception.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/limits.dart';
import '../../domain/taxonomy.dart';
import '../components/basics.dart';
import '../components/dialogs.dart';
import '../components/health.dart';
import '../theme.dart';
import 'onboarding.dart' show DateRow;

final _methods = [
  for (final entry in contraceptionMethodLabels.entries)
    if (!const {'none', 'unknown', 'prefer-not-to-say'}.contains(entry.key))
      entry,
];
const _firstMethod = 'combined-pill-patch-ring';

String _nameOf(ContraceptionRegimen entry) {
  final product = entry.productName;
  return '${contraceptionMethodLabels[entry.method] ?? ''}'
      '${product == null || product.isEmpty ? '' : ' — $product'}';
}

/// A dated history of contraception methods and medication.
class ContraceptionScreen extends ConsumerStatefulWidget {
  const ContraceptionScreen({super.key});

  @override
  ConsumerState<ContraceptionScreen> createState() =>
      _ContraceptionScreenState();
}

class _ContraceptionScreenState extends ConsumerState<ContraceptionScreen> {
  final _product = TextEditingController();
  final _renewal = TextEditingController(
    text: '${contraceptionRenewalDays[_firstMethod]}',
  );
  final _notes = TextEditingController();
  String _method = _firstMethod;
  late String _startDate = ref.read(todayProvider);
  String? _error;

  @override
  void dispose() {
    _product.dispose();
    _renewal.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _pickMethod(String? method) {
    if (method == null) return;
    setState(() => _method = method);
    _renewal.text = '${contraceptionRenewalDays[method] ?? ''}';
  }

  Future<void> _add() async {
    setState(() => _error = null);
    if (_startDate.isEmpty) {
      setState(() => _error = 'Add a start date.');
      return;
    }
    final days = int.tryParse(_renewal.text);
    if (limitError('renewalDays', days) case final problem?) {
      setState(() => _error = problem);
      return;
    }
    final product = _product.text.trim();
    final notes = _notes.text.trim();
    final store = ref.read(storeProvider);
    final saved = await trySave(
      context,
      () => store.addContraceptionRegimen({
        'method': _method,
        'productName': product.isEmpty ? null : product,
        'startDate': _startDate,
        'renewalIntervalDays': days,
        'nextRenewalDate': days != null && days > 0
            ? addDays(_startDate, days)
            : null,
        'notes': notes.isEmpty ? null : notes,
      }),
    );
    if (!saved || !mounted) return;
    _product.clear();
    _notes.clear();
  }

  Future<void> _delete(ContraceptionRegimen entry) async {
    final sure = await confirmDialog(
      context,
      title: 'Delete this entry?',
      message:
          '${_nameOf(entry)} will be removed from your history. This cannot be undone. If you stopped using it, choose End instead.',
      confirm: 'Delete',
      danger: true,
    );
    if (!sure || !mounted) return;
    final store = ref.read(storeProvider);
    await trySave(context, () => store.deleteContraceptionRegimen(entry.id));
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = ref.watch(partnerViewProvider).active;
    final today = ref.watch(todayProvider);
    final entries = ref.watch(regimensProvider).value ?? const [];
    bool ended(ContraceptionRegimen entry) =>
        entry.endDate?.isNotEmpty ?? false;
    final active = [...entries.where((entry) => !ended(entry))];
    final past = [...entries.where(ended)];
    final locale = Localizations.localeOf(context).toString();
    final store = ref.read(storeProvider);
    String short(String date) => formatShort(date, locale);
    Widget delete(ContraceptionRegimen entry) => _ChipButton(
      'Delete',
      label: 'Delete entry',
      onTap: () => _delete(entry),
    );

    return HealthPage(
      title: 'Contraception & medication',
      backLabel: 'Close',
      children: [
        HealthHero(
          kicker: 'Regimen history',
          title: "Track what you're on, and since when.",
          children: [
            const SizedBox(height: 12),
            Text(
              'A dated record of method, start/stop, and renewal timing — '
              'separate from the per-day adherence notes in your daily log.',
              style: healthLede,
            ),
          ],
        ),
        HealthPanel(
          title: 'Current',
          aside: '${active.length} active',
          children: [
            if (active.isEmpty)
              Text('No active regimen recorded.', style: AppText.muted),
            for (final (index, entry) in active.indexed)
              _RegimenRow(
                name: _nameOf(entry),
                details: [
                  'Since ${short(entry.startDate)}'
                      '${entry.nextRenewalDate == null ? '' : ' · next renewal ${short(entry.nextRenewalDate!)}'}',
                  if (entry.notes case final notes? when notes.isNotEmpty)
                    notes,
                ],
                alignTop: true,
                last: index == active.length - 1,
                actions: readOnly
                    ? const []
                    : [
                        _ChipButton(
                          'End',
                          onTap: () => trySave(
                            context,
                            () => store.updateContraceptionRegimen(entry.id, {
                              'endDate': today,
                            }),
                          ),
                        ),
                        delete(entry),
                      ],
              ),
          ],
        ),
        if (readOnly)
          const HealthNote(partnerReadOnlyText)
        else
          HealthPanel(
            title: 'Add a regimen',
            children: [
              _form(today),
              if (_error case final error?) _ErrorText(error),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: HealthAction('Add regimen', onTap: _add),
              ),
            ],
          ),
        if (past.isNotEmpty)
          HealthPanel(
            title: 'Past',
            aside: '${past.length}',
            children: [
              for (final (index, entry) in past.indexed)
                _RegimenRow(
                  name: _nameOf(entry),
                  details: [
                    '${short(entry.startDate)} – ${short(entry.endDate!)}',
                  ],
                  last: index == past.length - 1,
                  actions: [if (!readOnly) delete(entry)],
                ),
            ],
          ),
        const HealthNote(
          'Stored locally, encrypted at rest, same as the rest of your data. '
          'Reports use this history to interpret bleeding patterns by era '
          'rather than only your current setting.',
        ),
      ],
    );
  }

  Widget _form(String today) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      AppField(
        label: 'Method',
        child: DropdownButtonFormField<String>(
          initialValue: _method,
          isExpanded: true,
          itemHeight: null,
          style: AppText.sans(16),
          // The closed field is one line high; the open list can wrap.
          selectedItemBuilder: (_) => [
            for (final entry in _methods)
              Text(entry.value, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
          items: [
            for (final entry in _methods)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: _pickMethod,
        ),
      ),
      AppField(
        label: 'Product name (optional)',
        child: TextField(
          controller: _product,
          style: AppText.sans(16),
          decoration: const InputDecoration(
            hintText: 'e.g. brand or generic name',
          ),
        ),
      ),
      DateRow(
        label: 'Start date',
        value: _startDate,
        last: today,
        today: today,
        onChanged: (date) => setState(() => _startDate = date),
      ),
      AppField(
        label: 'Renewal interval, days (optional)',
        child: TextField(
          controller: _renewal,
          style: AppText.sans(16),
          keyboardType: TextInputType.number,
          // Longer numbers would push the renewal date out of range.
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          decoration: const InputDecoration(
            hintText: 'e.g. 28 for pill/patch/ring, 90 for injection',
          ),
        ),
      ),
      AppField(
        label: 'Notes (optional)',
        child: TextField(controller: _notes, style: AppText.sans(16)),
      ),
    ],
  );
}

class _RegimenRow extends StatelessWidget {
  const _RegimenRow({
    required this.name,
    required this.details,
    required this.actions,
    required this.last,
    this.alignTop = false,
  });
  final String name;
  final List<String> details;
  final List<Widget> actions;
  final bool last;
  final bool alignTop;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 54),
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: AppColors.lineSoft)),
    ),
    child: Row(
      crossAxisAlignment: alignTop
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: AppText.sans(13, weight: 700, color: AppColors.ink800),
              ),
              for (final line in details)
                Text(
                  line,
                  style: AppText.sans(
                    12,
                    weight: 650,
                    color: AppColors.ink500,
                    height: 1.55,
                  ),
                ),
            ],
          ),
        ),
        // Lets the two buttons stack when text is large.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 170),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: actions,
          ),
        ),
      ],
    ),
  );
}

/// Looks like a chip but acts once, so it has no on or off state.
class _ChipButton extends StatelessWidget {
  const _ChipButton(this.text, {required this.onTap, this.label});
  final String text;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label ?? text,
    excludeChildSemantics: true,
    scale: 0.96,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 39),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xC7FFFDF9),
        border: Border.all(color: AppColors.lineMedium),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          text,
          style: AppText.sans(13, weight: 650, color: AppColors.ink800),
        ),
      ),
    ),
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F3),
        border: Border.all(color: const Color(0x2EB1304D)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: AppText.sans(
          11,
          weight: 700,
          color: const Color(0xFF8D2942),
          height: 1.4,
        ),
      ),
    ),
  );
}
