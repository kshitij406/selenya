import 'dart:convert';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/content_source.dart';
import '../../domain/content/pregnancy_guide.dart';
import '../../domain/dates.dart';
import '../../domain/engine/pregnancy.dart';
import '../../domain/engine/safety.dart';
import '../components/basics.dart';
import '../components/safety_banner.dart';
import '../theme.dart';

const _checklistKey = 'pregnancyChecklistCompleted';

const _ink = Color(0xFF34272E);
const _softInk = Color(0xFF75626C);
const _coral = Color(0xFFF1617D);
const _coralSoft = Color(0xFFFFE1E6);
const _moss = Color(0xFF217B70);
const _mossSoft = Color(0xFFDCEFEB);
const _line = Color(0x1C46333C);

const _datingReferenceLabels = {
  'clinician-edd': 'Clinician-assigned due date',
  'lmp': 'Last-period start',
  'conception': 'Conception date',
  'ivf-day-3': 'Day-3 embryo-transfer date',
  'ivf-day-5': 'Day-5 embryo-transfer date',
};

enum _Tab {
  week('This week'),
  checklist('Checklist'),
  questions('Questions');

  const _Tab(this.label);
  final String label;
}

class PregnancyScreen extends ConsumerStatefulWidget {
  const PregnancyScreen({super.key});

  @override
  ConsumerState<PregnancyScreen> createState() => _PregnancyScreenState();
}

class _PregnancyScreenState extends ConsumerState<PregnancyScreen> {
  var _tab = _Tab.week;
  int? _selectedWeek;

  // The original never shows the saved ticks again: the list starts empty on
  // each visit, and the first tick replaces what was saved.
  final _completed = <String>{};

  void _toggle(String id) {
    setState(() {
      if (!_completed.remove(id)) _completed.add(id);
    });
    ref
        .read(storeProvider)
        .setSetting(_checklistKey, jsonEncode(_completed.toList()));
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final dating = storedPregnancyDating(
      ref.watch(profileProvider).requireValue,
      ref.watch(settingsProvider).requireValue,
    );
    final current = dating == null ? null : pregnancyTimeline(dating, today);
    if (current == null) {
      return const OverlayPage(
        title: 'Pregnancy',
        backLabel: 'Close',
        child: _DatingMissing(),
      );
    }

    final log = ref
        .watch(logsProvider)
        .requireValue
        .firstWhereOrNull((log) => log.date == today);
    final safety = evaluateSafetyTriage(
      buildSafetyTriageInput(log?.safetyCheckIn, pregnancyStatus: 'confirmed'),
    );
    final locale = Localizations.localeOf(context).toString();
    final reference =
        '${_datingReferenceLabels[current.dating.method]}: '
        '${formatShort(current.dating.inputDate, locale)}';

    return OverlayPage(
      title: 'Pregnancy guide',
      backLabel: 'Close pregnancy guide',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (safety.urgency != SafetyUrgency.none)
            Semantics(
              container: true,
              label: 'Safety notice',
              child: SafetyBanner(safety),
            ),
          _Hero(current: current, reference: reference, locale: locale),
          _Tabs(selected: _tab, onSelect: (tab) => setState(() => _tab = tab)),
          ...switch (_tab) {
            _Tab.week => _week(current),
            _Tab.checklist => _checklist(),
            _Tab.questions => _questions(),
          },
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '$reference · Educational only, not prenatal care',
              textAlign: TextAlign.center,
              style: _lede,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _week(PregnancyTimeline current) {
    final selected = _selectedWeek ??= math.min(current.week, 42);
    final week = pregnancyWeekDetail(selected);
    void select(int value) => setState(() => _selectedWeek = value);
    return [
      Row(
        spacing: 10,
        children: [
          _WeekArrow(
            symbol: '‹',
            label: 'Previous week',
            onTap: selected == 0
                ? null
                : () => select(math.max(0, selected - 1)),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                week.title,
                textAlign: TextAlign.center,
                style: _serif(22),
              ),
            ),
          ),
          _WeekArrow(
            symbol: '›',
            label: 'Next week',
            onTap: selected == 42
                ? null
                : () => select(math.min(42, selected + 1)),
          ),
        ],
      ),
      if (selected != current.week)
        Pressable(
          onTap: () => select(current.week),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: _line),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Text(
              'Return to your current week',
              textAlign: TextAlign.center,
              style: AppText.sans(14, weight: 750, color: _ink),
            ),
          ),
        ),
      _Panel(
        children: [
          const _Kicker('Development'),
          const SizedBox(height: 7),
          _Heading('What is taking shape', style: _serif(25)),
          const SizedBox(height: 10),
          Text(week.development, style: _lede),
        ],
      ),
      _Panel(
        children: [
          const _Kicker('Your body'),
          const SizedBox(height: 9),
          Text(week.body, style: _lede),
          const SizedBox(height: 14),
          _Note(week.overview),
        ],
      ),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: const BoxDecoration(
          color: _mossSoft,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
            bottomRight: Radius.circular(24),
            bottomLeft: Radius.circular(8),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Kicker('One useful focus', color: Color(0xFF174F49)),
            const SizedBox(height: 7),
            _Heading(
              week.focus,
              style: _serif(23, color: const Color(0xFF174F49)),
            ),
            const SizedBox(height: 6),
            Text(
              'Your own care team’s dates and advice take priority over general '
              'week-by-week information.',
              style: AppText.sans(
                12,
                color: const Color(0xFF174F49),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
      const _Note(
        'Bleeding heavier than spotting, severe persistent belly pain, trouble '
        'breathing, fainting, fluid leaking, or a noticeable reduction in baby '
        'movement can need immediate care. Contact emergency services or your '
        'maternity team; do not wait for an app.',
      ),
    ];
  }

  List<Widget> _checklist() {
    final total = pregnancyChecklists.expand((group) => group.items).length;
    final completion = total == 0
        ? 0
        : (_completed.length / total * 100).round();
    return [
      _Panel(
        children: [
          _SectionHead('Your plan', '$completion% complete'),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: _Bar(
              value: completion / 100,
              height: 7,
              colors: const [_coral, _coral],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'A flexible private list. Nothing here replaces the schedule made '
            'with your prenatal-care team.',
            style: _lede,
          ),
        ],
      ),
      for (final group in pregnancyChecklists)
        _Panel(
          key: ValueKey(group.id),
          children: [
            _SectionHead(group.title, group.weeks),
            const SizedBox(height: 6),
            for (final item in group.items)
              _CheckRow(
                item: item,
                checked: _completed.contains(item.id),
                last: item == group.items.last,
                onTap: () => _toggle(item.id),
              ),
          ],
        ),
    ];
  }

  List<Widget> _questions() => [
    _Panel(
      children: [
        const _Kicker('Quick answers'),
        const SizedBox(height: 8),
        _Heading(
          'Questions that deserve calm answers.',
          style: _serif(34, height: 0.96, tracking: -0.045),
        ),
        const SizedBox(height: 14),
        for (final faq in pregnancyFaqs)
          _Faq(key: ValueKey(faq.id), faq: faq, onOpen: _open),
      ],
    ),
    _Panel(
      children: [
        const _Kicker('Reviewed sources'),
        const SizedBox(height: 9),
        Text(
          'Content is original and grounded in current public-health guidance.',
          style: _lede,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final source in pregnancySources)
              _Source(source: source, onTap: () => _open(source.url)),
          ],
        ),
      ],
    ),
  ];

  void _open(String url) => ref.read(deviceProvider).openLink(Uri.parse(url));
}

