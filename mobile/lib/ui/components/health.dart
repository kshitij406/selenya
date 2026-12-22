// Pieces of the health pages: cycle report, pregnancy, trying to conceive,
// perimenopause and contraception. Port of app/src/styles/health.css.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../theme.dart';
import 'basics.dart';

abstract final class HealthColors {
  static Color get ink => AppColors.ink;
  static Color get softInk => AppColors.soft;
  static Color get coral => AppColors.period.fill;
  static Color get coralSoft => AppColors.period.tint;
  static Color get moss => AppColors.ink;
  static Color get mossSoft => AppColors.inset;

  /// Text on [mossSoft].
  static Color get deepMoss => AppColors.ink;
  static Color get line => AppColors.line;
}

TextStyle healthTitle(
  double size, {
  Color? color,
  double height = 1.05,
  double tracking = -0.025,
}) => AppText.display(
  size,
  weight: 600,
  color: color,
  tracking: tracking,
  height: height,
);

TextStyle get healthLede => AppText.muted;

/// A full-screen page with round buttons in its header.
class HealthPage extends StatelessWidget {
  const HealthPage({
    super.key,
    required this.title,
    required this.backLabel,
    required this.children,
    this.actions = const [],
  });
  final String title;
  final String backLabel;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PaperBackground(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 58),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  HealthIconButton(
                    label: backLabel,
                    onTap: () => Navigator.of(context).maybePop(),
                    child: const HealthGlyph('‹'),
                  ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: AppText.sans(
                          14,
                          weight: 750,
                          color: HealthColors.ink,
                          tracking: 0.02,
                        ),
                      ),
                    ),
                  ),
                  if (actions.isEmpty) const SizedBox(width: 40),
                  ...actions,
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  18,
                  6,
                  18,
                  34 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 16,
                      children: children,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class HealthIconButton extends StatelessWidget {
  const HealthIconButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
  });
  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    excludeChildSemantics: true,
    scale: 0.94,
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.card,
          border: Border.all(color: HealthColors.line),
        ),
        child: child,
      ),
    ),
  );
}

/// A character used as the icon of a [HealthIconButton].
class HealthGlyph extends StatelessWidget {
  const HealthGlyph(this.glyph, {super.key});
  final String glyph;

  @override
  Widget build(BuildContext context) => Text(
    glyph,
    textScaler: TextScaler.noScaling,
    style: AppText.sans(20, color: HealthColors.ink, height: 1),
  );
}

/// The large card at the top of a page.
class HealthHero extends StatelessWidget {
  const HealthHero({
    super.key,
    required this.kicker,
    required this.title,
    required this.children,
  });
  final String kicker;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 188),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.card,
      border: Border.all(color: AppColors.line),
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(30),
        topRight: Radius.circular(30),
        bottomRight: Radius.circular(30),
        bottomLeft: Radius.circular(9),
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          right: -62,
          top: -68,
          child: Container(
            width: 156,
            height: 156,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.line, width: 30),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HealthKicker(kicker),
              const SizedBox(height: 2),
              Align(
                alignment: Alignment.centerLeft,
                child: HealthDisplay(title),
              ),
              ...children,
            ],
          ),
        ),
      ],
    ),
  );
}

class HealthKicker extends StatelessWidget {
  const HealthKicker(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppText.sans(14, weight: 600, color: color ?? HealthColors.coral),
  );
}

/// True when text is so large that things beside each other should stack.
bool hasLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

class HealthSectionHead extends StatelessWidget {
  const HealthSectionHead(this.title, this.aside, {super.key, this.top = 0});
  final String title;
  final String aside;
  final double top;

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(
      header: true,
      child: Text(title, style: healthTitle(25)),
    );
    final caption = Text(
      aside,
      style: AppText.sans(11, color: HealthColors.softInk),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(2, top, 2, 0),
      child: hasLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [heading, caption],
            )
          : LayoutBuilder(
              builder: (context, box) => Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 16,
                children: [
                  Expanded(child: heading),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.36),
                    child: caption,
                  ),
                ],
              ),
            ),
    );
  }
}

