// Contraception and medicine: what is used now, what was used before, and
// adding, ending and deleting entries.
import 'package:collection/collection.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/health_store.dart';
import '../../domain/contraception.dart';
import '../../domain/engine/prediction_context.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/limits.dart';
import '../../domain/setting_keys.dart';
import '../../domain/taxonomy.dart';
import '../components/dialogs.dart';
import '../design/grow_route.dart';
import '../design/info.dart';
import '../design/buttons.dart';
import '../design/closing_rows.dart';
import '../design/card.dart';
import '../design/fields.dart';
import '../design/glyphs.dart';
import '../design/loading.dart';
import '../design/note.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'settings_actions.dart';

final _methods = [
  for (final entry in datedMethodLabels.entries)
    if (!const {
      'none',
      'unknown',
      methodNotKnown,
      'prefer-not-to-say',
    }.contains(entry.key))
      entry,
];

/// What the question from setup can be answered with.
final _answers = [
  for (final entry in datedMethodLabels.entries)
    if (!const {'unknown', emergencyCoil}.contains(entry.key)) entry,
];
const _firstMethod = 'combined-pill-patch-ring';

String _methodOf(ContraceptionRegimen entry) =>
    contraceptionMethodName(entry.method);

String _dateText(BuildContext context, ISODate date) =>
    DateFormat.yMMMd(Localizations.localeOf(context).toString())
        .format(dateOf(date));

bool _ended(ContraceptionRegimen entry) => entry.endDate?.isNotEmpty ?? false;

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(GrowRoute<void>(builder: (_) => page));

/// The Medicine page. The name is the one the router knows.
class ContraceptionScreen extends ConsumerWidget {
  const ContraceptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(regimensProvider).value;
    if (entries == null) {
      return const LoadingPage(label: 'Loading your medicine history');
    }
    final readOnly = ref.watch(partnerViewProvider).active;
    final current = [...entries.where((entry) => !_ended(entry))];
    final before = [...entries.where(_ended)];
    void add() => _push(context, const _AddPage());
    final answer = ref.watch(profileProvider).value?.reproductive.contraception;
    final today = ref.watch(todayProvider);
    final fromSetup =
        answer != null &&
            isHormonalContraception(answer) &&
            setupMethodCounts(answer, entries, today)
        ? contraceptionMethodLabels[answer]
        : null;
    final unclear = answer != null && methodUnclearOn(today, answer, entries);
    // An entry for an unlisted method is ended below, not answered again.
    final unanswered =
        unclear && !current.any((entry) => entry.method == 'other');
    final notGiven = answer == null
        ? null
        : methodNotGiven(today, answer, entries);
    final sterilized =
        answer != null && methodUsedOn(today, 'sterilization', answer, entries);

