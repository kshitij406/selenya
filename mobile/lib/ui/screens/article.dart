import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/articles.dart';
import '../components/basics.dart';
import '../components/dialogs.dart';
import '../theme.dart';

class ArticleScreen extends ConsumerWidget {
  const ArticleScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final article = articleBySlug(slug);
    if (article == null) {
      return const OverlayPage(title: '', child: SizedBox());
    }
    final saved =
        ref
            .watch(bookmarksProvider)
            .value
            ?.any((bookmark) => bookmark['slug'] == slug) ??
        false;
    final store = ref.watch(storeProvider);

    return OverlayPage(
      title: article.category,
      trailing: _SaveButton(
        saved: saved,
        onTap: () => unawaited(
          trySave(
            context,
            () => saved ? store.removeBookmark(slug) : store.addBookmark(slug),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              article.title,
              style: AppText.display(26, weight: 800, height: 1.2),
            ),
          ),
          const SizedBox(height: 8),
          Text('${article.minutes} min read', style: AppText.muted),
          const SizedBox(height: 20),
          for (final paragraph in article.body)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(paragraph, style: AppText.sans(16, height: 1.6)),
            ),
          Text(
            'Educational content only — not medical advice. '
            'Talk to a clinician about your health.',
            style: AppText.muted,
          ),
        ],
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.saved, required this.onTap});
  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: 'Save',
    toggled: saved,
    excludeChildSemantics: true,
    scale: 0.94,
    onTap: onTap,
    child: Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xB8FFFDF9),
        border: Border.all(color: AppColors.lineSoft),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        saved ? '★' : '☆',
        textScaler: TextScaler.noScaling,
        style: AppText.display(24, color: AppColors.ink800, height: 1),
      ),
    ),
  );
}