final _lede = AppText.sans(14, color: _softInk, height: 1.55);

TextStyle _serif(
  double size, {
  Color color = _ink,
  double height = 1.15,
  double tracking = 0,
}) => AppText.display(
  size,
  weight: 600,
  color: color,
  height: height,
  tracking: tracking,
);

class _DatingMissing extends StatelessWidget {
  const _DatingMissing();

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _DashedBorder(),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Column(
        children: [
          Text(
            'Check the pregnancy date',
            textAlign: TextAlign.center,
            style: _serif(22),
          ),
          const SizedBox(height: 7),
          Text(
            'The dating source is missing or outside the supported pregnancy '
            'window. Update it in pregnancy settings.',
            textAlign: TextAlign.center,
            style: AppText.sans(13, color: _softInk, height: 1.45),
          ),
        ],
      ),
    ),
  );
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x2E46333C);
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22)),
      );
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 7) {
        canvas.drawPath(metric.extractPath(at, at + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => false;
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.current,
    required this.reference,
    required this.locale,
  });
  final PregnancyTimeline current;
  final String reference;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final provisional = current.dating.provisional;
    final elapsed = current.week * 7 + current.dayOfWeek;
    return Container(
      constraints: const BoxConstraints(minHeight: 188),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFEFE), Color(0xFFFFEEEE)],
        ),
        border: Border.all(color: const Color(0x24F1617D)),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
          bottomRight: Radius.circular(30),
          bottomLeft: Radius.circular(9),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x175C3A46),
            offset: Offset(0, 20),
            blurRadius: 46,
          ),
        ],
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
                border: Border.all(color: const Color(0x1AF1617D), width: 30),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Kicker('Trimester ${current.trimester}'),
                const SizedBox(height: 2),
                _Heading(
                  '${current.week} weeks, ${current.dayOfWeek} days.',
                  style: _serif(
                    (MediaQuery.sizeOf(context).width * 0.1).clamp(34, 48),
                    height: 0.96,
                    tracking: -0.045,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${provisional ? 'Estimated due date' : 'Due date'} '
                  '${formatLong(current.estimatedDueDate, locale)} · '
                  '${current.daysRemaining} days on the calendar',
                  style: _lede,
                ),
                const SizedBox(height: 12),
                _Note(
                  '$reference · '
                  '${provisional ? 'Provisional until reviewed by your prenatal-care team' : 'Clinician assigned'}',
                ),
                const SizedBox(height: 11),
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _Bar(
                      value: elapsed / 280,
                      height: 5,
                      colors: const [_coral, Color(0xFFEFA537)],
                    ),
                  ),
                ),
                const SizedBox(height: 3),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.height, required this.colors});
  final double value;
  final double height;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: _coralSoft,
      borderRadius: BorderRadius.circular(999),
    ),
    child: FractionallySizedBox(
      widthFactor: value.clamp(0, 1),
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    ),
  );
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelect});
  final _Tab selected;
  final ValueChanged<_Tab> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0xADFFFFFF),
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      spacing: 4,
      children: [
        for (final tab in _Tab.values)
          Expanded(
            child: Pressable(
              selected: tab == selected,
              onTap: () => onSelect(tab),
              child: Container(
                constraints: const BoxConstraints(minHeight: 38),
                alignment: Alignment.center,
                decoration: tab == selected
                    ? BoxDecoration(
                        color: _ink,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x2934272E),
                            offset: Offset(0, 7),
                            blurRadius: 16,
                          ),
                        ],
                      )
                    : null,
                child: Text(
                  tab.label,
                  textAlign: TextAlign.center,
                  style: AppText.sans(
                    12,
                    weight: 750,
                    color: tab == selected ? Colors.white : _softInk,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _WeekArrow extends StatelessWidget {
  const _WeekArrow({
    required this.symbol,
    required this.label,
    required this.onTap,
  });
  final String symbol;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    excludeChildSemantics: true,
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xC7FFFFFF),
          border: Border.all(color: _line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F46333C),
              offset: Offset(0, 8),
              blurRadius: 20,
            ),
          ],
        ),
        child: Text(
          symbol,
          textScaler: TextScaler.noScaling,
          style: AppText.sans(20, color: _ink, height: 1),
        ),
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xD1FFFFFF),
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0E3F2D36),
          offset: Offset(0, 12),
          blurRadius: 32,
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _Kicker extends StatelessWidget {
  const _Kicker(this.text, {this.color = _coral});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    semanticsLabel: text,
    style: AppText.sans(11, weight: 800, color: color, tracking: 0.14),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: style));
}

