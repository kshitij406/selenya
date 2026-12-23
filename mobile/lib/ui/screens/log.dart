// The Log screen with the stored day behind it. The only place where all daily
// data is entered.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/tracker_catalog.dart';
import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/log_draft.dart';
import '../../domain/setting_keys.dart';
import '../design/loading.dart';
import '../components/dialogs.dart';
import '../design/log_screen.dart';
import '../design/sheet_route.dart';
import 'summary.dart';

/// Opens the log of [date] over the tabs. [safety] opens its safety questions.
Future<void> openLog(
  BuildContext context,
  ISODate date, {
  bool safety = false,
}) => Navigator.of(context, rootNavigator: true).push(
  SheetRoute<void>(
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
    trySave(context, () {
      final store = ref.read(storeProvider);
      final removed = ref.read(_removedFlows);
      return store.transaction(() async {
        final stored = await store.dailyLog(date);
        var next = togglePeriodDay(stored, date);
        if (stored?.flow case final flow?) {
          removed[date] = flow;
        } else if (removed[date] case final flow?) {
          next = next!.copyWith({'flow': flow});
        }
        next == null
            ? await store.deleteEditedDay(date)
            : await store.saveEditedDay(next);
      });
    });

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
