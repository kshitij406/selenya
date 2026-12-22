import 'package:material_ui/material_ui.dart';

import '../components/basics.dart';
import '../theme.dart';

final playStoreUri = Uri.parse(
  'https://play.google.com/store/apps/details?id=app.lunara.mobile',
);
final koFiUri = Uri.parse('https://ko-fi.com/kshitijj');

/// Shown once in the life of an install, on the way out of the app.
Future<void> showSupportPrompt(
  BuildContext context,
  Future<void> Function(Uri uri) openLink,
) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  backgroundColor: const Color(0x00000000),
  barrierColor: const Color(0x731E1416),
  builder: (context) {
    void open(Uri uri) {
      Navigator.pop(context);
      openLink(uri);
    }

    return SafeArea(
      minimum: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        decoration: BoxDecoration(
          color: AppColors.paper50,
          borderRadius: BorderRadius.circular(24),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Enjoying Selenya?',
                  style: AppText.display(20, weight: 700, tracking: -0.02),
                ),
              ),
              Text(
                'A rating helps other people find a private, local-first '
                'alternative. If Selenya has been useful to you, a small tip '
                'helps keep it maintained.',
                style: AppText.muted,
              ),
              const SizedBox(height: 4),
              CtaButton('Rate on Play Store', onTap: () => open(playStoreUri)),
              Pressable(
                onTap: () => open(koFiUri),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 50),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0x1F000000)),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Support on Ko-fi',
                    style: AppText.sans(
                      16,
                      weight: 600,
                      color: AppColors.ink800,
                    ),
                  ),
                ),
              ),
              Pressable(
                onTap: () => Navigator.pop(context),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  child: Text(
                    'Not now',
                    style: AppText.sans(14, color: AppColors.ink500),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  },
);
