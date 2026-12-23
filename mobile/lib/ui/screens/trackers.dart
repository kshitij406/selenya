// Which sections Log shows, and in what order.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/tracker_catalog.dart';
import '../components/dialogs.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/haptics.dart';
import '../design/loading.dart';
import '../design/rows.dart';
import '../design/segments.dart';
import '../design/tappable.dart';
import '../design/tokens.dart';

const _glyphs = {
  'flow': Glyphs.flow,
  'symptoms': Glyphs.cramps,
  'mood': Glyphs.good,
  'discharge': Glyphs.discharge,
  'intimacy': Glyphs.intimacy,
  'fertility': Glyphs.fertile,
  'digestion': Glyphs.indigestion,
  'movement': Glyphs.activity,
  'wellbeing': Glyphs.lifestyle,
  'sleep': Glyphs.sleep,
  'contraception': Glyphs.contraception,
  'care': Glyphs.care,
  'measurements': Glyphs.weight,
  'notes': Glyphs.edit,
};

const _up = Glyph.line('M5 15l7-7 7 7', 3);

/// Reorders and hides the sections of the daily log.
class TrackersScreen extends ConsumerStatefulWidget {
  const TrackersScreen({super.key});

  @override
  ConsumerState<TrackersScreen> createState() => _TrackersScreenState();
}

class _TrackersScreenState extends ConsumerState<TrackersScreen> {
  late TrackerCustomization _customization;
  String? _loaded;
  bool _ordering = false;
  bool _busy = false;

  static TrackerCustomization get _defaults =>
      TrackerCustomization(order: defaultTrackerOrder, hidden: const []);

  static TrackerCustomization _decode(String stored) {
    if (stored.isEmpty) return _defaults;
    try {
      return normalizeTrackerCustomization(jsonDecode(stored));
    } on FormatException {
      return _defaults;
    }
  }

  void _set({List<String>? order, List<String>? hidden}) => setState(
    () => _customization = TrackerCustomization(
      order: order ?? _customization.order,
      hidden: hidden ?? _customization.hidden,
    ),
  );

  void _move(int index, int direction) {
    final order = [..._customization.order];
    final id = order.removeAt(index);
    order.insert(index + direction, id);
    _set(order: order);
  }

  void _show(String id, bool show) => _set(
    hidden: show
        ? [..._customization.hidden.where((other) => other != id)]
        : [..._customization.hidden, id],
  );

  Future<void> _save() async {
    if (_busy) return;
    _busy = true;
    final store = ref.read(storeProvider);
    final saved = await trySave(
      context,
      () => store.setSetting(
        trackerCustomizationKey,
        jsonEncode(_customization.toJson()),
      ),
    );
    _busy = false;
    if (saved && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const LoadingPage(label: 'Loading what you log');
    }
    final stored = settings[trackerCustomizationKey] ?? '';
    if (stored != _loaded) {
      _loaded = stored;
      _customization = _decode(stored);
    }
    final sections = [
      for (final id in _customization.order)
        trackerCatalog.firstWhere((section) => section.id == id),
    ];
    final hidden = _customization.hidden;
    final readOnly = ref.watch(partnerViewProvider).active;
    final shown = sections.length - hidden.length;

    Widget toggle(TrackerSection section) {
      final on = !hidden.contains(section.id);
      final last = on && shown <= 1;
      final items = section.itemCount == 1 ? 'item' : 'items';
      final text = last
          ? 'At least one section stays on.'
          : '${section.description} · ${section.itemCount} $items';
      final change = readOnly || last
          ? null
          : (bool show) => _show(section.id, show);
      // Beside an icon and a switch, large text would break inside words.
      return TypeScale.isLarge(context)
          ? _LargeSwitchRow(
              key: ValueKey(section.id),
              title: section.label,
              text: text,
              on: on,
              onChanged: change,
            )
          : SwitchRow(
              key: ValueKey(section.id),
              title: section.label,
              text: text,
              glyph: _glyphs[section.id]!,
              on: on,
              onChanged: change,
            );
    }

    return SubScreen(
      title: 'What you log',
      close: true,
      note: '$shown of ${sections.length} shown',
      bottom: readOnly
          ? null
          : PillButton('Save', look: ButtonLook.dark, onTap: _save),
      children: [
        if (readOnly) const DesignCard(child: Text(partnerReadOnlyText)),
        Segments<bool>(
          label: 'What to change',
          values: const {false: 'Show or hide', true: 'Change order'},
          selected: _ordering,
          onSelect: (ordering) => setState(() => _ordering = ordering),
        ),
        RowsCard(
          rows: [
            for (final (index, section) in sections.indexed)
              if (_ordering)
                _OrderRow(
                  key: ValueKey(section.id),
                  section: section,
                  shown: !hidden.contains(section.id),
                  onUp: readOnly || index == 0 ? null : () => _move(index, -1),
                  onDown: readOnly || index == sections.length - 1
                      ? null
                      : () => _move(index, 1),
                )
              else
                toggle(section),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Hiding only changes what Log shows. Your entries are never '
            'deleted, and history, reports, patterns, imports and exports '
            'keep all of them.',
            textAlign: TextAlign.center,
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        ),
        if (!readOnly)
          PillButton(
            'Restore default order',
            look: ButtonLook.plain,
            onTap: () => setState(() => _customization = _defaults),
          ),
      ],
    );
  }
}

/// The switch below the words, over the whole width.
class _LargeSwitchRow extends StatelessWidget {
  const _LargeSwitchRow({
    super.key,
    required this.title,
    required this.text,
    required this.on,
    required this.onChanged,
  });
  final String title;
  final String text;
  final bool on;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Tappable(
    scale: 0.98,
    focusRadius: 12,
    label: '$title, $text',
    toggled: on,
    onTap: onChanged == null
        ? null
        : () {
            Haptics.tick();
            onChanged!(!on);
          },
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(title, style: TypeScale.heading),
            Text(
              text,
              style: TypeScale.small.copyWith(color: Palette.of(context).soft),
            ),
            PetalSwitch(on: on, enabled: onChanged != null),
          ],
        ),
      ),
    ),
  );
}

/// A section with its two move buttons. With large text they go below.
class _OrderRow extends StatelessWidget {
  const _OrderRow({
    super.key,
    required this.section,
    required this.shown,
    required this.onUp,
    required this.onDown,
  });
  final TrackerSection section;
  final bool shown;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final large = TypeScale.isLarge(context);
    Widget move(Glyph glyph, String way, VoidCallback? onTap) => Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: RoundButton(
        glyph: glyph,
        iconSize: 18,
        label: 'Move ${section.label} $way',
        onTap: onTap,
      ),
    );
    final name = MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(section.label, style: TypeScale.heading),
          Text(
            shown ? 'Shown' : 'Hidden',
            style: TypeScale.small.copyWith(color: p.soft),
          ),
        ],
      ),
    );
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [move(_up, 'up', onUp), move(Glyphs.down, 'down', onDown)],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [name, buttons],
            )
          : Row(
              spacing: 12,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.inset,
                    shape: BoxShape.circle,
                  ),
                  child: GlyphIcon(
                    _glyphs[section.id]!,
                    size: 25,
                    color: p.ink,
                  ),
                ),
                Expanded(child: name),
                buttons,
              ],
            ),
    );
  }
}