    return SubScreen(
      title: 'Medicine',
      trailing: Row(
        spacing: Space.s8,
        children: [
          const InfoButton(
            Info(
              'About this record',
              'A dated record of what you use. What you note each day stays in '
                  'your daily log.\n\n'
                  'Stored on this phone and encrypted, like the rest of your data. '
                  'Reports use this history to read bleeding patterns by time '
                  'period, not only by your current setting.',
            ),
            round: true,
          ),
          // With nothing in the list the card has the button.
          if (!readOnly && current.isNotEmpty)
            RoundButton(
              color: Palette.of(context).card,
              glyph: Glyphs.plus,
              label: 'Add a method',
              onTap: add,
            ),
        ],
      ),
      children: [
        if (readOnly) const DesignCard(child: Text(partnerReadOnlyText)),
        if (current.isEmpty)
          DesignCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s12,
              children: [
                const Text('No current method or medicine recorded.'),
                if (!readOnly)
                  PillButton('Add', look: ButtonLook.dark, onTap: add),
              ],
            ),
          )
        else
          _CurrentCard(current.first, readOnly: readOnly),
        if (current.length > 1)
          DesignCard(
            title: 'Also current',
            trailing: '${current.length} current in total',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, entry) in current.skip(1).indexed) ...[
                  if (index > 0) const RowLine(),
                  _EntryRow(entry),
                ],
              ],
            ),
          ),
        if (fromSetup != null)
          DesignCard(
            title: 'From setup: $fromSetup',
            child: const Text(
              'Fertile days are hidden because of this answer. If you have '
              'stopped using it, add it here with its end date.',
            ),
          ),
        if (unclear)
          DesignCard(
            title: 'Which method do you use?',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s12,
              children: [
                Text(
                  'Estimates are paused, because some methods change periods '
                  'and ovulation. '
                  '${unanswered ? 'Choose your method to see them.' : 'If your '
                            'method is in the list, end “Another method” and '
                            'add yours.'}',
                ),
                if (!readOnly && unanswered)
                  PillButton(
                    'Choose a method',
                    look: ButtonLook.dark,
                    onTap: () => chooseMethod(context, ref, answer),
                  ),
              ],
            ),
          ),
        if (notGiven != null)
          DesignCard(
            title: 'Which method do you use?',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s12,
              children: [
                Text(notGiven.message),
                if (!readOnly)
                  PillButton(
                    'Choose a method',
                    look: ButtonLook.dark,
                    onTap: () => chooseMethod(context, ref, answer!),
                  ),
              ],
            ),
          ),
        if (sterilized && !readOnly)
          DesignCard(
            title: 'Sterilization',
            child: SwitchRow(
              title: 'Show fertile days',
              text: 'Hidden unless you turn this on. Period estimates stay.',
              glyph: Glyphs.fertile,
              on:
                  ref
                      .watch(settingsProvider)
                      .value?[SK.fertileAfterSterilization] ==
                  '1',
              onChanged: (on) => trySave(
                context,
                () => on
                    ? ref
                          .read(storeProvider)
                          .setSetting(SK.fertileAfterSterilization, '1')
                    : ref
                          .read(storeProvider)
                          .removeSetting(SK.fertileAfterSterilization),
              ),
            ),
          ),
        // Reminders belong to this phone, not to the data a partner shares.
        if (!readOnly) const _RemindersCard(),
        ClosingRows(
          above: const SectionTitle('Before'),
          items: before,
          idOf: (entry) => entry.id,
          builder: _EntryRow.new,
        ),
      ],
    );
  }
}

/// Asks the question from setup again. [answer] is the one there is.
Future<void> chooseMethod(
  BuildContext context,
  WidgetRef ref,
  String answer,
) async {
  final store = ref.read(storeProvider);
  final method = await Navigator.of(context).push(
    GrowRoute<String>(builder: (_) => _MethodPage(answer, methods: _answers)),
  );
  if (method == null || !context.mounted) return;
  await trySave(
    context,
    () => store.putHealthProfile({
      'reproductive': {'contraception': method},
    }),
  );
}

class _CurrentCard extends StatelessWidget {
  const _CurrentCard(this.entry, {required this.readOnly});
  final ContraceptionRegimen entry;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final large = TypeScale.isLarge(context);
    final icon = Container(
      width: 60,
      height: 60,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.inset, shape: BoxShape.circle),
      child: GlyphIcon(Glyphs.contraception, size: 35, color: p.ink),
    );
    final name = MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _methodOf(entry),
            style: TypeScale.section.copyWith(height: 1.25),
          ),
          Text(
            'Since ${_dateText(context, entry.startDate)}',
            style: TypeScale.small.copyWith(color: p.soft),
          ),
        ],
      ),
    );
    final details = [
      if (entry.method == emergencyCoil)
        const TextRow(title: 'Pregnancy test', text: emergencyTestAdvice),
      if (entry.productName case final product? when product.isNotEmpty)
        TextRow(title: 'Product', text: product),
      if (entry.nextRenewalDate case final date?)
        TextRow(title: 'Next renewal', text: _dateText(context, date)),
      if (entry.notes case final notes? when notes.isNotEmpty)
        TextRow(title: 'Notes', text: notes),
    ];
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          if (large) ...[
            Align(alignment: Alignment.centerLeft, child: icon),
            name,
          ] else
            Row(
              spacing: Space.s12,
              children: [
                icon,
                Expanded(child: name),
              ],
            ),
          if (details.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, row) in details.indexed) ...[
                  if (index > 0) const RowLine(),
                  row,
                ],
              ],
            ),
          if (!readOnly)
            PillButton(
              'End or delete',
              look: ButtonLook.plain,
              small: true,
              onTap: () => _push(context, _EntryPage(entry.id)),
            ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow(this.entry);
  final ContraceptionRegimen entry;

  @override
  Widget build(BuildContext context) {
    final product = entry.productName ?? '';
    final from = _dateText(context, entry.startDate);
    return CardRow(
      title: _methodOf(entry),
      text: [
        if (product.isNotEmpty) product,
        if (_ended(entry))
          '$from to ${_dateText(context, entry.endDate!)}'
        else
          'Since $from',
      ].join('\n'),
      glyph: Glyphs.contraception,
      onTap: () => _push(context, _EntryPage(entry.id)),
    );
  }
}

