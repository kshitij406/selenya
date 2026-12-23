// The Log screen with the stored day behind it. The only place where all daily
// data is entered.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/health_store.dart';
import '../../domain/content/tracker_catalog.dart';
import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/log_draft.dart';
import '../../domain/setting_keys.dart';
import '../design/loading.dart';
import '../components/dialogs.dart';
import '../design/log_screen.dart';
import '../design/note.dart';
import '../design/sheet_route.dart';
import 'summary.dart';

/// Opens the log of [date] over the tabs. [safety] opens its safety questions.
Future<void> openLog(
  BuildContext context,
  ISODate date, {
  bool safety = false,
}) => Navigator.of(context, rootNavigator: true).push(
  SheetRoute<void>(
    full: safety,
    builder: (_) => LogPage(date: date, openSafety: safety),
  ),
);

/// Flows taken away with the period button, so a second tap brings them back.
/// In memory only, and forgotten when all data is deleted.
final _removedFlows = Provider<Map<ISODate, String>>((ref) {
  ref.watch(sessionProvider.select((session) => session.onboarded));
  return {};
});

/// Logs a period for [date], or takes it away and keeps the rest of the day.
Future<void> togglePeriod(BuildContext context, WidgetRef ref, ISODate date) =>
    _changeFlow(context, ref, [date], toggles: true);

/// Logs a period for all [dates] that have none yet.
Future<void> logPeriodDays(
  BuildContext context,
  WidgetRef ref,
  List<ISODate> dates,
) => _changeFlow(context, ref, dates, toggles: false);

/// Saves at once, and offers to undo it for a few seconds.
Future<void> _changeFlow(
  BuildContext context,
  WidgetRef ref,
  List<ISODate> dates, {
  required bool toggles,
}) async {
  final store = ref.read(storeProvider);
  final removed = ref.read(_removedFlows);
  // The changed days before and after.
  final changes = <ISODate, (DailyLog?, DailyLog?)>{};
  final done = await trySave(
    context,
    () => store.transaction(() async {
      for (final date in dates) {
        final stored = await store.dailyLog(date);
        if (!toggles && stored?.flow != null) continue;
        var next = togglePeriodDay(stored, date);
        if (stored?.flow case final flow?) {
          removed[date] = flow;
        } else if (removed[date] case final flow?) {
          next = next!.copyWith({'flow': flow});
        }
        await _put(store, date, next);
        changes[date] = (stored, next);
      }
    }),
  );
  if (!done || changes.isEmpty || !context.mounted) return;
  final logged = changes.values.first.$2?.flow != null;
  showNote(
    context,
    changes.length > 1
        ? 'Period logged on ${changes.length} days'
        // The button that was tapped says what.
        : logged
        ? 'Saved'
        : 'Removed',
    onUndo: () => unawaited(_undo(context, store, changes)),
  );
}

Future<void> _put(HealthStore store, ISODate date, DailyLog? log) =>
    log == null ? store.deleteEditedDay(date) : store.saveEditedDay(log);

/// A day that was edited again since only gets its old flow back.
Future<void> _undo(
  BuildContext context,
  HealthStore store,
  Map<ISODate, (DailyLog?, DailyLog?)> changes,
) => trySave(
  context,
  () => store.transaction(() async {
    for (final MapEntry(key: date, value: (before, after)) in changes.entries) {
      final now = await store.dailyLog(date);
      final untouched = now == null || after == null
          ? now == after
          : sameEntries(normalizeDailyLog(now), normalizeDailyLog(after));
      if (untouched) {
        await _put(store, date, before);
        continue;
      }
      final next = (now ?? DailyLog.empty(date)).copyWith({
        'flow': before?.flow,
      });
      await _put(store, date, dailyLogHasEntry(next) ? next : null);
    }
  }),
);

class LogPage extends ConsumerStatefulWidget {
  const LogPage({super.key, required this.date, this.openSafety = false});
  final ISODate date;
  final bool openSafety;
  @override
  ConsumerState<LogPage> createState() => _LogPageState();
}

class _LogPageState extends ConsumerState<LogPage> {
  DailyLog? _stored;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final stored = await ref.read(storeProvider).dailyLog(widget.date);
    if (mounted) {
      setState(() => _stored = stored ?? DailyLog.empty(widget.date));
    }
  }

  Future<void> _save(DailyLog log) {
    final store = ref.read(storeProvider);
    return dailyLogHasEntry(log)
        ? store.saveEditedDay(log)
        : store.deleteEditedDay(widget.date);
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final log = _stored;
    final summary = ref.watch(summaryProvider);
    final settings = ref.watch(settingsProvider).value;
    if (log == null || summary == null || settings == null) {
      return const Scaffold(body: LoadingPage(label: 'Loading log'));
    }
    final partner = ref.watch(partnerViewProvider);
    if (partner.active) {
      return ReadOnlyLogScreen(log: log, label: partner.label, onClose: _close);
    }
    return LogScreen(
      log: log,
      today: ref.watch(todayProvider),
      profile: ref.watch(profileProvider).value,
      history: ref.watch(logsProvider).value ?? const [],
      cycleDay: summary.cycleDayOf(widget.date),
      customization: normalizeTrackerCustomization(
        _decoded(settings[trackerCustomizationKey]),
      ),
      openSafety: widget.openSafety,
      safetyShown: settings[SK.safetyListOpenedFor] == widget.date,
      // If this cannot be stored, the list only opens once more.
      onSafetyShown: () => ref
          .read(storeProvider)
          .setSetting(SK.safetyListOpenedFor, widget.date)
          .ignore(),
      onSave: _save,
      onClose: _close,
    );
  }

  static Object? _decoded(String? json) {
    try {
      return json == null ? null : jsonDecode(json);
    } on FormatException {
      return null;
    }
  }
}
