import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../components/basics.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key, this.scroll});
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    controller: scroll,
    children: const [PageTitleBlock(title: 'Insights')],
  );
}