/// Whether the two reminders that belong here are on.
class _RemindersCard extends ConsumerWidget {
  const _RemindersCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final profile = ref.watch(profileProvider).value;
    if (settings == null || profile == null) return const SizedBox.shrink();
    final preferences = storedReminders(
      settings,
      profile,
      timeZone: 'UTC',
      today: ref.watch(todayProvider),
    );
    final contraception = preferences.plan('contraception').enabled;
    final medication = preferences.plan('medication').enabled;
    String state(bool on) => on ? 'on' : 'off';
    final text = !ref.watch(notificationsProvider).available
        ? 'Not available in this version'
        : (contraception || medication) &&
              profile.section('permissions')['notifications'] == 'denied'
        ? 'Blocked in your phone settings'
        : 'Contraception ${state(contraception)}, '
              'medication ${state(medication)}';
    return RowsCard(
      rows: [
        CardRow(
          title: 'Reminders',
          text: text,
          glyph: Glyphs.reminder,
          onTap: () => context.push(Routes.settings(SettingsPart.reminders)),
        ),
      ],
    );
  }
}

class _EntryPage extends ConsumerStatefulWidget {
  const _EntryPage(this.id);
  final String id;

  @override
  ConsumerState<_EntryPage> createState() => _EntryPageState();
}

class _EntryPageState extends ConsumerState<_EntryPage> {
  bool _busy = false;

  Future<void> _end(ContraceptionRegimen entry) async {
    if (_busy) return;
    _busy = true;
    final store = ref.read(storeProvider);
    final today = ref.read(todayProvider);
    final saved = await trySave(
      context,
      () => store.updateContraceptionRegimen(entry.id, {'endDate': today}),
    );
    _busy = false;
    if (saved && mounted) showNote(context, 'Entry ended.');
  }

  Future<void> _delete(ContraceptionRegimen entry) async {
    final product = entry.productName ?? '';
    final name = [_methodOf(entry), if (product.isNotEmpty) product].join(', ');
    final sure = await confirmDialog(
      context,
      title: 'Delete this entry?',
      message:
          '$name will be removed from your history. If you stopped using it, choose End instead.',
      confirm: 'Delete',
      danger: true,
    );
    if (!sure || !mounted) return;
    final store = ref.read(storeProvider);
    final saved = await trySave(
      context,
      () => store.deleteContraceptionRegimen(entry.id),
    );
    if (!saved || !mounted) return;
    // Said on the page below, which stays.
    showNote(
      context,
      'Entry deleted.',
      onUndo: () => store.putAll({
        RecordKind.contraceptionRegimens: [entry.json],
      }),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final entry = ref
        .watch(regimensProvider)
        .value
        ?.firstWhereOrNull((entry) => entry.id == widget.id);
    if (entry == null) return const SubScreen(title: 'Entry', children: []);
    final readOnly = ref.watch(partnerViewProvider).active;
    final days = entry.renewalIntervalDays;
    return SubScreen(
      title: _methodOf(entry),
      wraps: true,
      children: [
        if (readOnly) const DesignCard(child: Text(partnerReadOnlyText)),
        RowsCard(
          rows: [
            if (entry.productName case final product? when product.isNotEmpty)
              TextRow(title: 'Product', text: product),
            if (entry.method == emergencyCoil)
              const TextRow(title: 'Pregnancy test', text: emergencyTestAdvice),
            TextRow(
              title: 'Start date',
              text: _dateText(context, entry.startDate),
            ),
            if (_ended(entry))
              TextRow(
                title: 'End date',
                text: _dateText(context, entry.endDate!),
              ),
            if (days != null && days > 0)
              TextRow(
                title: 'Renewal interval',
                text: days == 1 ? '1 day' : '$days days',
              ),
            if (entry.nextRenewalDate case final date?)
              TextRow(title: 'Next renewal', text: _dateText(context, date)),
            if (entry.notes case final notes? when notes.isNotEmpty)
              TextRow(title: 'Notes', text: notes),
          ],
        ),
        if (!readOnly) ...[
          if (!_ended(entry))
            PillButton('End', look: ButtonLook.dark, onTap: () => _end(entry)),
          PillButton(
            'Delete',
            look: ButtonLook.plain,
            onTap: () => _delete(entry),
          ),
        ],
      ],
    );
  }
}

class _AddPage extends ConsumerStatefulWidget {
  const _AddPage();

