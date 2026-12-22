import 'package:material_ui/material_ui.dart';

import '../../data/health_store.dart';
import '../../data/legacy_migration.dart';
import '../theme.dart';
import 'basics.dart';
import 'icons.dart';

/// Shown when the app cannot open its data. Nothing is ever deleted here.
class StartupErrorScreen extends StatelessWidget {
  const StartupErrorScreen({
    super.key,
    required this.error,
    required this.onRetry,
  });
  final Object error;
  final VoidCallback onRetry;

  bool get _moving => error is LegacyMigrationFailed;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PaperBackground(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.contentWidth,
              ),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 16,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.rose100,
                        border: Border.all(color: AppColors.rose200),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const SelenyaMark(
                        size: 34,
                        color: AppColors.rose700,
                      ),
                    ),
                    const SectionLabel('Startup interrupted'),
                    Semantics(
                      header: true,
                      child: Text(
                        _moving
                            ? 'Your data hasn’t moved yet.'
                            : 'Selenya couldn’t open.',
                        style: AppText.pageTitle(context),
                      ),
                    ),
                    Text(
                      _moving
                          ? 'This version could not copy your health data from '
                                'the previous one. Nothing was deleted: it is '
                                'all still on this phone. Please don’t '
                                'uninstall Selenya or clear its storage, '
                                'because that would delete it. Try again and, '
                                'if this keeps happening, share the technical '
                                'detail below.'
                          : 'Your local health data has not been deleted. '
                                'Reload the app and, if this keeps happening, '
                                'share the technical detail below.',
                      style: AppText.muted,
                    ),
                    CtaButton(
                      _moving ? 'Try again' : 'Reload Selenya',
                      onTap: onRetry,
                    ),
                    Text(
                      'Technical detail',
                      style: AppText.sans(
                        13,
                        weight: 750,
                        color: AppColors.ink500,
                      ),
                    ),
                    // Only the type: an error's own text could hold user data.
                    SelectableText(
                      error is DatabaseKeyMissing || _moving
                          ? '$error'
                          : '${error.runtimeType}',
                      style: AppText.sans(11, height: 1.45),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
