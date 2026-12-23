import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:selenya/services/report_document.dart';
import 'package:selenya/services/report_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a long report runs over several pages', () async {
    final logged = <String>[];
    final bytes = await runZoned(
      () => buildReportPdf(
        ReportDocument(
          jobName: 'Selenya test report',
          title: 'Cycle summary',
          subtitle: 'Generated Jul 15\nCovering Jan 15 – Jul 15',
          blocks: [
            for (var i = 0; i < 40; i++) ...[
              ReportHeading('Section $i'),
              ReportRow('Next period (estimate)', 'Jul 29 ±${i}d'),
              ReportParagraph('Words that wrap. ' * 30, title: 'Method'),
            ],
            // Not in the font: must neither fail nor reach the log.
            const ReportRow('Imported 🩸 القمر', '—'),
            const ReportHeading('Last'),
          ],
        ),
        PdfPageFormat.a4,
      ),
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => logged.add(line),
      ),
    );
    expect(logged, isEmpty);
    final text = latin1.decode(bytes);
    expect(text, startsWith('%PDF-'));
    expect(RegExp(r'/Type\s*/Page\b').allMatches(text).length, greaterThan(5));
    final out = Platform.environment['REPORT_PDF_OUT'];
    if (out != null) File(out).writeAsBytesSync(bytes);
  });
}
