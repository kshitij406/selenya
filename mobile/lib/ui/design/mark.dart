import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

import 'tokens.dart';

/// The Selenya logo in its light and dark page colours: a waxing moon holding a drop.
/// From docs/logo. Do not recolour, rotate or fade it, and leave clear space
/// of at least the drop's width around it.
class SelenyaMark extends StatelessWidget {
  const SelenyaMark({super.key, this.size = 32, this.label});
  final double size;

  /// Spoken name. Leave out where the mark is only decoration.
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    image: label != null,
    label: label,
    child: CustomPaint(
      size: Size.square(size),
      painter: _MarkPainter(
        dark: Palette.of(context).brightness == Brightness.dark,
      ),
    ),
  );
}

/// The two parts, 100 wide and high, for the opening too.
final markMoon = _parsePath(
  'M48.932 13.867A34 34 0 1 0 85.034 56.891A1.5 1.5 0 0 0 82.477 55.480'
  'A25.6 25.6 0 1 1 49.878 16.630A1.5 1.5 0 0 0 48.932 13.867Z',
);
final markDrop = _parsePath(
  'M63.747 22.863C69.248 29.904 73.465 34.128 73.465 41.787'
  'A10.9 10.9 0 0 1 51.665 41.787C51.665 34.128 55.882 29.904 61.383 22.863'
  'A1.5 1.5 0 0 1 63.747 22.863Z',
);

/// The moon is this circle without the hollow.
const markCentre = Offset(52.3, 47.7);
const markRadius = 34.0;
const markHollow = Offset(63.485, 38.314);
const markHollowRadius = 25.6;

Color markMoonColor(bool dark) =>
    dark ? const Color(0xFFFFF1F4) : const Color(0xFF3A1230);
Color markDropColor(bool dark) =>
    dark ? const Color(0xFFFF4468) : const Color(0xFFD9143F);

class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..scale(size.width / 100)
    ..drawPath(markMoon, Paint()..color = markMoonColor(dark))
    ..drawPath(markDrop, Paint()..color = markDropColor(dark));

  @override
  bool shouldRepaint(_MarkPainter old) => old.dark != dark;
}

Path _parsePath(String data) {
  final proxy = _FlutterPath();
  writeSvgPathDataToPath(data, proxy);
  return proxy.path;
}

class _FlutterPath extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      path.cubicTo(a, b, c, d, e, f);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}
