import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device_facts.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/content/articles.dart';
import '../../domain/setting_keys.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import '../design/tappable.dart';
import '../design/tokens.dart';

const _goalCategory = {
  'cycle': 'Cycle basics',
  'ttc': 'Fertility',
  'pregnancy': 'Pregnancy',
  'peri': 'Perimenopause',
};

/// How a topic looks. A colour only where it means what it means elsewhere.
({Glyph glyph, Tone? tone}) topicLook(String category) => switch (category) {
  'Cycle basics' => (glyph: Glyphs.flow, tone: Tone.period),
  'Symptoms' => (glyph: Glyphs.cramps, tone: Tone.body),
  'Fertility' => (glyph: Glyphs.fertile, tone: Tone.fertile),
  'Pregnancy' => (glyph: Glyphs.bump, tone: null),
  'Perimenopause' => (glyph: Glyphs.temperature, tone: null),
  'Privacy' => (glyph: Glyphs.lock, tone: null),
  _ => (glyph: Glyphs.article, tone: null),
};

Set<Object?> _savedSlugs(WidgetRef ref) => {
  for (final bookmark in ref.watch(bookmarksProvider).value ?? const [])
    bookmark['slug'],
};

String _count(int articles) =>
    articles == 1 ? '1 article' : '$articles articles';

