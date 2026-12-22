import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/tracker_catalog.dart';
import '../components/basics.dart';
import '../components/dialogs.dart';
import '../components/health.dart';
import '../theme.dart';

/// Reorders and hides the sections of the daily log.
class TrackersScreen extends ConsumerStatefulWidget {
  const TrackersScreen({super.key});

  @override
  ConsumerState<TrackersScreen> createState() => _TrackersScreenState();
}

class _TrackersScreenState extends ConsumerState<TrackersScreen> {
  late TrackerCustomization _customization;
  String? _loaded;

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

  void _toggle(String id) {
    final hidden = _customization.hidden;
    _set(
      hidden: hidden.contains(id)
          ? [...hidden.where((other) => other != id)]
          : [...hidden, id],
    );
  }

  Future<void> _save() async {
    final store = ref.read(storeProvider);
    final saved = await trySave(
      context,
      () => store.setSetting(
        trackerCustomizationKey,
        jsonEncode(_customization.toJson()),
      ),
    );
    if (saved && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final stored =
        ref.watch(settingsProvider).value?[trackerCustomizationKey] ?? '';
    if (stored != _loaded) {
      _loaded = stored;
      _customization = _decode(stored);
    }
    final sections = [
      for (final id in _customization.order)
        trackerCatalog.firstWhere((section) => section.id == id),
    ];
    final readOnly = ref.watch(partnerViewProvider).active;
    final visibleCount = sections.length - _customization.hidden.length;

    return HealthPage(
      title: 'Customize tracking',
      backLabel: 'Close without saving',
      children: [
        HealthHero(
          kicker: 'Your daily log',
          title: 'Keep only what matters.',
          children: [
            const SizedBox(height: 12),
            Text(
              'Reorder sections and hide the ones you do not use. '
              'Existing entries are never deleted.',
              style: healthLede,
            ),
          ],
        ),
        HealthPanel(
          title: 'Tracker sections',
          aside: '$visibleCount visible',
          children: [
            const SizedBox(height: 6),
            for (final (index, section) in sections.indexed)
              _SortRow(
                key: ValueKey(section.id),
                section: section,
                visible: !_customization.hidden.contains(section.id),
                last: index == sections.length - 1,
                onUp: readOnly || index == 0 ? null : () => _move(index, -1),
                onDown: readOnly || index == sections.length - 1
                    ? null
                    : () => _move(index, 1),
                onToggle:
                    readOnly ||
                        !_customization.hidden.contains(section.id) &&
                            visibleCount <= 1
                    ? null
                    : () => _toggle(section.id),
              ),
          ],
        ),
        const HealthNote(
          'Hiding changes the log-sheet layout only. Historical data, '
          'reports, patterns, imports, and exports keep all entries.',
        ),
        if (readOnly)
          const HealthNote(partnerReadOnlyText)
        else ...[
          HealthAction('Save tracker layout', onTap: _save),
          HealthAction(
            'Restore default order',
            secondary: true,
            onTap: () => setState(() => _customization = _defaults),
          ),
        ],
      ],
    );
  }
}

class _SortRow extends StatelessWidget {
  const _SortRow({
    super.key,
    required this.section,
    required this.visible,
    required this.last,
    required this.onUp,
    required this.onDown,
    required this.onToggle,
  });
  final TrackerSection section;
  final bool visible;
  final bool last;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: HealthColors.line)),
    ),
    child: Row(
      spacing: 14,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text(
                section.label,
                style: AppText.sans(14, weight: 700, color: HealthColors.ink),
              ),
              Text(
                '${section.description} · ${section.itemCount} '
                '${section.itemCount == 1 ? 'item' : 'items'}',
                style: AppText.sans(10, color: HealthColors.softInk),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            _MoveButton('↑', label: 'Move ${section.label} up', onTap: onUp),
            _MoveButton(
              '↓',
              label: 'Move ${section.label} down',
              onTap: onDown,
            ),
            _Toggle(
              on: visible,
              label: '${visible ? 'Hide' : 'Show'} ${section.label}',
              onTap: onToggle,
            ),
          ],
        ),
      ],
    ),
  );
}

class _MoveButton extends StatelessWidget {
  const _MoveButton(this.arrow, {required this.label, required this.onTap});
  final String arrow;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    excludeChildSemantics: true,
    scale: 0.94,
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.28 : 1,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: HealthColors.line),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          arrow,
          textScaler: TextScaler.noScaling,
          style: AppText.sans(14, color: HealthColors.ink),
        ),
      ),
    ),
  );
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.on, required this.label, required this.onTap});
  final bool on;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    toggled: on,
    onTap: onTap,
    child: Container(
      width: 45,
      height: 27,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: on ? HealthColors.moss : const Color(0xFFDED6D9),
        borderRadius: BorderRadius.circular(99),
      ),
      child: AnimatedAlign(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 21,
          height: 21,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x2634272E),
                offset: Offset(0, 2),
                blurRadius: 5,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
