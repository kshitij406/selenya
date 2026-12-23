// Dated contraception history. Port of the regimen part of app/src/db/schema.ts.
import 'daily_log.dart';
import 'engine/cycle.dart';
import 'engine/prediction_context.dart' show isHormonalContraception;

extension type ContraceptionRegimen(JsonMap json) {
  String get id => json['id'] as String;
  String get method => json['method'] as String;
  String? get productName => json['productName'] as String?;
  ISODate get startDate => json['startDate'] as String;

  /// Unset means still active.
  ISODate? get endDate => json['endDate'] as String?;
  num? get renewalIntervalDays => json['renewalIntervalDays'] as num?;
  ISODate? get nextRenewalDate => json['nextRenewalDate'] as String?;
  String? get notes => json['notes'] as String?;
}

/// Most recently started first. Entries that start on the same day come out
/// in reverse storage order, as the original comparator does.
List<ContraceptionRegimen> sortRegimens(List<ContraceptionRegimen> entries) {
  final indexed = entries.indexed.toList()
    ..sort((a, b) {
      final byDate = b.$2.startDate.compareTo(a.$2.startDate);
      return byDate != 0 ? byDate : b.$1.compareTo(a.$1);
    });
  return [for (final (_, entry) in indexed) entry];
}

/// The regimen active on [date], if any.
ContraceptionRegimen? activeContraceptionRegimen(
  List<ContraceptionRegimen> entries,
  ISODate date,
) => entries.where((entry) => _activeOn(entry, date)).firstOrNull;

bool _activeOn(ContraceptionRegimen entry, ISODate date) {
  final end = entry.endDate;
  return entry.startDate.compareTo(date) <= 0 &&
      (end == null || end.isEmpty || end.compareTo(date) >= 0);
}

/// Whether [setupAnswer] still counts on [date]. It has no dates of its own,
/// so an entry for the same method that has started takes over from it.
bool setupMethodCounts(
  String setupAnswer,
  List<ContraceptionRegimen> entries,
  ISODate date,
) => !entries.any(
  (entry) =>
      entry.method == setupAnswer && entry.startDate.compareTo(date) <= 0,
);

/// Whether a hormonal method is in use on [date]. Which methods are hormonal
/// is the rule that setup uses.
bool hormonalOn(
  ISODate date,
  String setupAnswer,
  List<ContraceptionRegimen> entries,
) =>
    entries.any(
      (entry) =>
          isHormonalContraception(entry.method) && _activeOn(entry, date),
    ) ||
    (isHormonalContraception(setupAnswer) &&
        setupMethodCounts(setupAnswer, entries, date));
