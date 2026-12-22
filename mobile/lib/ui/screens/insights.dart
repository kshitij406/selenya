import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/content/articles.dart';
import '../../domain/setting_keys.dart';
import '../components/basics.dart';
import '../components/icons.dart';
import '../theme.dart';

const _goalCategory = {
  'cycle': 'Cycle basics',
  'ttc': 'Fertility',
  'pregnancy': 'Pregnancy',
  'peri': 'Perimenopause',
};

/// The accent and soft fill of each collection.
(Color, Color) _tone(String category) => switch (category) {
  'Fertility' => (AppColors.teal600, AppColors.teal100),
  'Symptoms' => (AppColors.clay500, AppColors.clay100),
  'Perimenopause' || 'Pregnancy' => (AppColors.yellow600, AppColors.yellow100),
  'Privacy' => (AppColors.ink650, AppColors.paper200),
  _ => (AppColors.rose500, AppColors.rose100),
};

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key, this.scroll});
  final ScrollController? scroll;

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  final _search = TextEditingController();
  final _sectionKeys = {
    for (final article in articles) article.category: GlobalKey(),
  };

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _jumpTo(String category) =>
      Scrollable.ensureVisible(_sectionKeys[category]!.currentContext!);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value ?? const {};
    final bookmarks = ref.watch(bookmarksProvider).value ?? const [];
    final saved = {for (final bookmark in bookmarks) bookmark['slug']};
    final featured = _goalCategory[settings[SK.goal] ?? 'cycle'];
    final categories = _sectionKeys.keys.toList();
    if (categories.remove(featured)) categories.insert(0, featured!);

    final query = _search.text.trim();
    final normalized = query.toLowerCase();
    final gutter = AppLayout.gutter(context);

    Widget inset(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: child,
    );

    // Not an AppPage: the category ribbon runs to the screen edges.
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        controller: widget.scroll,
        padding: EdgeInsets.only(
          top: 18,
          bottom: 38 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: AppLayout.contentWidth + gutter * 2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                inset(
                  const PageTitleBlock(
                    kicker: 'Knowledge for your season',
                    title: 'Read, ask, notice',
                    text:
                        'Calm explanations for the questions that rarely fit '
                        'into a search bar.',
                  ),
                ),
                const SizedBox(height: 19),
                inset(const _AssistantFeature()),
                const SizedBox(height: 19),
                inset(
                  _SearchField(
                    controller: _search,
                    onChanged: () => setState(() {}),
                  ),
                ),
                const SizedBox(height: 19),
                if (normalized.isNotEmpty)
                  inset(_results(query, normalized))
                else ...[
                  _Ribbon(categories: categories, onTap: _jumpTo),
                  // Each section starts with 18 px of its own, so a jump from
                  // the ribbon leaves that much room above the heading.
                  const SizedBox(height: 1),
                  for (final (index, category) in categories.indexed) ...[
                    if (index > 0) const SizedBox(height: 17),
                    Padding(
                      key: _sectionKeys[category],
                      padding: const EdgeInsets.only(top: 18),
                      child: inset(_collection(index, category, saved)),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _collection(int position, String category, Set<Object?> saved) {
    final inCategory = articles
        .where((article) => article.category == category)
        .toList();
    final (accent, soft) = _tone(category);
    return _Section(
      overline: position == 0
          ? 'Chosen for your focus'
          : 'Collection 0${position + 1}',
      title: category,
      count: inCategory.length,
      accent: accent,
      children: [
        for (final (index, article) in inCategory.indexed)
          _ArticleCard(
            article: article,
            number: index + 1,
            meta: '${article.minutes} min read',
            saved: saved.contains(article.slug),
            featured: position == 0 && index == 0,
            accent: accent,
            soft: soft,
          ),
      ],
    );
  }

  Widget _results(String query, String normalized) {
    final results = articles
        .where(
          (article) => [
            article.title,
            article.category,
            ...article.body,
          ].join(' ').toLowerCase().contains(normalized),
        )
        .toList();
    final (accent, soft) = _tone('');
    return _Section(
      overline: 'Library search',
      title: results.isEmpty ? 'Nothing matched yet' : 'Results for “$query”',
      count: results.length,
      accent: accent,
      gap: 30,
      live: true,
      children: [
        for (final (index, article) in results.indexed)
          _ArticleCard(
            article: article,
            number: index + 1,
            meta: '${article.category} · ${article.minutes} min read',
            accent: accent,
            soft: soft,
          ),
        if (results.isEmpty)
          AppCard(
            child: Text(
              'Try a broader word, or ask Selenya AI without sharing tracker '
              'data.',
              style: AppText.sans(13, color: AppColors.ink650, height: 1.55),
            ),
          ),
      ],
    );
  }
}

class _AssistantFeature extends StatelessWidget {
  const _AssistantFeature();

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 370;
    const radius = BorderRadius.all(Radius.circular(31));
    return Pressable(
      scale: 0.985,
      onTap: () => context.push(Routes.assistant),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment(-0.57, -0.82),
            end: Alignment(0.57, 0.82),
            colors: [Color(0xFF284E4D), Color(0xFF1E3939)],
          ),
          border: Border.all(color: const Color(0x14FFFFFF)),
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x2E1F403F),
              offset: Offset(0, 18),
              blurRadius: 43,
            ),
          ],
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.46, -0.5),
              radius: 0.55,
              colors: [Color(0x2E9BCFCA), Color(0x009BCFCA)],
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 186),
            child: Stack(
              alignment: Alignment.bottomLeft,
              children: [
                const Positioned(
                  top: -5,
                  right: -5,
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      size: Size(170, 150),
                      painter: _ConstellationPainter(),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: FractionallySizedBox(
                    widthFactor: 0.75,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SELENYA AI',
                          semanticsLabel: 'Selenya AI',
                          style: AppText.sans(
                            9,
                            weight: 800,
                            color: AppColors.teal300,
                            tracking: 0.13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Bring the question you keep circling',
                          style: AppText.display(
                            narrow ? 24 : 27,
                            color: AppColors.paper50,
                            height: 1.04,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          'Your key, your conversation, your choice',
                          style: AppText.sans(
                            9,
                            color: const Color(0x94FFFDF9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 18,
                  bottom: 18,
                  child: Container(
                    width: 39,
                    height: 39,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.teal300,
                      shape: BoxShape.circle,
                    ),
                    child: const LineIcon(
                      'M5 12h13M13 7l5 5-5 5',
                      size: 19,
                      strokeWidth: 1.7,
                      color: AppColors.ink900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _dashedOval(Canvas canvas, Rect rect, Paint paint) {
  for (final metric in (Path()..addOval(rect)).computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += 6) {
      canvas.drawPath(metric.extractPath(at, at + 3), paint);
    }
  }
}

/// Two tilted orbits and three small moons in a 170×150 box.
class _ConstellationPainter extends CustomPainter {
  const _ConstellationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x33CAE7E1);
    void orbit(Rect rect, double degrees, {bool dashed = false}) {
      canvas
        ..save()
        ..translate(rect.center.dx, rect.center.dy)
        ..rotate(degrees * math.pi / 180);
      final centred = Rect.fromCenter(
        center: Offset.zero,
        width: rect.width,
        height: rect.height,
      );
      dashed
          ? _dashedOval(canvas, centred, line)
          : canvas.drawOval(centred, line);
      canvas.restore();
    }

    orbit(const Rect.fromLTWH(30, 2, 145, 110), 19);
    orbit(const Rect.fromLTWH(44, 24, 106, 79), -17, dashed: true);
    for (final (centre, radius, color) in const [
      (Offset(112, 21), 4.0, AppColors.teal300),
      (Offset(46.5, 90.5), 2.5, AppColors.teal300),
      (Offset(148, 104), 4.0, AppColors.coral400),
    ]) {
      canvas
        ..drawCircle(
          centre,
          radius,
          Paint()
            ..color = const Color(0x8C9BCFCA)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
        )
        ..drawCircle(centre, radius, Paint()..color = color)
        ..drawCircle(
          centre,
          radius - 1,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0x59FFFFFF),
        );
    }
  }

  @override
  bool shouldRepaint(_ConstellationPainter old) => false;
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 51),
    padding: const EdgeInsets.only(left: 15, right: 12),
    decoration: BoxDecoration(
      color: AppColors.surfaceGlass,
      border: Border.all(color: AppColors.lineSoft),
      borderRadius: BorderRadius.circular(17),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A4B2D32),
          offset: Offset(0, 5),
          blurRadius: 18,
        ),
      ],
    ),
    child: Row(
      spacing: 9,
      children: [
        const LineIcon(
          'M4 10.5a6.5 6.5 0 1 0 13 0a6.5 6.5 0 1 0-13 0M15.4 15.4l4.1 4.1',
          size: 19,
          strokeWidth: 1.7,
          color: AppColors.ink500,
        ),
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              label: 'Search articles',
              child: TextField(
                controller: controller,
                onChanged: (_) => onChanged(),
                textInputAction: TextInputAction.search,
                style: AppText.sans(16),
                decoration: InputDecoration(
                  hintText: 'Search cycles, symptoms, fertility…',
                  hintStyle: AppText.sans(16, color: AppColors.ink800),
                  filled: false,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
        if (controller.text.isNotEmpty)
          Pressable(
            label: 'Clear article search',
            excludeChildSemantics: true,
            onTap: () {
              controller.clear();
              onChanged();
            },
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.paper200,
                shape: BoxShape.circle,
              ),
              child: Text(
                '×',
                textScaler: TextScaler.noScaling,
                style: AppText.sans(20, color: AppColors.ink500, height: 1),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Links that scroll to each collection. The first one is highlighted.
class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.categories, required this.onTap});
  final List<String> categories;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final gutter = AppLayout.gutter(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Insight categories',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(gutter, 2, gutter, 6),
        child: Row(
          spacing: 8,
          children: [
            for (final (index, category) in categories.indexed)
              Pressable(
                onTap: () => onTap(category),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 35),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: index == 0
                        ? AppColors.rose100
                        : const Color(0x9EFFFDF9),
                    border: Border.all(
                      color: index == 0
                          ? AppColors.rose200
                          : AppColors.lineSoft,
                    ),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      category,
                      style: AppText.sans(
                        10,
                        weight: 750,
                        color: index == 0
                            ? AppColors.rose700
                            : AppColors.ink650,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A heading with its count, over a list of cards.
class _Section extends StatelessWidget {
  const _Section({
    required this.overline,
    required this.title,
    required this.count,
    required this.accent,
    required this.children,
    this.gap = 13,
    this.live = false,
  });
  final String overline;
  final String title;
  final int count;
  final Color accent;
  final List<Widget> children;
  final double gap;

  /// Announces the heading when it changes.
  final bool live;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 20,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 5,
              children: [
                SectionLabel(overline, color: accent),
                Semantics(
                  header: true,
                  liveRegion: live,
                  child: Text(title, style: AppText.heading),
                ),
              ],
            ),
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 31, minHeight: 31),
            decoration: const ShapeDecoration(
              color: Color(0xA6FFFDF9),
              shape: CircleBorder(side: BorderSide(color: AppColors.lineSoft)),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                '$count',
                style: AppText.display(
                  15,
                  weight: 400,
                  color: AppColors.ink500,
                  tracking: 0,
                ),
              ),
            ),
          ),
        ],
      ),
      SizedBox(height: gap),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: children,
      ),
    ],
  );
}

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({
    required this.article,
    required this.number,
    required this.meta,
    required this.accent,
    required this.soft,
    this.saved = false,
    this.featured = false,
  });
  final Article article;
  final int number;
  final String meta;
  final bool saved;
  final bool featured;
  final Color accent;
  final Color soft;

  @override
  Widget build(BuildContext context) {
    // The featured card puts its picture on the side on wide screens.
    final wide = MediaQuery.sizeOf(context).width >= 560;
    final Widget body;
    if (!featured) {
      body = Padding(
        padding: const EdgeInsets.all(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 90),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                SizedBox(width: 84, child: _visual(BorderRadius.circular(16))),
                Expanded(
                  child: _copy(context, const EdgeInsets.fromLTRB(0, 3, 5, 3)),
                ),
              ],
            ),
          ),
        ),
      );
    } else if (wide) {
      body = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 178),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Expanded(
                flex: 42,
                child: _visual(
                  const BorderRadius.horizontal(left: Radius.circular(22)),
                ),
              ),
              Expanded(
                flex: 58,
                child: _copy(
                  context,
                  const EdgeInsets.fromLTRB(19, 17, 19, 18),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      body = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 226),
        child: IntrinsicHeight(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              SizedBox(
                height: 104,
                child: _visual(
                  const BorderRadius.vertical(top: Radius.circular(22)),
                ),
              ),
              Expanded(
                child: _copy(
                  context,
                  const EdgeInsets.fromLTRB(19, 17, 19, 18),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return MergeSemantics(
      child: Pressable(
        scale: 0.985,
        onTap: () => context.push(Routes.article(article.slug)),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.surfaceRaised,
            border: Border.all(color: AppColors.lineSoft),
            borderRadius: BorderRadius.circular(23),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0B4B2D32),
                offset: Offset(0, 8),
                blurRadius: 26,
              ),
            ],
          ),
          child: body,
        ),
      ),
    );
  }

  Widget _visual(BorderRadius radius) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: soft,
        child: CustomPaint(
          painter: _VisualPainter(accent, featured),
          child: Padding(
            padding: EdgeInsets.all(featured ? 20 : 13),
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                '$number'.padLeft(2, '0'),
                style: AppText.display(
                  featured ? 21 : 15,
                  weight: 600,
                  color: accent,
                  tracking: 0,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _copy(BuildContext context, EdgeInsets padding) {
    final size = featured ? 23.0 : 18.0;
    final metaStyle = AppText.sans(
      8,
      weight: 800,
      color: AppColors.ink500,
      tracking: 0.08,
    );
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              Text(meta.toUpperCase(), semanticsLabel: meta, style: metaStyle),
              if (saved)
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: '◆ ', semanticsLabel: ''),
                      const TextSpan(text: 'SAVED', semanticsLabel: 'Saved'),
                    ],
                  ),
                  style: metaStyle.copyWith(color: accent),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            // 26 characters of the display face.
            constraints: BoxConstraints(
              maxWidth: featured
                  ? MediaQuery.textScalerOf(context).scale(size) * 13
                  : double.infinity,
            ),
            child: Text(
              article.title,
              style: AppText.display(size, height: 1.12, tracking: -0.02),
            ),
          ),
          const Spacer(),
          ExcludeSemantics(
            child: Text.rich(
              TextSpan(
                text: 'Read ',
                children: [
                  TextSpan(
                    text: '↗',
                    style: TextStyle(color: accent, fontSize: 12),
                  ),
                ],
              ),
              style: AppText.sans(9, weight: 700, color: AppColors.ink500),
            ),
          ),
        ],
      ),
    );
  }
}

