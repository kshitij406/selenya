// Printing and sharing, used by the cycle report and the doctor report.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../components/icons.dart';
import '../theme.dart';

const reportUnavailableText =
    'Printing and PDF export are not available in this version yet.';

mixin ReportExport<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  String? exportError;
  String get reportTitle;

  Future<void> printReport() => _export(
    () => ref.read(reportsProvider).print(reportTitle),
    'The report export sheet could not open. Please try again.',
  );

  Future<void> shareReport() => _export(
    () => ref.read(reportsProvider).share(reportTitle),
    'The share sheet could not open. Please try again.',
  );

  Future<void> _export(Future<void> Function() run, String failure) async {
    setState(() => exportError = null);
    try {
      await run();
    } catch (_) {
      if (mounted) setState(() => exportError = failure);
    }
  }
}

class PrinterIcon extends StatelessWidget {
  const PrinterIcon({super.key});

  @override
  Widget build(BuildContext context) => const LineIcon(
    'M7 9V4h10v5M7 17H4V9h16v8h-3M7 14h10v6H7z',
    size: 20,
    color: AppColors.ink800,
  );
}

class ReportExportError extends StatelessWidget {
  const ReportExportError(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F3),
        border: Border.all(color: const Color(0x2EB1304D)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: AppText.sans(
          11,
          weight: 700,
          color: const Color(0xFF8D2942),
          height: 1.4,
        ),
      ),
    ),
  );
}

class ReportUnavailableNote extends StatelessWidget {
  const ReportUnavailableNote({super.key});

  @override
  Widget build(BuildContext context) => Text(
    reportUnavailableText,
    textAlign: TextAlign.center,
    style: AppText.sans(12, color: AppColors.ink500, height: 1.5),
  );
}