/// Search, the article that suits the goal, the topics and the assistant.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value ?? const {};
    final saved = _savedSlugs(ref);
    final keys = ref.watch(deviceFactsProvider).value?.aiKeys;
    final provider = aiKeyNames.containsKey(settings[SK.aiProvider])
        ? settings[SK.aiProvider]!
        : 'anthropic';
    final allowed = ref.watch(assistantAllowedProvider);
    final connected = keys?.contains(provider);

    // The goal's topic goes first.
    final categories = {for (final article in articles) article.category}
        .toList();
    final chosen = _goalCategory[settings[SK.goal] ?? 'cycle'];
    if (categories.remove(chosen)) categories.insert(0, chosen!);

    final query = _search.text.trim();

    return SubScreen(
      title: 'Learn',
      children: [
        _SearchField(controller: _search, onChanged: () => setState(() {})),
        if (query.isNotEmpty)
          ..._results(query, saved, suggest: allowed && (connected ?? false))
        else ...[
          _Featured(
            article: articles.firstWhere((a) => a.category == categories.first),
            saved: saved,
          ),
          const SectionTitle('Topics'),
          for (var i = 0; i < categories.length; i += 2)
            CardPair(
              _topic(categories[i]),
              i + 1 < categories.length
                  ? _topic(categories[i + 1])
                  : const SizedBox.shrink(),
            ),
          RowsCard(
            rows: [
              if (articles.any((a) => saved.contains(a.slug)))
                CardRow(
                  title: 'Saved',
                  text: _count(
                    articles.where((a) => saved.contains(a.slug)).length,
                  ),
                  glyph: Glyphs.check,
                  onTap: () => _openList(null),
                ),
              _assistant(
                text: !allowed
                    ? 'For adults only'
                    : switch (connected) {
                        null => null,
                        true => 'Ask a question',
                        false => 'Off',
                      },
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _results(
    String query,
    Set<Object?> saved, {
    required bool suggest,
  }) {
    final wanted = query.toLowerCase();
    final found = [
      for (final article in articles)
        if ([
          article.title,
          article.category,
          ...article.body,
        ].join(' ').toLowerCase().contains(wanted))
          article,
    ];
    return [
      Semantics(
        liveRegion: true,
        child: SectionTitle(
          found.isEmpty ? 'Nothing found' : 'Results for “$query”',
        ),
      ),
      if (found.isNotEmpty)
        RowsCard(
          rows: [
            for (final article in found)
              _ArticleRow(article, saved: saved, named: true),
          ],
        )
      else
        DesignCard(
          child: Text(
            suggest
                ? 'Try a broader word, or ask Selenya AI without sharing '
                      'tracker data.'
                : 'Try a broader word.',
          ),
        ),
      if (found.isEmpty && suggest)
        RowsCard(rows: [_assistant(text: 'Ask a question')]),
    ];
  }

  Widget _assistant({required String? text}) => CardRow(
    title: 'Assistant',
    text: text,
    glyph: Glyphs.assistant,
    onTap: () async {
      await context.push(Routes.assistant);
      if (mounted) ref.invalidate(deviceFactsProvider);
    },
  );

  Widget _topic(String category) => _TopicTile(
    category: category,
    count: articles.where((a) => a.category == category).length,
    onTap: () => _openList(category),
  );

  void _openList(String? category) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => _ArticleList(category: category)),
  );
}

/// The articles of one topic, or the saved ones when [category] is null.
class _ArticleList extends ConsumerWidget {
  const _ArticleList({required this.category});
  final String? category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = _savedSlugs(ref);
    final listed = [
      for (final article in articles)
        if (category == null
            ? saved.contains(article.slug)
            : article.category == category)
          article,
    ];
    return SubScreen(
      title: category ?? 'Saved',
      children: [
        if (listed.isEmpty)
          const DesignCard(child: Text('No saved articles.'))
        else
          RowsCard(
            rows: [
              for (final article in listed)
                _ArticleRow(article, saved: saved, named: category == null),
            ],
          ),
      ],
    );
  }
}

class _ArticleRow extends StatelessWidget {
  const _ArticleRow(this.article, {required this.saved, required this.named});
  final Article article;
  final Set<Object?> saved;

  /// Says the topic, where the list mixes several.
  final bool named;

  @override
  Widget build(BuildContext context) {
    final look = topicLook(article.category);
    final facts = [
      if (named) article.category,
      '${article.minutes} minutes',
      if (saved.contains(article.slug)) 'saved',
    ];
    return CardRow(
      title: article.title,
      text: facts.join(', '),
      glyph: look.glyph,
      tone: look.tone,
      onTap: () => context.push(Routes.article(article.slug)),
    );
  }
}

class _Featured extends StatelessWidget {
  const _Featured({required this.article, required this.saved});
  final Article article;
  final Set<Object?> saved;

  @override
  Widget build(BuildContext context) {
    final look = topicLook(article.category);
    final isSaved = saved.contains(article.slug);
    return Tappable(
      onTap: () => context.push(Routes.article(article.slug)),
      scale: 0.98,
      child: DesignCard(
        title: article.category,
        glyph: look.glyph,
        tone: look.tone,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              article.title,
              style: TypeScale.largeTitle.copyWith(fontSize: 26, height: 1.2),
            ),
            Text(
              '${article.minutes} minutes${isSaved ? ', saved' : ''}',
              style: TypeScale.small.copyWith(color: Palette.of(context).soft),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    required this.category,
    required this.count,
    required this.onTap,
  });
  final String category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final look = topicLook(category);
    final colors = look.tone == null ? null : p.tone(look.tone!);
    final ink = colors?.text ?? p.ink;
    return Tappable(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 104),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors?.tint ?? p.card,
          borderRadius: BorderRadius.circular(Space.cardRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 8,
          children: [
            GlyphIcon(look.glyph, size: 32, color: ink),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // A long word shrinks a little instead of breaking.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    category,
                    style: TypeScale.heading.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ),
                Text(
                  _count(count),
                  style: TypeScale.label.copyWith(
                    fontWeight: FontWeight.w400,
                    color: ink,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        spacing: 10,
        children: [
          GlyphIcon(Glyphs.search, size: 20, color: p.soft),
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                label: 'Search articles',
                child: TextField(
                  controller: controller,
                  onChanged: (_) => onChanged(),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Search',
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            RoundButton(
              glyph: Glyphs.close,
              iconSize: 14,
              size: 40,
              label: 'Clear search',
              onTap: () {
                controller.clear();
                onChanged();
              },
            ),
        ],
      ),
    );
  }
}
