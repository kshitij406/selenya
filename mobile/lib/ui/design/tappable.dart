import 'package:material_ui/material_ui.dart';

import 'grow_route.dart';
import 'tokens.dart';

/// Makes [child] a button: it shrinks under the finger, shows keyboard focus
/// and takes taps on at least [Space.target] each way.
class Tappable extends StatefulWidget {
  const Tappable({
    super.key,
    required this.onTap,
    required this.child,
    this.onDown,
    this.scale = Motion.pressed,
    this.label,
    this.value,
    this.selected,
    this.toggled,
    this.expanded,
    this.hint,
    this.focusRadius = Corner.card,
  });
  final VoidCallback? onTap;

  /// Called when the finger goes down, before a tap is certain.
  final VoidCallback? onDown;
  final Widget child;
  final double scale;

  /// Replaces what [child] says to a screen reader.
  final String? label;
  final String? value;
  final bool? selected;
  final bool? toggled;

  /// Whether what this opens is in view.
  final bool? expanded;

  /// What a tap does, for a screen reader, when it is not obvious.
  final String? hint;
  final double focusRadius;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _down = false;
  bool _focused = false;

  void _press(bool down) {
    if (down) widget.onDown?.call();
    setState(() => _down = down);
  }

  /// What this opens can grow out of it.
  void _tap() {
    TapSource.remember(context);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      value: widget.value,
      selected: widget.selected,
      toggled: widget.toggled,
      expanded: widget.expanded,
      hint: widget.hint,
      onTap: widget.onTap == null ? null : _tap,
      excludeSemantics: widget.label != null,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _tap(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: enabled ? (_) => _press(true) : null,
          onTapUp: enabled ? (_) => _press(false) : null,
          onTapCancel: enabled ? () => _press(false) : null,
          onTap: widget.onTap == null ? null : _tap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: Space.target,
              minHeight: Space.target,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.focusRadius),
                  border: _focused
                      ? Border.all(
                          color: Palette.of(context).ink,
                          width: 3,
                          strokeAlign: BorderSide.strokeAlignOutside,
                        )
                      : null,
                ),
                child: AnimatedScale(
                  scale: _down ? widget.scale : 1,
                  duration: Motion.time(context, Motion.press),
                  curve: Motion.press.curve,
                  child: Pressed(down: _down, child: widget.child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether a finger is on the [Tappable] around it, for a part that reacts by
/// itself, such as a switch.
class Pressed extends InheritedWidget {
  const Pressed({super.key, required this.down, required super.child});
  final bool down;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Pressed>()?.down ?? false;

  @override
  bool updateShouldNotify(Pressed old) => old.down != down;
}
