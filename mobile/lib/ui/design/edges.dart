// The soft top and bottom of a scrolling page.
import 'dart:ui' show ImageFilter;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Fades and blurs what scrolls under the top [top] and the bottom [bottom]
/// points of [child]. With nothing underneath, nothing is drawn.
class SoftEdges extends StatefulWidget {
  const SoftEdges({
    super.key,
    required this.child,
    required this.top,
    required this.bottom,
    this.title,
  });
  final Widget child;
  final double top;
  final double bottom;

  /// Takes the place of a large title that has scrolled away.
  final String? title;

  /// A page fades over this far after it starts to scroll.
  static const ramp = Space.s24;

  @override
  State<SoftEdges> createState() => _SoftEdgesState();
}

class _SoftEdgesState extends State<SoftEdges> {
  /// How far the content reaches past the top and the bottom.
  final _past = ValueNotifier<(double, double)>((0, 0));

  @override
  void dispose() {
    _past.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetrics metrics, int depth) {
    if (depth == 0 &&
        metrics.axis == Axis.vertical &&
        metrics.hasContentDimensions) {
      final next = (
        metrics.extentBefore.clamp(0.0, 200.0),
        metrics.extentAfter.clamp(0.0, 200.0),
      );
      if (next != _past.value) _past.value = next;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).top;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _onMetrics(n.metrics, n.depth),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _onMetrics(n.metrics, n.depth),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Fade(
              past: _past,
              top: widget.top,
              bottom: widget.bottom,
              child: widget.child,
            ),
            if (widget.top > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: widget.top,
                child: _Blur(past: _past, atTop: true),
              ),
            if (widget.bottom > 0)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: widget.bottom,
                child: _Blur(past: _past, atTop: false),
              ),
            if (widget.title case final title?)
              Positioned(
                top: inset,
                left: Space.side,
                right: Space.side,
                height: Space.smallButton,
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: ValueListenableBuilder(
                      valueListenable: _past,
                      builder: (context, past, child) {
                        final shown = ((past.$1 - Space.s32) / Space.s24).clamp(
                          0.0,
                          1.0,
                        );
                        return Visibility(
                          visible: shown > 0,
                          child: Opacity(
                            opacity: shown,
                            child: Transform.scale(
                              // From nearly the large title's size.
                              scale: MediaQuery.disableAnimationsOf(context)
                                  ? 1
                                  : 1.3 - 0.3 * shown,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: Center(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.4),
                          style: TypeScale.heading,
                        ),
                      ),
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

/// Blurs most at the very edge, so no line shows where it stops.
class _Blur extends StatelessWidget {
  const _Blur({required this.past, required this.atTop});
  final ValueNotifier<(double, double)> past;
  final bool atTop;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ValueListenableBuilder(
      valueListenable: past,
      builder: (context, past, _) {
        final strength = ((atTop ? past.$1 : past.$2) / SoftEdges.ramp).clamp(
          0.0,
          1.0,
        );
        if (strength == 0) return const SizedBox.shrink();
        return Stack(
          children: [
            for (final (part, sigma) in const [(0.85, 1.5), (0.55, 4.0)])
              Align(
                alignment: atTop ? Alignment.topCenter : Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: part,
                  widthFactor: 1,
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: sigma * strength,
                        sigmaY: sigma * strength,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Fade extends SingleChildRenderObjectWidget {
  const _Fade({
    required this.past,
    required this.top,
    required this.bottom,
    required super.child,
  });
  final ValueNotifier<(double, double)> past;
  final double top;
  final double bottom;

  @override
  _RenderFade createRenderObject(BuildContext context) =>
      _RenderFade(past, top, bottom);

  @override
  void updateRenderObject(BuildContext context, _RenderFade render) => render
    ..top = top
    ..bottom = bottom;
}

class _RenderFade extends RenderProxyBox {
  _RenderFade(this._past, this._top, this._bottom);
  final ValueNotifier<(double, double)> _past;

  double _top;
  set top(double value) {
    if (value == _top) return;
    _top = value;
    markNeedsPaint();
  }

  double _bottom;
  set bottom(double value) {
    if (value == _bottom) return;
    _bottom = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _past.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _past.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    final (before, after) = _past.value;
    // What is left of the content at the very edge.
    double left(double past) => 1 - (past / SoftEdges.ramp).clamp(0.0, 1.0);
    final top = _top == 0 ? 1.0 : left(before);
    final bottom = _bottom == 0 ? 1.0 : left(after);
    if ((top == 1 && bottom == 1) || size.height <= _top + _bottom) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    Color at(double alpha) => Color.fromRGBO(0, 0, 0, alpha);
    // The middle colour bends the line, so the fade has no visible start.
    final mask = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [
        0,
        _top * 0.6 / size.height,
        _top / size.height,
        1 - _bottom / size.height,
        1 - _bottom * 0.6 / size.height,
        1,
      ],
      colors: [
        at(top),
        at(top + (1 - top) * 0.45),
        at(1),
        at(1),
        at(bottom + (1 - bottom) * 0.45),
        at(bottom),
      ],
    );
    final shaderLayer = (layer as ShaderMaskLayer?) ?? ShaderMaskLayer();
    shaderLayer
      ..shader = mask.createShader(Offset.zero & size)
      ..maskRect = offset & size
      ..blendMode = BlendMode.dstIn;
    layer = shaderLayer;
    context.pushLayer(shaderLayer, super.paint, offset);
  }
}
