// What a printed report contains. The screens fill it in, report_pdf.dart lays
// it out.

sealed class ReportBlock {
  const ReportBlock();
}

class ReportHeading extends ReportBlock {
  const ReportHeading(this.text);
  final String text;
}

/// A label and its value.
class ReportRow extends ReportBlock {
  const ReportRow(this.label, this.value);
  final String label;
  final String value;
}

class ReportParagraph extends ReportBlock {
  const ReportParagraph(this.text, {this.title});
  final String? title;
  final String text;
}

class ReportDocument {
  const ReportDocument({
    required this.jobName,
    required this.title,
    required this.subtitle,
    required this.blocks,
  });

  /// Names the print job and the PDF file. Never holds anything personal.
  final String jobName;
  final String title;
  final String subtitle;
  final List<ReportBlock> blocks;
}
