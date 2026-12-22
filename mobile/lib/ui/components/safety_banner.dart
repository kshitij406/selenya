import 'package:material_ui/material_ui.dart';

import '../../domain/engine/safety.dart';
import '../design/card.dart';
import '../design/glyphs.dart';

/// A non-diagnostic care-level notice. It cannot be dismissed: it reflects the
/// current answers and goes away when they no longer apply.
class SafetyBanner extends StatelessWidget {
  const SafetyBanner(this.result, {super.key, this.detailLines = const []});
  final SafetyTriageResult result;

  /// Extra context, such as the dates that led to the notice.
  final List<String> detailLines;

  @override
  Widget build(BuildContext context) => result.urgency == SafetyUrgency.none
      ? const SizedBox.shrink()
      : Semantics(
          container: true,
          liveRegion: true,
          child: NoticeCard(
            title: result.headline,
            text: result.action,
            glyph: Glyphs.warning,
            points: [
              for (final reason in result.reasons) reason.detail,
              if (detailLines.isNotEmpty) detailLines.join(' · '),
            ],
            small: result.caveat,
          ),
        );
}