/// The orbit and two leaves behind an article's number.
class _VisualPainter extends CustomPainter {
  const _VisualPainter(this.accent, this.featured);
  final Color accent;
  final bool featured;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..style = PaintingStyle.stroke;
    final orbit = featured
        ? Rect.fromLTWH(size.width - 147, -48, 155, 155)
        : const Rect.fromLTWH(-15, -14, 86, 86);
    canvas.drawOval(
      orbit.deflate(0.5),
      line..color = accent.withValues(alpha: 0.24),
    );
    _dashedOval(
      canvas,
      orbit.deflate(16),
      line..color = accent.withValues(alpha: 0.19),
    );

    final fill = Paint()
      ..color = Color.lerp(const Color(0xFFFFFFFF), accent, 0.43)!;
    void leaf(double right, double bottom, Size leaf, {bool mirrored = false}) {
      final corner = Radius.elliptical(leaf.width, leaf.height);
      canvas
        ..save()
        ..translate(
          size.width - right - leaf.width / 2,
          size.height - bottom - leaf.height / 2,
        )
        ..scale(mirrored ? -1 : 1, 1)
        ..rotate((mirrored ? 24 : 18) * math.pi / 180)
        ..drawRRect(
          RRect.fromRectAndCorners(
            Offset(-leaf.width / 2, -leaf.height / 2) & leaf,
            topLeft: corner,
            bottomRight: corner,
          ),
          fill,
        )
        ..restore();
    }

    final middle = size.width * 0.48;
    leaf(
      featured ? middle : 15,
      featured ? 24 : 16,
      featured ? const Size(19, 34) : const Size(13, 24),
    );
    leaf(
      featured ? middle - 20 : 29,
      featured ? 14 : 9,
      featured ? const Size(14, 27) : const Size(10, 19),
      mirrored: true,
    );
  }

  @override
  bool shouldRepaint(_VisualPainter old) =>
      old.accent != accent || old.featured != featured;
}
