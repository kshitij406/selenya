import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../components/basics.dart';

class GraphsScreen extends ConsumerWidget {
  const GraphsScreen({super.key, this.scroll});
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    controller: scroll,
    children: const [PageTitleBlock(title: 'Trends')],
  );
}
