// Where the pregnancy dates come from: the source, its date, and saving them.
import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart' show ISODate;
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import 'page_actions.dart';
import 'pregnancy_end.dart';
import 'settings_actions.dart';

class PregnancyDatesScreen extends ConsumerStatefulWidget {
  const PregnancyDatesScreen({super.key});

  @override
  ConsumerState<PregnancyDatesScreen> createState() =>
      _PregnancyDatesScreenState();
}

class _PregnancyDatesScreenState extends ConsumerState<PregnancyDatesScreen>
    with PageActions {
  /// What was chosen here and not saved yet. An empty date means cleared.
  String? _method;
  ISODate? _date;

  Future<void> _choose(DatingOption source, ISODate value) async {
    final today = ref.read(todayProvider);
    final bounds = datingBounds(source.method, today);
    final start = value.isNotEmpty
        ? value
        : today.compareTo(bounds.last) > 0
        ? bounds.last
        : today;
    // A saved date may lie outside the bounds by now.
    final picked = await showDatePicker(
      context: context,
      firstDate: dateOf(
        start.compareTo(bounds.first) < 0 ? start : bounds.first,
      ),
      lastDate: dateOf(start.compareTo(bounds.last) > 0 ? start : bounds.last),
      initialDate: dateOf(start),
      currentDate: dateOf(today),
      helpText: source.dateLabel,
    );
    if (picked != null && mounted) setState(() => _date = isoDateOf(picked));
  }

  Future<void> _save(String method, ISODate date) => runEdit(() async {
    final message = await setPregnancyDate(
      ref.read(storeProvider),
      method,
      date,
      ref.read(clockProvider)(),
    );
    _method = null;
    _date = null;
    return message;
  }, failure: 'The pregnancy timeline could not be updated.');

  @override
  Widget build(BuildContext context) {
    final dating = storedPregnancyDating(
      ref.watch(profileProvider).requireValue,
      ref.watch(settingsProvider).requireValue,
    );
    final readOnly = ref.watch(partnerViewProvider).active;
    final method = _method ?? dating?.method ?? 'lmp';
    final source =
        datingSources.firstWhereOrNull((item) => item.method == method) ??
        datingSources[1];
    final stored = dating?.method == source.method ? dating!.inputDate : '';
    final date = _date ?? stored;
    final shown = date.isEmpty
        ? null
        : DateFormat.yMMMd(Localizations.localeOf(context).toString())
              .format(dateOf(date));

    return SubScreen(
      title: 'Dates',
      children: [
        if (readOnly) const DesignCard(child: Text(partnerReadOnlyText)),
        if (!readOnly)
          DesignCard(
            title: 'Dating source',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in datingSources)
                  ChoicePill(
                    item.label,
                    selected: item.method == source.method,
                    onTap: () => setState(() {
                      _method = item.method;
                      _date = null;
                    }),
                  ),
              ],
            ),
          ),
        RowsCard(
          rows: [
            Row(
              children: [
                Expanded(
                  child: CardRow(
                    title: source.dateLabel,
                    text: shown ?? (readOnly ? 'Not set' : 'Choose a date'),
                    glyph: Glyphs.calendar,
                    onTap: readOnly ? null : () => _choose(source, date),
                    // No arrow beside the clear button.
                    trailing: !readOnly && date.isNotEmpty
                        ? const SizedBox.shrink()
                        : null,
                  ),
                ),
                if (!readOnly && date.isNotEmpty)
                  RoundButton(
                    glyph: Glyphs.close,
                    iconSize: 14,
                    label: 'Clear date',
                    onTap: () => setState(() => _date = ''),
                  ),
              ],
            ),
            if (dating != null)
              TextRow(
                title: 'Current dating status',
                text: dating.provisional
                    ? 'Provisional estimate'
                    : 'Clinician assigned',
              ),
          ],
        ),
        if (!readOnly)
          // Off until there is a date, or one was cleared on purpose, so that
          // looking at another source cannot wipe the saved one.
          PillButton(
            'Update pregnancy timeline',
            onTap: date.isNotEmpty || (_date != null && dating != null)
                ? () => _save(source.method, date)
                : null,
          ),
        ?pregnancyEndRow(context, ref),
      ],
    );
  }
}
