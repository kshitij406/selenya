// Port of app/src/content/trackerCatalog.ts. The text was generated from the TypeScript source by
// app/scripts/fixtures/content.export.ts, so it matches word for word.
library;

import '../daily_log.dart';

class TrackerSection {
  const TrackerSection({
    required this.id,
    required this.label,
    required this.description,
    required this.itemCount,
  });
  final String id;
  final String label;
  final String description;
  final int itemCount;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'description': description,
    'itemCount': itemCount,
  };
}

const String trackerCustomizationKey = 'trackerCustomization';

const List<TrackerSection> trackerCatalog = [
  TrackerSection(
    id: 'flow',
    label: 'Period flow',
    description: 'Bleeding level and clots',
    itemCount: 4,
  ),
  TrackerSection(
    id: 'symptoms',
    label: 'Symptoms',
    description: 'Pain, digestion, energy, skin, and body changes',
    itemCount: 32,
  ),
  TrackerSection(
    id: 'mood',
    label: 'Mood',
    description: 'Emotions, energy, and focus',
    itemCount: 14,
  ),
  TrackerSection(
    id: 'discharge',
    label: 'Discharge',
    description: 'Texture and spotting',
    itemCount: 9,
  ),
  TrackerSection(
    id: 'intimacy',
    label: 'Sex & drive',
    description: 'Private intimacy notes',
    itemCount: 12,
  ),
  TrackerSection(
    id: 'fertility',
    label: 'Fertility',
    description: 'Basal temperature, ovulation tests, and pregnancy tests',
    itemCount: 6,
  ),
  TrackerSection(
    id: 'digestion',
    label: 'Digestion',
    description: 'Appetite, nausea, bloating, and stool changes',
    itemCount: 8,
  ),
  TrackerSection(
    id: 'movement',
    label: 'Movement',
    description: 'How your body moved today',
    itemCount: 10,
  ),
  TrackerSection(
    id: 'wellbeing',
    label: 'Daily context',
    description: 'Lifestyle events that can add context to patterns',
    itemCount: 11,
  ),
  TrackerSection(
    id: 'sleep',
    label: 'Sleep',
    description: 'Quality, timing, and interruptions',
    itemCount: 8,
  ),
  TrackerSection(
    id: 'contraception',
    label: 'Contraception',
    description: 'Private adherence notes',
    itemCount: 9,
  ),
  TrackerSection(
    id: 'care',
    label: 'Care & medication',
    description: 'What helped you feel better',
    itemCount: 11,
  ),
  TrackerSection(
    id: 'measurements',
    label: 'Daily measurements',
    description: 'Weight, water, sleep, and steps',
    itemCount: 4,
  ),
  TrackerSection(
    id: 'notes',
    label: 'Notes',
    description: 'Free-form private context',
    itemCount: 1,
  ),
];

List<String> get defaultTrackerOrder => [
  for (final section in trackerCatalog) section.id,
];

class TrackerCustomization {
  const TrackerCustomization({required this.order, required this.hidden});
  final List<String> order;
  final List<String> hidden;

  Map<String, Object?> toJson() => {'order': order, 'hidden': hidden};
}

/// Keeps known ids in their stored order and appends sections added later.
TrackerCustomization normalizeTrackerCustomization(Object? value) {
  final stored = value is Map ? value : const <Object?, Object?>{};
  final known = defaultTrackerOrder;
  Iterable<String> valid(Object? ids) =>
      (stringList(ids) ?? const <String>[]).where(known.contains);
  return TrackerCustomization(
    order: {...valid(stored['order']), ...known}.toList(),
    hidden: valid(stored['hidden']).toSet().toList(),
  );
}
