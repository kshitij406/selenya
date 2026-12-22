import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../components/basics.dart';

class TtcScreen extends ConsumerWidget {
  const TtcScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      const OverlayPage(title: 'TTC daily guide', child: SizedBox());
}
