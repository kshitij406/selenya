import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'native_services.dart';
import 'report_document.dart';

const _ink = PdfColor.fromInt(0xFF34272E);
const _soft = PdfColor.fromInt(0xFF6B5963);
const _accent = PdfColor.fromInt(0xFF9A3350);
const _line = PdfColor.fromInt(0xFFDDD2D6);

/// Lays a report out as pages of selectable text.
Future<Uint8List> buildReportPdf(
  ReportDocument report,
  PdfPageFormat format,
) async {
  final data = await rootBundle.load('assets/fonts/Newsreader.ttf');
  final font = pw.Font.ttf(data);
  final glyphs = TtfParser(data).charToGlyphIndexMap;

  // An imported file can hold characters the font lacks. The PDF package would
  // print those to the debug log.
  String clean(String text) => String.fromCharCodes([
    for (final rune in text.runes)
      rune == 0x0A || glyphs.containsKey(rune) ? rune : 0x3F,
  ]);
  pw.TextStyle style(double size, PdfColor color) =>
      pw.TextStyle(fontSize: size, color: color, lineSpacing: size * 0.25);

  pw.Widget block(ReportBlock block) => switch (block) {
    ReportHeading(:final text) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 18, bottom: 5),
      child: pw.Text(clean(text), style: style(14, _accent)),
    ),
    ReportRow(:final label, :final value) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.5)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 5,
            child: pw.Text(clean(label), style: style(10.5, _soft)),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            flex: 4,
            child: pw.Text(
              clean(value),
              textAlign: pw.TextAlign.right,
              style: style(10.5, _ink),
            ),
          ),
        ],
      ),
    ),
    ReportParagraph(:final title, :final text) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 8),
      child: pw.Inseparable(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              pw.Text(clean(title), style: style(10.5, _ink)),
              pw.SizedBox(height: 2),
            ],
            pw.Text(clean(text), style: style(9.5, _soft)),
          ],
        ),
      ),
    ),
  };

  // A heading stays with the block after it.
  final content = <pw.Widget>[];
  for (var i = 0; i < report.blocks.length; i++) {
    final current = report.blocks[i];
    if (current is ReportHeading && i + 1 < report.blocks.length) {
      content.add(
        pw.Inseparable(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [block(current), block(report.blocks[++i])],
          ),
        ),
      );
    } else {
      content.add(block(current));
    }
  }

  final document = pw.Document(
    title: report.jobName,
    theme: pw.ThemeData.withFont(base: font, bold: font),
  );
  document.addPage(
    pw.MultiPage(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(48),
      maxPages: 200,
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      footer: (context) => pw.Container(
        alignment: pw.Alignment.center,
        margin: const pw.EdgeInsets.only(top: 12),
        child: pw.Text(
          'Selenya · page ${context.pageNumber} of ${context.pagesCount}',
          style: style(8.5, _soft),
        ),
      ),
      build: (context) => [
        pw.Text(clean(report.title), style: style(24, _ink)),
        pw.SizedBox(height: 4),
        pw.Text(clean(report.subtitle), style: style(10.5, _soft)),
        ...content,
      ],
    ),
  );
  return document.save();
}

/// The system's print dialog and share sheet.
class PlatformReports implements ReportService {
  const PlatformReports();

  @override
  Future<void> print(ReportDocument report) => Printing.layoutPdf(
    name: report.jobName,
    onLayout: (format) => buildReportPdf(report, format),
  );

  @override
  Future<void> share(ReportDocument report) async => Printing.sharePdf(
    bytes: await buildReportPdf(report, PdfPageFormat.letter),
    filename: '${report.jobName.replaceAll(' ', '-')}.pdf',
  );
}
