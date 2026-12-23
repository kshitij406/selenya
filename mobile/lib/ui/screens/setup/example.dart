// The small example on the welcome page: the ring of Summary with made-up days.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../design/card.dart';
import '../../design/cycle_ring.dart';
import '../../design/mark.dart';
import '../../design/motion.dart';
import '../../design/opening.dart';
import '../../design/petal.dart';
import '../../design/summary_model.dart' show DayNote;
import '../../design/tokens.dart';
import 'frame.dart';

/// The logo with the example under it. Plays once: a period is logged day by
/// day, and then the estimate for the next one appears. The days exist only
/// here. Nothing of them is saved.
///
/// It takes the height it is given. With little, the logo stands in the ring.
/// With less, or with large text, only the logo is left.
class WelcomePicture extends StatefulWidget {
  const WelcomePicture({super.key, required this.starts, required this.seen});

  /// False while the opening still covers the page.
  final bool starts;

  /// It has played already, so only its end shows.
  final bool seen;

  static const length = Duration(seconds: 4);

  @override
  State<WelcomePicture> createState() => _WelcomePictureState();
}

class _WelcomePictureState extends State<WelcomePicture>
    with SingleTickerProviderStateMixin {
  static const _slots = 31;
  static const _periodDays = 4;
  static const _expectedFrom = 26;

  late final _time = AnimationController(
    vsync: this,
    duration: WelcomePicture.length,
    value: widget.seen ? 1 : 0,
  )..addListener(_follow);
  late int _step = _stepAt(_time.value);

  /// Up to [_periodDays] that many days are logged. After those, one expected
  /// day more with each step.
  static const _steps = _periodDays + _slots - _expectedFrom;

  static int _stepAt(double time) {
    final ms = time * WelcomePicture.length.inMilliseconds;
    const first = 500, day = 450, pause = 2500, petal = 130;
    if (ms < first) return 0;
    if (ms < pause) return math.min(_periodDays, 1 + (ms - first) ~/ day);
    return math.min(_steps, _periodDays + 1 + (ms - pause) ~/ petal);
  }

  late List<DayMark> _days = _daysAt(_step);

  static List<DayMark> _daysAt(int step) => [
    for (var day = 0; day < _slots; day++)
      if (day < math.min(step, _periodDays))
        const DayMark.period()
      else if (day >= _expectedFrom && day - _expectedFrom < step - _periodDays)
        const DayMark.expectedPeriod()
      else
        const DayMark.upcoming(),
  ];

  void _follow() {
    final step = _stepAt(_time.value);
    if (step == _step) return;
    setState(() {
      _step = step;
      _days = _daysAt(step);
    });
  }

  void _play() {
    if (Motion.reduced(context)) {
      _time.value = 1;
    } else if (widget.starts && _time.isDismissed) {
      _time.forward();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _play();
  }

  @override
  void didUpdateWidget(WelcomePicture old) {
    super.didUpdateWidget(old);
    _play();
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  static const _logo = 56.0;

  /// From this ring on the words fit into it. Smaller ones have them beside.
  static const _wide = 180.0;
  static const _widest = 260.0;
  static const _beside = 160.0;
  static const _least = 92.0;

  Widget _mark(double size) => OpeningPlace.mark(
    child: SelenyaMark(size: size, label: 'Selenya'),
  );

  Widget _ring(double size, [Widget centre = const SizedBox.shrink()]) =>
      SizedBox.square(
        dimension: size,
        child: CycleRing(
          days: _days,
          selected: (_step - 1).clamp(0, _periodDays - 1),
          onSelected: (_) {},
          dateOf: (_) => '',
          still: true,
          centre: centre,
        ),
      );

  Widget _words() {
    final estimated = _step > _periodDays;
    return CrossFade(
      id: '$estimated',
      child: estimated
          ? RingCentre(
              top: 'Period in',
              value:
                  '${_expectedFrom - _periodDays + 1}–${_slots - _periodDays}',
              unit: 'days',
              note: DayNote.estimate.text,
              tone: Tone.period,
            )
          : RingCentre(
              top: 'Day',
              value: '${math.max(1, math.min(_step, _periodDays))}',
              unit: 'of your cycle',
            ),
    );
  }

  Widget _label(BuildContext context) => Text(
    'Example',
    textAlign: TextAlign.center,
    style: TypeScale.smallStrong.copyWith(color: Palette.of(context).soft),
  );

  /// The ring with the words on its right, each in the middle of its half.
  Widget _side(BuildContext context, double size, {Widget? middle}) => Row(
    children: [
      Expanded(
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(child: _ring(size)),
              ?middle,
            ],
          ),
        ),
      ),
      Expanded(
        child: ExcludeSemantics(
          child: SizedBox(
            height: size,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(children: [_label(context), _words()]),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _said(Widget child) => Semantics(
    container: true,
    explicitChildNodes: true,
    image: true,
    label:
        'Example with made-up days: a logged period, and an estimate of when '
        'the next one may start.',
    child: child,
  );

  Widget _under(Widget card) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Space.gap,
    children: [_mark(_logo), _said(card)],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      // Only the tightest layout uses the last bit, see [SetupFrame.above].
      final most = room.maxHeight, all = most - SetupFrame.spare;
      final card = all - _logo - Space.gap - 2 * Space.card;
      final label =
          MediaQuery.textScalerOf(context).scale(TypeScale.small.fontSize!) *
              TypeScale.small.height! +
          Space.s8;
      if (TypeScale.isLarge(context) || most < _least) {
        return Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: _mark(math.min(most, _logo)),
        );
      }
      if (card - label >= _wide) {
        return _under(
          DesignCard(
            child: ExcludeSemantics(
              child: Column(
                spacing: Space.s8,
                children: [
                  _label(context),
                  _ring(math.min(card - label, _widest), _words()),
                ],
              ),
            ),
          ),
        );
      }
      if (card >= _least) {
        return _under(
          DesignCard(child: _side(context, math.min(card, _beside))),
        );
      }
      final size = math.min(most, _beside);
      return _said(_side(context, size, middle: _mark(size * 0.36)));
    },
  );
}