/// The page's large title. It grows less than other text, so that long words
/// still fit on one line.
class HealthDisplay extends StatelessWidget {
  const HealthDisplay(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final size = (MediaQuery.sizeOf(context).width * 0.1).clamp(34.0, 48.0);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.35,
      child: Builder(
        builder: (context) => ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.textScalerOf(context).scale(size * 7),
          ),
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: healthTitle(
                size,
                color: color,
                height: 0.96,
                tracking: -0.045,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HealthPanel extends StatelessWidget {
  const HealthPanel({
    super.key,
    required this.children,
    this.title,
    this.aside = '',
    this.padding = const EdgeInsets.all(18),
  });

  /// Heading with [aside] beside it.
  final String? title;
  final String aside;
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: AppColors.card,
      border: Border.all(color: HealthColors.line),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title case final title?) HealthSectionHead(title, aside),
        ...children,
      ],
    ),
  );
}

/// The green card with one square corner.
class HealthReliefCard extends StatelessWidget {
  const HealthReliefCard({super.key, required this.children});
  final List<Widget> children;

  static TextStyle get text =>
      AppText.sans(12, color: HealthColors.deepMoss, height: 1.5);
  static TextStyle get heading => healthTitle(23, color: HealthColors.deepMoss);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: HealthColors.mossSoft,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(24),
        topRight: Radius.circular(24),
        bottomRight: Radius.circular(24),
        bottomLeft: Radius.circular(8),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

/// Two metrics to a row, separated by hairlines.
class HealthMetrics extends StatelessWidget {
  const HealthMetrics(this.metrics, {super.key});

  /// Value and label. The number of metrics must be even.
  final List<(String, String)> metrics;

  Widget _cell((String, String) metric) => Expanded(
    child: MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 106),
        padding: const EdgeInsets.all(17),
        color: AppColors.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(metric.$1, style: healthTitle(30, height: 1, tracking: 0)),
            Text(
              metric.$2,
              style: AppText.sans(
                11,
                color: HealthColors.softInk,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: HealthColors.line,
      border: Border.all(color: HealthColors.line),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      spacing: 1,
      children: [
        for (var i = 0; i < metrics.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 1,
              children: [_cell(metrics[i]), _cell(metrics[i + 1])],
            ),
          ),
      ],
    ),
  );
}

/// A row of small bars. [share] is each bar's part of the full height, 0 to 1.
class HealthSpark extends StatelessWidget {
  const HealthSpark(this.bars, {super.key, required this.label});
  final List<({String text, double share, String spoken})> bars;
  final String label;

  static const _space = 88.0;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$label: ${bars.map((bar) => bar.spoken).join(', ')}',
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SizedBox(
        height: _space,
        child: Row(
          spacing: 8,
          children: [
            for (final bar in bars)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 6,
                  children: [
                    Flexible(
                      child: FractionallySizedBox(
                        widthFactor: 0.7,
                        child: Align(
                          heightFactor: 1,
                          child: Container(
                            width: 24,
                            height: (bar.share * _space).clamp(3, _space),
                            decoration: BoxDecoration(
                              color: AppColors.body.fill,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(10),
                                bottom: Radius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        bar.text,
                        style: AppText.sans(8, color: HealthColors.softInk),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A bar filled to [value], 0 to 1.
class HealthMeter extends StatelessWidget {
  const HealthMeter(this.value, {super.key, this.height = 7, this.end});
  final double value;
  final double height;

  /// The colour, when it is not the period tone.
  final Color? end;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: HealthColors.coralSoft,
      borderRadius: BorderRadius.circular(999),
    ),
    child: FractionallySizedBox(
      widthFactor: value.clamp(0, 1),
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: end ?? HealthColors.coral,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    ),
  );
}

class HealthAction extends StatelessWidget {
  const HealthAction(
    this.text, {
    super.key,
    required this.onTap,
    this.secondary = false,
  });
  final String text;
  final VoidCallback? onTap;
  final bool secondary;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        decoration: BoxDecoration(
          color: secondary ? AppColors.card : HealthColors.ink,
          border: secondary ? Border.all(color: HealthColors.line) : null,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: AppText.sans(
              14,
              weight: 750,
              color: secondary ? HealthColors.ink : AppColors.card,
            ),
          ),
        ),
      ),
    ),
  );
}

class HealthEmpty extends StatelessWidget {
  const HealthEmpty(this.title, this.text, {super.key});
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: DashedPainter(AppColors.line, radius: 22),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: healthTitle(22, height: 1.15, tracking: 0),
          ),
          const SizedBox(height: 7),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppText.sans(13, color: HealthColors.softInk, height: 1.45),
          ),
        ],
      ),
    ),
  );
}