  @override
  ConsumerState<_AddPage> createState() => _AddPageState();
}

class _AddPageState extends ConsumerState<_AddPage> {
  final _product = TextEditingController();
  final _renewal = TextEditingController(
    text: '${contraceptionRenewalDays[_firstMethod]}',
  );
  final _notes = TextEditingController();
  String _method = _firstMethod;
  late String _startDate = ref.read(todayProvider);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _product.dispose();
    _renewal.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickMethod() async {
    final method = await Navigator.of(context)
        .push(GrowRoute<String>(builder: (_) => _MethodPage(_method)));
    if (method == null || method == _method || !mounted) return;
    setState(() => _method = method);
    _renewal.text = '${contraceptionRenewalDays[method] ?? ''}';
  }

  Future<void> _add() async {
    if (_busy || ref.read(partnerViewProvider).active) return;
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
    _busy = true;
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
    _busy = false;
    if (saved && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final p = Palette.of(context);
    return SubScreen(
      title: 'Add a method',
      children: [
        RowsCard(
          rows: [
            CardRow(
              title: 'Method',
              text: contraceptionMethodName(_method),
              glyph: Glyphs.contraception,
              onTap: _pickMethod,
            ),
            DateRow(
              title: 'Start date',
              value: _startDate,
              today: today,
              first: addDays(today, -365 * 40),
              last: today,
              onChanged: (date) => setState(() => _startDate = date),
            ),
          ],
        ),
        DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s12,
            children: [
              LabelField(
                label: 'Product name (optional)',
                controller: _product,
                help: 'Brand or generic name.',
              ),
              LabelField(
                label: 'Renewal interval, days (optional)',
                controller: _renewal,
                help: 'For example 28 for pill/patch/ring, 90 for injection.',
                keyboardType: TextInputType.number,
                // Longer numbers would push the renewal date out of range.
                formatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
              ),
              LabelField(
                label: 'Notes (optional)',
                controller: _notes,
                lines: 5,
              ),
            ],
          ),
        ),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignCard(
              child: Row(
                spacing: Space.s12,
                children: [
                  GlyphIcon(Glyphs.warning, color: p.ink),
                  Expanded(child: Text(error)),
                ],
              ),
            ),
          ),
        PillButton('Add', look: ButtonLook.dark, onTap: _add),
      ],
    );
  }
}

class _MethodPage extends StatelessWidget {
  const _MethodPage(this.selected, {this.methods});
  final String selected;

  /// Null offers what a dated entry can have.
  final List<MapEntry<String, String>>? methods;

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'Method',
    children: [
      RowsCard(
        rows: [
          for (final method in methods ?? _methods)
            CheckRow(
              title: method.value,
              selected: method.key == selected,
              onTap: () => Navigator.of(context).pop(method.key),
            ),
        ],
      ),
      const NoticeCard(
        title: 'Emergency pill',
        text:
            'It is used once, so it has no entry here. Tick “Emergency '
            'contraception” in Log on the day you took it.',
      ),
    ],
  );
}
