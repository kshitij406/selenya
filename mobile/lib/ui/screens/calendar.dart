// The Calendar tab with the stored data behind it.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../design/loading.dart';
import '../design/calendar_screen.dart';
import 'log.dart';
import 'summary.dart';

class CalendarPage extends ConsumerWidget {
  const CalendarPage({super.key, this.scroll});
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(summaryProvider);
    if (summary == null) return const LoadingPage(label: 'Loading calendar');
    return CalendarScreen(
      model: summary,
      scroll: scroll,
      readOnly: ref.watch(partnerViewProvider).active,
      onTogglePeriod: (date) => togglePeriod(context, ref, date),
      onLogPeriod: (dates) => logPeriodDays(context, ref, dates),
      onLog: (date) => openLog(context, date),
      onSafetyCheck: () => openLog(context, summary.today, safety: true),
    );
  }
}
