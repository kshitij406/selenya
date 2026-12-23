// The Cycles tab with the stored data behind it.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../design/loading.dart';
import '../design/cycles_screen.dart';
import 'cycle_details.dart';
import 'log.dart';
import 'repeats.dart';
import 'summary.dart';

class CyclesPage extends ConsumerWidget {
  const CyclesPage({super.key, this.scroll});
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(summaryProvider);
    if (summary == null) return const LoadingPage(label: 'Loading cycles');
    return CyclesScreen(
      model: summary,
      contraception: summary.plain
          ? null
          : contraceptionContext(
              ref.watch(regimensProvider).value ?? const [],
              summary.today,
              Localizations.localeOf(context).toString(),
            ),
      onPattern: (pattern) => openPattern(context, pattern),
      scroll: scroll,
      readOnly: ref.watch(partnerViewProvider).active,
      onOpen: context.push,
      onLog: (date) => openLog(context, date),
      onSafetyCheck: () => openLog(context, summary.today, safety: true),
    );
  }
}