/// Strokes an ellipse with even short dashes.
void paintDashedOval(Canvas canvas, Rect rect, Paint paint) {
  final length = math.pi * (rect.width + rect.height) / 2;
  final count = math.max(8, length ~/ 6);
  final step = math.pi * 2 / count;
  for (var i = 0; i < count; i++) {
    canvas.drawArc(rect, i * step, step * 0.55, false, paint);
  }
}

/// A dashed rounded outline, or only a dashed top edge without a [radius].
class DashedPainter extends CustomPainter {
  const DashedPainter(this.color, {this.radius});
  final Color color;
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (radius case final radius?) {
      path.addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius),
        ),
      );
    } else {
      path
        ..moveTo(0, 0.5)
        ..lineTo(size.width, 0.5);
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 6) {
        canvas.drawPath(metric.extractPath(at, at + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedPainter old) =>
      old.color != color || old.radius != radius;
}

/// The amber aside with a gold edge.
class HealthNote extends StatelessWidget {
  const HealthNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.horizontal(
      left: Radius.circular(4),
      right: Radius.circular(14),
    ),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.body.tint,
        border: Border(left: BorderSide(color: AppColors.body.fill, width: 3)),
      ),
      child: Text(
        text,
        style: AppText.sans(12, color: AppColors.body.text, height: 1.5),
      ),
    ),
  );
}

/// A small pill that opens a web page or picks a topic.
class HealthPill extends StatelessWidget {
  const HealthPill(
    this.text, {
    super.key,
    required this.onTap,
    this.selected = false,
  });
  final String text;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    selected: selected,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? HealthColors.ink : AppColors.card,
        border: Border.all(
          color: selected ? HealthColors.ink : HealthColors.line,
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppText.sans(
          10,
          weight: 750,
          color: selected ? AppColors.card : HealthColors.moss,
        ),
      ),
    ),
  );
}

class SourceLink extends ConsumerWidget {
  const SourceLink(this.label, this.url, {super.key});
  final String label;
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MergeSemantics(
    child: Semantics(
      link: true,
      child: HealthPill(
        label,
        onTap: () => ref.read(deviceProvider).openLink(Uri.parse(url)),
      ),
    ),
  );
}

/// A line that opens to show more, like the HTML details element.
class HealthDetails extends StatefulWidget {
  const HealthDetails({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  State<HealthDetails> createState() => _HealthDetailsState();
}

class _HealthDetailsState extends State<HealthDetails> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: HealthColors.line)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            expanded: _open,
            child: Pressable(
              scale: 1,
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 15),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: AppText.sans(
                          14,
                          weight: 750,
                          color: HealthColors.ink,
                        ),
                      ),
                    ),
                    ExcludeSemantics(
                      child: Text(
                        _open ? '−' : '+',
                        style: AppText.sans(
                          20,
                          color: HealthColors.ink,
                          height: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(right: 24, bottom: 16),
            child: widget.child,
          ),
      ],
    ),
  );
}

/// A paragraph that ends in a "Read source" link.
class SourcedText extends ConsumerStatefulWidget {
  const SourcedText(this.text, this.url, {super.key});
  final String text;
  final String url;

  @override
  ConsumerState<SourcedText> createState() => _SourcedTextState();
}

class _SourcedTextState extends ConsumerState<SourcedText> {
  late final _link = TapGestureRecognizer()
    ..onTap = () => ref.read(deviceProvider).openLink(Uri.parse(widget.url));

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: '${widget.text} ',
      children: [
        TextSpan(
          text: 'Read source',
          style: const TextStyle(decoration: TextDecoration.underline),
          recognizer: _link,
        ),
      ],
    ),
    style: AppText.sans(13, color: HealthColors.softInk, height: 1.55),
  );
}
