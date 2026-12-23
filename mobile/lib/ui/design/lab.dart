// Switches of the Feel lab that reach the whole app. Only test builds have it.
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'haptics.dart';
import 'tokens.dart';

abstract final class Lab {
  /// False in every store build, which leaves all of this out.
  static const on = kDebugMode || bool.fromEnvironment('FEEL_LAB');

  static final spacing = ValueNotifier(false);

  static bool get slow => timeDilation > 1;
  static set slow(bool slow) => timeDilation = slow ? 5 : 1;

  /// Every value as text, those that were changed marked with a star.
  static String describe() => [
    'Selenya feel settings',
    for (final spring in Motion.springs)
      '${spring.isUsual ? '' : '* '}${spring.name}: ${spring.ms} ms, '
          'bounce ${spring.bounce.toStringAsFixed(2)}',
    for (final effect in HapticEffect.all)
      () {
        final tuning = Haptics.tuning[effect.name];
        final (strength, sharpness) = tuning ?? (1.0, 1.0);
        return '${tuning == null ? '' : '* '}${effect.name}: '
            'strength ${(strength * 100).round()}%, '
            'sharpness ${(sharpness * 100).round()}%';
      }(),
  ].join('\n');

  static void reset() {
    for (final spring in Motion.springs) {
      spring
        ..ms = spring.usualMs
        ..bounce = spring.usualBounce;
    }
    Haptics.tuning.clear();
    slow = false;
    spacing.value = false;
  }
}

/// Draws the 4 pt grid and the padding of every card over [child].
class SpacingOverlay extends StatelessWidget {
  const SpacingOverlay({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Lab.spacing,
    builder: (context, on, child) => Stack(
      fit: StackFit.expand,
      children: [
        child!,
        if (on) const IgnorePointer(child: ExcludeSemantics(child: _Grid())),
      ],
    ),
    child: child,
  );
}

class _Grid extends StatefulWidget {
  const _Grid();
  @override
  State<_Grid> createState() => _GridState();
}

/// Follows scrolling, so it runs all the time while it is on.
class _GridState extends State<_Grid> with SingleTickerProviderStateMixin {
  late final _ticker = createTicker((_) => _look())..start();
  final _cards = ValueNotifier<List<Rect>>(const []);

  void _look() {
    final found = <Rect>[];
    void visit(Element element) {
      if (element.widget is Offstage && (element.widget as Offstage).offstage) {
        return;
      }
      if (element.widget is DesignCard) {
        final box = element.findRenderObject();
        if (box is RenderBox && box.attached && box.hasSize) {
          found.add(box.localToGlobal(Offset.zero) & box.size);
        }
      }
      element.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    _cards.value = found;
  }

  @override
  void initState() {
    super.initState();
    _ticker;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _cards.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _GridPainter(_cards));
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.cards) : super(repaint: cards);
  final ValueNotifier<List<Rect>> cards;

  @override
  void paint(Canvas canvas, Size size) {
    final fine = Paint()..color = const Color(0x1A0070F0);
    final side = Paint()..color = const Color(0x660070F0);
    for (var x = 0.0; x < size.width; x += 4) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 0.5, size.height), fine);
    }
    for (var y = 0.0; y < size.height; y += 4) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 0.5), fine);
    }
    for (final x in [Space.side, size.width - Space.side]) {
      canvas.drawRect(Rect.fromLTWH(x - 0.5, 0, 1, size.height), side);
    }
    for (final card in cards.value) {
      canvas.drawDRRect(
        RRect.fromRectAndRadius(card, const Radius.circular(Corner.card)),
        RRect.fromRectAndRadius(card.deflate(Space.card), Radius.zero),
        Paint()..color = const Color(0x3300A050),
      );
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}
