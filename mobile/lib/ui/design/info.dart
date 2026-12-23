// The small info button, and the sheet that grows from it.
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'tappable.dart';
import 'tokens.dart';

/// Longer words about something on the page: a title and its paragraphs.
@immutable
class Info {
  const Info(this.title, this.text, {this.points = const []});
  final String title;
  final String text;
  final List<String> points;
}

/// Opens [info]. Its icon is small, and takes taps on [Space.target].
class InfoButton extends StatelessWidget {
  const InfoButton(this.info, {super.key, this.round = false});
  final Info info;

  /// In a round button, for the top of a page.
  final bool round;

  @override
  Widget build(BuildContext context) => Tappable(
    label: info.title,
    hint: 'Opens an explanation',
    focusRadius: Corner.round,
    onTap: () {
      final box = context.findRenderObject()! as RenderBox;
      showInfo(context, info, from: box.localToGlobal(Offset.zero) & box.size);
    },
    child: Container(
      width: round ? Space.smallButton : Space.s24,
      height: round ? Space.smallButton : Space.s24,
      decoration: round
          ? BoxDecoration(
              color: Palette.of(context).card,
              shape: BoxShape.circle,
            )
          : null,
      child: Center(
        child: GlyphIcon(
          Glyphs.info,
          size: 20,
          color: round ? Palette.of(context).ink : Palette.of(context).soft,
        ),
      ),
    ),
  );
}

/// Shows [info] in a sheet. It grows from [from], where the finger was.
Future<void> showInfo(BuildContext context, Info info, {Rect? from}) =>
    Navigator.of(context, rootNavigator: true).push(_InfoRoute(info, from));

class _InfoRoute extends PopupRoute<void> {
  _InfoRoute(this.info, this.from);
  final Info info;
  final Rect? from;

  @override
  Color? get barrierColor => const Color(0x661A1114);
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'Close';
  @override
  Duration get transitionDuration => Motion.standard.settling;
  @override
  Duration get reverseTransitionDuration => Motion.quick.settling;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final p = Palette.of(context);
    final insets = MediaQuery.paddingOf(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          Space.s8,
          insets.top + Space.s48,
          Space.s8,
          insets.bottom + Space.s8,
        ),
        child: PullDown(
          onClose: () => Navigator.of(context).maybePop(),
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            label: info.title,
            child: Material(
              color: p.card,
              borderRadius: BorderRadius.circular(Corner.card),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Space.s24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Space.s12,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(info.title, style: TypeScale.section),
                    ),
                    for (final part in info.text.split('\n\n'))
                      Text(part, style: TypeScale.body),
                    for (final point in info.points)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Space.s8,
                        children: [
                          const ExcludeSemantics(child: Text('•')),
                          Expanded(child: Text(point)),
                        ],
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s4),
                      child: PillButton(
                        'Close',
                        look: ButtonLook.plain,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fade = FadeTransition(
      opacity: animation.drive(CurveTween(curve: const Interval(0, 0.4))),
      child: child,
    );
    if (Motion.reduced(context)) return fade;
    final size = MediaQuery.sizeOf(context);
    final at = from?.center ?? size.bottomCenter(Offset.zero);
    return ScaleTransition(
      alignment: Alignment(
        at.dx / size.width * 2 - 1,
        at.dy / size.height * 2 - 1,
      ),
      scale: animation.drive(
        Tween(
          begin: 0.1,
          end: 1.0,
        ).chain(CurveTween(curve: Motion.standard.curve)),
      ),
      child: fade,
    );
  }
}

/// Follows a finger down and closes with a flick or halfway. Otherwise it goes
/// back up. Every sheet also has a button that closes it.
class PullDown extends StatefulWidget {
  const PullDown({super.key, required this.onClose, required this.child});
  final VoidCallback onClose;
  final Widget child;
  @override
  State<PullDown> createState() => _PullDownState();
}

class _PullDownState extends State<PullDown>
    with SingleTickerProviderStateMixin {
  /// How far down it is, in points.
  late final _down = AnimationController.unbounded(vsync: this);

  void _end(double speed) {
    final height = context.size!.height;
    if (speed > 600 || (speed > -200 && _down.value > height / 2)) {
      return widget.onClose();
    }
    _down
        .animateWith(
          SpringSimulation(
            Motion.standard.description,
            _down.value,
            0,
            speed,
            snapToEnd: true,
          ),
        )
        .whenComplete(() {
          if (mounted) Haptics.soft(context);
        });
  }

  @override
  void dispose() {
    _down.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onVerticalDragStart: (_) => _down.stop(),
    onVerticalDragUpdate: (details) =>
        _down.value = math.max(0, _down.value + details.primaryDelta!),
    onVerticalDragEnd: (details) => _end(details.primaryVelocity ?? 0),
    onVerticalDragCancel: () => _end(0),
    child: AnimatedBuilder(
      animation: _down,
      builder: (context, child) =>
          Transform.translate(offset: Offset(0, _down.value), child: child),
      child: widget.child,
    ),
  );
}
