import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../components/basics.dart';
import '../theme.dart';
import 'today_model.dart';

/// Colours of the hero panel for one phase.
class HeroStyle {
  const HeroStyle({
    required this.gradients,
    required this.shadow,
    this.ink = AppColors.ink950,
    this.body,
    this.titleRange = (52, 76, 0.17),
    this.titleHeight = 1.02,
  });
  final List<Gradient> gradients;
  final Color shadow;
  final Color ink;
  final Color? body;

  /// Smallest and largest title size, and its share of the screen width.
  final (double, double, double) titleRange;
  final double titleHeight;

  static const _sentence = (32.0, 42.0, 0.095);

  static RadialGradient _glow(double x, double y, Color color, double radius) =>
      RadialGradient(
        center: Alignment(x * 2 - 1, y * 2 - 1),
        radius: radius,
        colors: [color, color.withValues(alpha: 0)],
      );

  static final _teal = HeroStyle(
    gradients: [
      const LinearGradient(
        begin: Alignment(-0.5, -1),
        end: Alignment(0.5, 1),
        colors: [Color(0xFFD4F3EF), Color(0xFF77CFCE), Color(0xFF48AEB5)],
        stops: [0, 0.58, 1],
      ),
      _glow(0.26, 0.12, const Color(0xA3FFFFFF), 0.5),
    ],
    shadow: const Color(0x80B3425B),
  );

  static HeroStyle _rose({required bool sentence}) => HeroStyle(
    gradients: [
      const LinearGradient(
        begin: Alignment(-0.6, -1),
        end: Alignment(0.6, 1),
        colors: [Color(0xFFFFF1EC), Color(0xFFF5C6C1), Color(0xFFECA19F)],
        stops: [0, 0.62, 1],
      ),
      _glow(0.74, 0.18, const Color(0xBFFFFFFF), 0.4),
    ],
    shadow: const Color(0x80B3425B),
    titleRange: sentence ? _sentence : (52, 76, 0.17),
    titleHeight: sentence ? 1.1 : 1.02,
  );

  static final _peri = HeroStyle(
    gradients: [
      const LinearGradient(
        begin: Alignment(-0.5, -1),
        end: Alignment(0.5, 1),
        colors: [Color(0xFF65356F), Color(0xFF4F1F60), Color(0xFF391440)],
        stops: [0, 0.66, 1],
      ),
      _glow(0.16, 0.11, const Color(0x4DF2B7D4), 0.5),
      _glow(0.88, 0.78, const Color(0x47D7A95B), 0.55),
    ],
    shadow: const Color(0x8043144C),
    ink: const Color(0xFFFFF9FC),
    titleRange: _sentence,
    titleHeight: 1.1,
  );

  static final pregnancy = HeroStyle(
    gradients: [
      const LinearGradient(
        begin: Alignment(-0.5, -1),
        end: Alignment(0.5, 1),
        colors: [Color(0xFFFFE6D4), Color(0xFFF8C59F), Color(0xFFECA978)],
        stops: [0, 0.65, 1],
      ),
      _glow(0.5, 0.25, const Color(0xB8FFFFFF), 0.45),
    ],
    shadow: const Color(0x80A24B29),
    body: const Color(0xFF795040),
    titleRange: (34, 44, 0.095),
    titleHeight: 1.02,
  );

  static HeroStyle of(HeroTone tone) => switch (tone) {
    HeroTone.ovulation || HeroTone.fertile => _teal,
    HeroTone.peri => _peri,
    HeroTone.empty => _rose(sentence: true),
    HeroTone.period || HeroTone.cycle => _rose(sentence: false),
  };
}

