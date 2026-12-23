import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/content/articles.dart';
import '../design/buttons.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'learn.dart';
import 'page_actions.dart';

class ArticleScreen extends ConsumerStatefulWidget {
  const ArticleScreen({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends ConsumerState<ArticleScreen>
    with PageActions {
  @override
  Widget build(BuildContext context) {
    final article = articleBySlug(widget.slug);
    if (article == null) {
      return SubScreen(
        title: 'Article not found',
        wraps: true,
        note: 'This article is not in the app.',
        children: [
          PillButton(
            'Open Learn',
            look: ButtonLook.dark,
            onTap: () => context.pushReplacement(Routes.insights),
          ),
        ],
      );
    }
    final saved =
        ref
            .watch(bookmarksProvider)
            .value
            ?.any((bookmark) => bookmark['slug'] == article.slug) ??
        false;
    final soft = Palette.of(context).soft;

    return SubScreen(
      title: article.title,
      wraps: true,
      above: '${article.category}, ${article.minutes} minutes',
      aboveTone: topicLook(article.category).tone,
      trailing: PillButton(
        saved ? 'Saved' : 'Save',
        small: true,
        glyph: saved ? Glyphs.check : null,
        look: saved ? ButtonLook.dark : ButtonLook.plain,
        selected: saved,
        onTap: () => _toggle(article.slug, saved),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              for (final paragraph in article.body)
                Text(
                  paragraph,
                  style: TypeScale.body.copyWith(fontSize: 18, height: 1.5),
                ),
              Text(
                'Educational content only, not medical advice. '
                'Talk to a clinician about your health.',
                style: TypeScale.small.copyWith(color: soft),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _toggle(String slug, bool saved) => runEdit(
    () async {
      final store = ref.read(storeProvider);
      await (saved ? store.removeBookmark(slug) : store.addBookmark(slug));
      return null;
    },
    failure: 'Your change could not be saved. Check that your phone has free space, then try again.',
  );
}
