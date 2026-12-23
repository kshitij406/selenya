import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'rows.dart';
import 'tokens.dart';

/// A [RowsCard] whose rows close up when they are taken away, and open when
/// they come back. The card itself goes with its last row.
class ClosingRows<T> extends StatefulWidget {
  const ClosingRows({
    super.key,
    required this.items,
    required this.idOf,
    required this.builder,
    this.above,
  });
  final List<T> items;
  final Object Function(T) idOf;
  final Widget Function(T) builder;

  /// Goes and comes with the card, such as its heading.
  final Widget? above;

  @override
  State<ClosingRows<T>> createState() => _ClosingRowsState<T>();
}

class _ClosingRowsState<T> extends State<ClosingRows<T>> {
  late List<T> _shown = widget.items;

  @override
  void didUpdateWidget(ClosingRows<T> old) {
    super.didUpdateWidget(old);
    // Those on their way out keep their place between the others.
    final next = [...widget.items];
    final ids = {for (final item in next) widget.idOf(item)};
    for (final (index, item) in _shown.indexed) {
      if (!ids.contains(widget.idOf(item))) {
        next.insert(index.clamp(0, next.length), item);
      }
    }
    _shown = next;
  }

  @override
  Widget build(BuildContext context) {
    if (_shown.isEmpty) return const SizedBox.shrink();
    final ids = {for (final item in widget.items) widget.idOf(item)};
    final first = widget.items.isEmpty ? null : widget.idOf(widget.items.first);
    return Closing(
      open: ids.isNotEmpty,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.gap,
        children: [
          ?widget.above,
          RowsCard(
            rows: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in _shown)
                    Closing(
                      key: ValueKey(widget.idOf(item)),
                      open: ids.contains(widget.idOf(item)),
                      onClosed: () => setState(
                        () => _shown = [
                          for (final other in _shown)
                            if (widget.idOf(other) != widget.idOf(item)) other,
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.idOf(item) != first) const RowLine(),
                          widget.builder(item),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
