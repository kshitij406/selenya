import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'tappable.dart';
import 'tokens.dart';

enum MainTab {
  summary('Summary', Glyphs.summary),
  calendar('Calendar', Glyphs.calendar),
  cycles('Cycles', Glyphs.cycles);

  const MainTab(this.label, this.glyph);
  final String label;
  final Glyph glyph;
}

/// The three tabs' page with the bar floating over it. The bar's height counts
/// as bottom padding, so a page ends above it.
class TabFrame extends StatelessWidget {
  const TabFrame({
    super.key,
    required this.active,
    required this.onSelect,
    required this.onLog,
    required this.child,
    this.logLabel = 'Log today',
  });
  final MainTab active;
  final ValueChanged<MainTab> onSelect;
  final VoidCallback onLog;
  final String logLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    body: child,
    bottomNavigationBar: FloatingTabBar(
      active: active,
      onSelect: onSelect,
      onLog: onLog,
      logLabel: logLabel,
    ),
  );
}

/// The bar that floats over the page, with the round button for logging.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.active,
    required this.onSelect,
    required this.onLog,
    this.blur = true,
    this.logLabel = 'Log today',
  });
  final MainTab active;

  /// Also called for the active tab, so the page can scroll to the top.
  final ValueChanged<MainTab> onSelect;
  final VoidCallback onLog;
  final String logLabel;

  /// Off gives a solid bar, for phones where blur drops frames.
  final bool blur;

  /// More vivid colours behind the glass, 1.7 times the saturation.
  static const _vivid = ColorFilter.matrix([
    1.5510, -0.5005, -0.0505, 0, 0, //
    -0.1490, 1.1995, -0.0505, 0, 0, //
    -0.1490, -0.5005, 1.6495, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final glass = blur && !MediaQuery.highContrastOf(context);
    final text = MediaQuery.textScalerOf(context).scale(12);
    final height = 64 + math.max(0, text - 12) * 4 / 3;
    final shape = BorderRadius.circular(height / 2);

    final bar = Container(
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: glass ? p.glass : p.card,
        borderRadius: shape,
        border: Border.all(color: p.glassEdge),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            alignment: AlignmentDirectional(active.index - 1, 0),
            duration: Motion.time(context, Motion.quick),
            curve: Motion.quick.curve,
            child: FractionallySizedBox(
              widthFactor: 1 / MainTab.values.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.inset,
                  borderRadius: BorderRadius.circular(height / 2 - 4),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final tab in MainTab.values)
                Expanded(
                  child: _Tab(
                    tab,
                    active: tab == active,
                    onTap: () {
                      if (tab != active) Haptics.tick(context);
                      onSelect(tab);
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(Space.side, 0, Space.side, Space.s24),
      child: Row(
        spacing: Space.s8,
        children: [
          Expanded(
            child: CustomPaint(
              painter: _Shadow(p.shadow),
              child: SizedBox(
                height: height,
                child: ClipRRect(
                  borderRadius: shape,
                  child: glass
                      ? BackdropFilter(
                          filter: ui.ImageFilter.compose(
                            outer: _vivid,
                            inner: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                          ),
                          child: bar,
                        )
                      : bar,
                ),
              ),
            ),
          ),
          CustomPaint(
            painter: _Shadow(p.shadow),
            child: RoundButton(
              glyph: Glyphs.plus,
              label: logLabel,
              onTap: onLog,
              size: 64,
              iconSize: 28,
              look: ButtonLook.main,
            ),
          ),
        ],
      ),
    );
  }
}

/// A soft shadow round a capsule, left out under it so that it does not
/// darken the glass.
class _Shadow extends CustomPainter {
  const _Shadow(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(shape.outerRect.inflate(60))
          ..addRRect(shape),
      )
      ..drawRRect(
        shape.shift(const Offset(0, 8)),
        BoxShadow(color: color, blurRadius: 28).toPaint(),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Shadow old) => old.color != color;
}

class _Tab extends StatelessWidget {
  const _Tab(this.tab, {required this.active, required this.onTap});
  final MainTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final color = active ? p.period.text : p.ink;
    return Tappable(
      onTap: onTap,
      label: tab.label,
      selected: active,
      focusRadius: Corner.round,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 2,
          children: [
            GlyphIcon(tab.glyph, size: 25, color: color),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s8),
              // All three stop growing at the same size, so they stay alike.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tab.label,
                    style: TypeScale.tinyStrong.copyWith(color: color),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
