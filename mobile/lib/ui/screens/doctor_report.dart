import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../components/basics.dart';

class DoctorReportScreen extends ConsumerWidget {
  const DoctorReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      const OverlayPage(title: 'Doctor report', child: SizedBox());
}