/// The full-width panel that names the day. Swiping moves by one day.
class TodayHero extends StatelessWidget {
  const TodayHero({
    super.key,
    required this.style,
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
    this.figure,
    this.footnote,
    this.minHeight = 300,
  });
  final HeroStyle style;
  final String eyebrow;
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  /// Drawn above the text instead of the thin circles.
  final Widget? figure;
  final String? footnote;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final (smallest, largest, share) = style.titleRange;
    final width = MediaQuery.sizeOf(context).width;
    const radius = BorderRadius.vertical(bottom: Radius.circular(40));
    final eyebrowStyle = AppText.sans(15, weight: 700, color: style.ink);
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: style.shadow,
            offset: const Offset(0, 22),
            blurRadius: 40,
            spreadRadius: -26,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            for (final gradient in style.gradients)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: gradient),
                ),
              ),
            Positioned.fill(
              child: CustomPaint(painter: _HeroLines(circles: figure == null)),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                figure == null ? 40 : 18,
                24,
                20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: minHeight - (figure == null ? 60 : 38),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.35,
                      child: Column(
                        children: [
                          ?figure,
                          Text(
                            eyebrow,
                            textAlign: TextAlign.center,
                            style: eyebrowStyle,
                          ),
                          const SizedBox(height: 4),
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: AppText.display(
                                (width * share)
                                    .clamp(smallest, largest)
                                    .toDouble(),
                                weight: 700,
                                color: style.ink,
                                height: style.titleHeight,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 260),
                            child: Text(
                              body,
                              textAlign: TextAlign.center,
                              style: AppText.sans(
                                12,
                                color:
                                    style.body ??
                                    style.ink.withValues(alpha: 0.72),
                                height: 1.45,
                              ),
                            ),
                          ),
                          if (footnote case final footnote?) ...[
                            const SizedBox(height: 6),
                            Text(
                              footnote,
                              textAlign: TextAlign.center,
                              style: eyebrowStyle,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: _action(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _action() {
    final color = style.ink.withValues(alpha: 0.75);
    return Pressable(
      onTap: onAction,
      label: action,
      excludeChildSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0x6BFFFDF9),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            Flexible(
              child: Text(
                action,
                textAlign: TextAlign.center,
                style: AppText.sans(14, weight: 650, color: color),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xBFFFFDF9),
              ),
              child: Text(
                '›',
                textScaler: TextScaler.noScaling,
                style: AppText.display(
                  17,
                  weight: 650,
                  color: AppColors.ink800,
                  height: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two thin circles, the seed and the soft hill at the bottom.
class _HeroLines extends CustomPainter {
  const _HeroLines({required this.circles});
  final bool circles;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawOval(
      Rect.fromLTWH(
        -size.width * 0.18,
        size.height * 0.87,
        size.width * 1.36,
        size.height * 0.5,
      ),
      Paint()..color = const Color(0x2EFFFCF8),
    );
    if (!circles) return;
    final line = Paint()
      ..color = const Color(0x1F4E2D38)
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(const Offset(93, 100), 135, line);
    paintDashedOval(
      canvas,
      Rect.fromCircle(
        center: Offset(size.width - 65.5, size.height - 139.5),
        radius: 117.5,
      ),
      line,
    );
    canvas
      ..save()
      ..translate(size.width - 67.5, 66.5)
      ..rotate(41 * math.pi / 180);
    const seed = Rect.fromLTWH(-10.5, -19.5, 21, 39);
    final shape = RRect.fromRectAndCorners(
      seed,
      topLeft: const Radius.elliptical(21, 39),
      bottomRight: const Radius.elliptical(21, 39),
    );
    canvas
      ..drawRRect(shape, Paint()..color = const Color(0x47FFFFFF))
      ..drawRRect(
        shape,
        Paint()
          ..color = const Color(0x73FFFFFF)
          ..style = PaintingStyle.stroke,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_HeroLines old) => old.circles != circles;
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

/// The budding seed above the pregnancy week.
class GrowthMark extends StatelessWidget {
  const GrowthMark({super.key});
  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(176, 142), painter: _GrowthPainter());
}

class _GrowthPainter extends CustomPainter {
  const _GrowthPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0x248F492E)
      ..style = PaintingStyle.stroke;
    void turned(Offset centre, double degrees, void Function() draw) {
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate(degrees * math.pi / 180);
      draw();
      canvas.restore();
    }

    turned(const Offset(88, 71), -17, () {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 126, height: 126),
        line,
      );
    });
    turned(const Offset(88, 74.5), 27, () {
      paintDashedOval(
        canvas,
        Rect.fromCenter(center: Offset.zero, width: 98, height: 103),
        line,
      );
    });
    turned(const Offset(92, 67), 24, () {
      final body = Rect.fromCenter(center: Offset.zero, width: 62, height: 78);
      canvas
        ..drawOval(
          body.shift(const Offset(0, 14)),
          Paint()
            ..color = const Color(0x2E6F3022)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
        )
        ..drawArc(
          Rect.fromCenter(center: const Offset(26, 24), width: 37, height: 21),
          -0.6,
          2.6,
          false,
          Paint()
            ..color = const Color(0xC7954833)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8,
        )
        ..drawOval(
          body,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment(-0.6, -1),
              end: Alignment(0.6, 1),
              colors: [Color(0xFFD7825F), Color(0xFFA9533E)],
            ).createShader(body),
        )
        ..drawOval(
          body,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.26, -0.46),
              radius: 0.45,
              colors: [Color(0x9EFFFFFF), Color(0x00FFFFFF)],
            ).createShader(body),
        );
    });
  }

  @override
  bool shouldRepaint(_GrowthPainter old) => false;
}

/// Follows the finger sideways and moves by one day when let go far enough.
class DaySwipe extends StatefulWidget {
  const DaySwipe({super.key, required this.onMove, required this.child});

  /// +1 for the next day, -1 for the previous one.
  final ValueChanged<int> onMove;
  final Widget child;

  @override
  State<DaySwipe> createState() => _DaySwipeState();
}

class _DaySwipeState extends State<DaySwipe>
    with SingleTickerProviderStateMixin {
  late final _offset = AnimationController.unbounded(vsync: this, value: 0);
  static const _settle = Duration(milliseconds: 280);

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  Future<void> _end(DragEndDetails details, double width) async {
    final velocity = details.primaryVelocity ?? 0;
    final far = _offset.value.abs() >= width * 0.2 || velocity.abs() >= 350;
    final agrees = velocity == 0 || velocity.sign == _offset.value.sign;
    if (!far || !agrees || _offset.value == 0) {
      _offset.animateTo(0, duration: _settle, curve: AppMotion.easeOut);
      return;
    }
    final direction = _offset.value < 0 ? 1 : -1;
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _offset.animateTo(
        -direction * width,
        duration: _settle ~/ 2,
        curve: Curves.easeIn,
      );
    }
    if (!mounted) return;
    widget.onMove(direction);
    // The new day arrives from the side the gesture came from.
    _offset.value = MediaQuery.disableAnimationsOf(context)
        ? 0
        : direction * 38.0;
    _offset.animateTo(0, duration: _settle, curve: AppMotion.easeOut);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragStart: (_) => _offset.stop(),
      onHorizontalDragUpdate: (details) =>
          _offset.value += details.primaryDelta ?? 0,
      onHorizontalDragEnd: (details) => _end(details, box.maxWidth),
      child: AnimatedBuilder(
        animation: _offset,
        builder: (context, child) => Transform.translate(
          offset: Offset(_offset.value, 0),
          child: Opacity(
            opacity: 1 - math.min(_offset.value.abs() / 620, 0.35),
            child: child,
          ),
        ),
        child: widget.child,
      ),
    ),
  );
}