class _SectionHead extends StatelessWidget {
  const _SectionHead(this.title, this.detail);
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 16,
      children: [
        Flexible(
          flex: 3,
          child: _Heading(
            title,
            style: _serif(25, height: 1.05, tracking: -0.025),
          ),
        ),
        Flexible(
          flex: 2,
          child: Text(detail, style: AppText.sans(11, color: _softInk)),
        ),
      ],
    ),
  );
}

/// The gold-edged caution box.
class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.horizontal(
      left: Radius.circular(4),
      right: Radius.circular(14),
    ),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xB3FFF4D5),
        border: Border(left: BorderSide(color: Color(0xFFD99A24), width: 3)),
      ),
      child: Text(
        text,
        style: AppText.sans(12, color: const Color(0xFF695126), height: 1.5),
      ),
    ),
  );
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.item,
    required this.checked,
    required this.last,
    required this.onTap,
  });
  final PregnancyChecklistItem item;
  final bool checked;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Pressable(
      toggled: checked,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: last ? null : const Border(bottom: BorderSide(color: _line)),
        ),
        child: Row(
          spacing: 14,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: checked ? _moss : null,
                border: Border.all(
                  color: checked ? _moss : const Color(0x3D46333C),
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(9),
              ),
              child: checked
                  ? const ExcludeSemantics(
                      child: Icon(Icons.check, size: 16, color: Colors.white),
                    )
                  : null,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    item.label,
                    style: AppText.sans(14, weight: 700, color: _ink),
                  ),
                  Text(
                    item.detail,
                    style: AppText.sans(11, color: _softInk, height: 1.4),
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

class _Faq extends StatefulWidget {
  const _Faq({super.key, required this.faq, required this.onOpen});
  final PregnancyFaq faq;
  final ValueChanged<String> onOpen;

  @override
  State<_Faq> createState() => _FaqState();
}

class _FaqState extends State<_Faq> {
  bool _open = false;
  late final _link = TapGestureRecognizer()
    ..onTap = () => widget.onOpen(widget.faq.sourceUrl);

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: _line)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            expanded: _open,
            child: Pressable(
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        widget.faq.question,
                        style: AppText.sans(14, weight: 750, color: _ink),
                      ),
                    ),
                    ExcludeSemantics(
                      child: Text(
                        _open ? '−' : '+',
                        style: AppText.sans(20, color: _ink, height: 1),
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
            child: Text.rich(
              TextSpan(
                text: '${widget.faq.answer} ',
                children: [
                  TextSpan(
                    text: 'Read source',
                    recognizer: _link,
                    style: const TextStyle(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
              style: AppText.sans(13, color: _softInk, height: 1.55),
            ),
          ),
      ],
    ),
  );
}

class _Source extends StatelessWidget {
  const _Source({required this.source, required this.onTap});
  final ContentSource source;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    label: source.label,
    onTap: onTap,
    excludeSemantics: true,
    child: Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          source.label,
          style: AppText.sans(10, weight: 750, color: _moss),
        ),
      ),
    ),
  );
}
