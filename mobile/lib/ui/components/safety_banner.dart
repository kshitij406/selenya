import 'package:material_ui/material_ui.dart';

import '../../domain/engine/safety.dart';
import '../theme.dart';

/// A non-diagnostic care-level notice. It cannot be dismissed: it reflects the
/// current answers and goes away when they no longer apply.
class SafetyBanner extends StatelessWidget {
  const SafetyBanner(this.result, {super.key, this.detailLines = const []});
  final SafetyTriageResult result;

  /// Extra context, such as the dates that led to the notice.
  final List<String> detailLines;

  @override
  Widget build(BuildContext context) {
    final (color, fill, line) = switch (result.urgency) {
      SafetyUrgency.none => (null, 0.0, 0.0),
      SafetyUrgency.routine => (AppColors.yellow600, 0.09, 0.28),
      SafetyUrgency.sameDay => (AppColors.orange500, 0.1, 0.3),
      SafetyUrgency.emergency => (AppColors.red500, 0.1, 0.35),
    };
    if (color == null) return const SizedBox.shrink();
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: fill),
          border: Border.all(color: color.withValues(alpha: line)),
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              result.headline,
              style: AppText.display(16, weight: 600, tracking: 0, height: 1.3),
            ),
            const SizedBox(height: 4),
            Text(
              result.action,
              style: AppText.sans(14, color: AppColors.ink800, height: 1.4),
            ),
            const SizedBox(height: 8),
            for (final reason in result.reasons)
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Text(
                        '•  ',
                        style: AppText.sans(13, color: AppColors.ink650),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        reason.detail,
                        style: AppText.sans(13, color: AppColors.ink650),
                      ),
                    ),
                  ],
                ),
              ),
            if (detailLines.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 5, bottom: 6),
                child: Text(
                  detailLines.join(' · '),
                  style: AppText.sans(12, color: AppColors.ink500),
                ),
              ),
            const SizedBox(height: 5),
            Text(
              result.caveat,
              style: AppText.sans(
                11,
                color: AppColors.ink500,
                style: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
