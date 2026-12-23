import 'package:material_ui/material_ui.dart';

import '../../domain/assistant_safety.dart';
import '../../domain/engine/safety.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/grow_route.dart';
import '../design/rows.dart';
import '../design/tokens.dart';

/// On every page of the assistant, whatever was typed, without a key, a
/// connection or a known age. It promises nothing about the check of messages.
class UrgentHelpRow extends StatelessWidget {
  const UrgentHelpRow({super.key});

  @override
  Widget build(BuildContext context) {
    const title = 'Need urgent help?';
    void open() =>
        Navigator.of(context)
            .push(GrowRoute<void>(builder: (_) => const UrgentHelpPage()));
    // Only the title where there is little room, so that it always fits.
    if (TypeScale.isLarge(context) || View.of(context).viewInsets.bottom > 0) {
      return PillButton(
        title,
        glyph: Glyphs.warning,
        look: ButtonLook.tinted,
        onTap: open,
      );
    }
    return RowsCard(
      rows: [
        CardRow(
          title: title,
          text: 'Selenya can miss an emergency. Do not wait for an answer.',
          glyph: Glyphs.warning,
          onTap: open,
        ),
      ],
    );
  }
}

/// The app's emergency advice. Everything on it is part of the app.
class UrgentHelpPage extends StatelessWidget {
  const UrgentHelpPage({super.key});

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'Urgent help',
    plain: true,
    children: [
      NoticeCard(
        title: SafetyUrgency.emergency.headline,
        text: SafetyUrgency.emergency.action,
        glyph: Glyphs.warning,
        small: 'Selenya cannot tell whether you need care. If you are worried, get help, also when nothing here fits.',
      ),
      RowsCard(
        rows: [
          for (final (:title, :text) in urgentHelp)
            TextRow(title: title, text: text),
        ],
      ),
    ],
  );
}
