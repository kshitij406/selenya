// The Summary tab with the stored data behind it.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/opening.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/contraception.dart';
import '../../domain/setting_keys.dart';
import '../../domain/widget_snapshot.dart';
import '../components/dialogs.dart';
import '../design/opening.dart' show OpeningExit;
import '../design/loading.dart';
import '../design/summary_model.dart';
import '../design/summary_screen.dart';
import 'log.dart';
import 'medicine.dart';

/// What the tabs show, worked out once for all of them. Null while loading.
/// An ended pregnancy is not passed on, because the app does not store one.
final summaryProvider = Provider<SummaryModel?>((ref) {
  final today = ref.watch(todayProvider);
  final logs = ref.watch(logsProvider).value;
  final profile = ref.watch(profileProvider).value;
  final settings = ref.watch(settingsProvider).value;
  final regimens = ref.watch(regimensProvider).value;
  return logs == null || profile == null || settings == null || regimens == null
      ? null
      : SummaryModel(
          today: today,
          logs: logs,
          profile: profile,
          settings: settings,
          regimens: regimens,
        );
});

class SummaryPage extends ConsumerWidget {
  const SummaryPage({super.key, this.scroll});
  final ScrollController? scroll;

  void _publishWidget(WidgetRef ref, SummaryModel summary) {
    final now = ref.read(clockProvider)();
    final model = summary.model;
    unawaited(
      ref
          .read(widgetServiceProvider)
          .publish(
            ref.watch(pinSetProvider)
                ? lockedWidgetSnapshot(now)
                : model.goal == 'pregnancy'
                ? pregnancyWidgetSnapshot(model.pregnancy, summary.today, now)
                : cycleWidgetSnapshot(
                    model.forecast,
                    ref.read(logsProvider).value ?? const [],
                    now,
                  ),
          )
          .onError<Object>((_, _) {}),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(summaryProvider);
    if (summary == null) return const LoadingPage(label: 'Loading summary');
    _publishWidget(ref, summary);
    final partner = ref.watch(partnerViewProvider);
    final opening = ref.watch(openingProvider);
    final settings = ref.watch(settingsProvider).value ?? const {};
    final answer = ref.watch(profileProvider).value?.reproductive.contraception;
    final asks =
        !partner.active &&
        answer != null &&
        settings[SK.contraceptionQuestionClosed] != '1' &&
        methodUnansweredOn(
          summary.today,
          answer,
          ref.watch(regimensProvider).value ?? const [],
        );
    return SummaryScreen(
      onAnswer: asks ? () => chooseMethod(context, ref, answer) : null,
      onCloseQuestion: () => trySave(
        context,
        () => ref
            .read(storeProvider)
            .setSetting(SK.contraceptionQuestionClosed, '1'),
      ),
      enters:
          opening.phase == OpeningPhase.leaving &&
          opening.exit == OpeningExit.ring,
      model: summary,
      scroll: scroll,
      partnerLabel: partner.active ? partner.label : null,
      onTogglePeriod: () => togglePeriod(context, ref, summary.today),
      onLog: (date) => openLog(context, date),
      onSafetyCheck: () => openLog(context, summary.today, safety: true),
      onSettings: () => context.push(Routes.you),
      onOpen: context.push,
    );
  }
}
