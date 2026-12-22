// Shared building blocks: pages, cards, buttons, chips and form rows.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/buttons.dart';
import '../design/glyphs.dart';
import '../design/tokens.dart';
import '../theme.dart';
import 'icons.dart';

/// Shrinks slightly while pressed, as every button in the original does.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    this.scale = 0.98,
    this.label,
    this.hint,
    this.selected,
    this.toggled,
    this.excludeChildSemantics = false,
    this.haptic = false,
  });
  final VoidCallback? onTap;
  final Widget child;
  final double scale;
  final String? label;
  final String? hint;
  final bool? selected;
  final bool? toggled;
  final bool excludeChildSemantics;
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _focused = false;

  void _press(bool down) {
    if (widget.onTap != null) setState(() => _down = down);
  }

  void _activate() {
    if (widget.haptic) HapticFeedback.lightImpact();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.label,
      hint: widget.hint,
      selected: widget.selected,
      toggled: widget.toggled,
      onTap: widget.onTap == null ? null : _activate,
      excludeSemantics: widget.excludeChildSemantics,
      child: FocusableActionDetector(
        enabled: widget.onTap != null,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _activate(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: widget.onTap == null ? null : _activate,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: _focused
                  ? Border.all(
                      color: AppColors.ink.withValues(alpha: 0.42),
                      width: 3,
                    )
                  : null,
            ),
            child: AnimatedScale(
              scale: _down && !still ? widget.scale : 1,
              duration: const Duration(milliseconds: 180),
              curve: AppMotion.easeOut,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The page's colour, with the fade behind its top.
class PaperBackground extends StatelessWidget {
  const PaperBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.page,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: Container(
            height: 300,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.fade, AppColors.page],
              ),
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

/// The brand mark on its soft square, at the top of Today and onboarding.
class BrandTile extends StatelessWidget {
  const BrandTile({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: AppColors.card, shape: BoxShape.circle),
    child: const SelenyaMark(size: 26),
  );
}

/// The quiet full-page wait state.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key, required this.label, this.visible = false});
  final String label;

  /// Shows [label] as well. Otherwise only screen readers get it.
  final bool visible;

  @override
  Widget build(BuildContext context) => Semantics(
    label: visible ? null : label,
    child: PaperBackground(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 20,
          children: [
            const SelenyaMark(size: 64),
            if (visible)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  // There is no Material above this page to do it.
                  style: AppText.muted.copyWith(
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A scrolling tab page: centred column with side gutters and 30 px gaps.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.children,
    this.controller,
    this.gap = 30,
  });
  final List<Widget> children;
  final ScrollController? controller;
  final double gap;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: SingleChildScrollView(
      controller: controller,
      padding: EdgeInsets.fromLTRB(
        AppLayout.gutter(context),
        18,
        AppLayout.gutter(context),
        // The tab bar lies over the end of the page.
        38 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppLayout.contentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: children,
          ),
        ),
      ),
    ),
  );
}

/// Puts a back button over a page that was once a tab.
class SubPage extends StatelessWidget {
  const SubPage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PaperBackground(
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.gutter(context),
                12,
                AppLayout.gutter(context),
                0,
              ),
              child: BackSquare(onTap: () => Navigator.of(context).maybePop()),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

/// A full-screen page over the tabs, with a back button and centred title.
class OverlayPage extends StatelessWidget {
  const OverlayPage({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.onBack,
    this.scrolls = true,
    this.backLabel = 'Back',
  });
  final String title;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onBack;

  /// Turn off for pages that lay out their own scrolling, such as a chat.
  final bool scrolls;
  final String backLabel;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PaperBackground(
      child: SafeArea(
        bottom: !scrolls,
        child: Column(
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 62),
              padding: const EdgeInsets.fromLTRB(17, 10, 17, 8),
              child: Row(
                spacing: 12,
                children: [
                  BackSquare(
                    label: backLabel,
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: AppText.display(22),
                      ),
                    ),
                  ),
                  trailing ?? const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(
              child: scrolls
                  ? SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        12,
                        20,
                        28 + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 540),
                          child: child,
                        ),
                      ),
                    )
                  : child,
            ),
          ],
        ),
      ),
    ),
  );
}

class BackSquare extends StatelessWidget {
  const BackSquare({super.key, required this.onTap, this.label = 'Back'});
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => RoundButton(
    glyph: Glyphs.back,
    label: label,
    iconSize: 20,
    color: AppColors.card,
    onTap: onTap,
  );
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = Space.cardPadding,
    this.color,
    this.radius = AppRadii.card,
    this.label,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      clipBehavior: Clip.antiAlias,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.card,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
    return onTap == null
        ? card
        : Pressable(onTap: onTap, scale: 0.985, label: label, child: card);
  }
}

enum CtaTone { primary, secondary }

/// The large full-width action button.
class CtaButton extends StatelessWidget {
  const CtaButton(
    this.text, {
    super.key,
    required this.onTap,
    this.tone = CtaTone.primary,
    this.trailing,
  });
  final String text;

  /// Null shows the button as disabled.
  final VoidCallback? onTap;
  final CtaTone tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = onTap == null
        ? (AppColors.inset, AppColors.soft)
        : switch (tone) {
            CtaTone.primary => (AppColors.period.fill, AppColors.period.onFill),
            CtaTone.secondary => (AppColors.period.tint, AppColors.period.text),
          };
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: Space.button),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: ShapeDecoration(
          color: background,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 12,
          children: [
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: AppText.sans(18, weight: 600, color: foreground),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// A selectable pill, used by every tracker.
class AppChip extends StatelessWidget {
  const AppChip(
    this.text, {
    super.key,
    required this.selected,
    required this.onTap,
  });
  final String text;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.card : AppColors.ink;
    return Pressable(
      onTap: onTap,
      scale: 0.96,
      label: text,
      toggled: selected,
      excludeChildSemantics: true,
      haptic: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: ShapeDecoration(
          color: selected ? AppColors.ink : AppColors.inset,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (selected) GlyphIcon(Glyphs.check, size: 14, color: foreground),
            Flexible(
              child: Text(
                text,
                style: AppText.sans(15, weight: 600, color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Above a section.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: color == null ? AppText.label : AppText.label.copyWith(color: color),
  );
}

/// Kicker, large title and an optional sentence.
class PageTitleBlock extends StatelessWidget {
  const PageTitleBlock({
    super.key,
    required this.title,
    this.kicker,
    this.text,
  });
  final String title;
  final String? kicker;
  final String? text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 2, 3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (kicker case final kicker?) ...[
          SectionLabel(kicker),
          const SizedBox(height: 10),
        ],
        Semantics(header: true, child: Text(title, style: AppText.pageTitle)),
        if (text case final text?) ...[
          const SizedBox(height: 12),
          Text(text, style: AppText.muted),
        ],
      ],
    ),
  );
}

/// A label over a form control.
class AppField extends StatelessWidget {
  const AppField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Text(
          label,
          semanticsLabel: label,
          style: AppText.sans(
            10,
            weight: 800,
            color: AppColors.soft,
            tracking: 0.07,
          ),
        ),
        child,
      ],
    ),
  );
}

/// One line of a settings card. Tappable when [onTap] is set.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.title,
    this.trailing,
    this.onTap,
    this.last = false,
    this.color,
    this.selected,
  });
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Leaves out the line below.
  final bool last;
  final Color? color;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 12,
        children: [
          Flexible(
            child: Text(
              title,
              style: AppText.sans(17, weight: 500, color: color),
            ),
          ),
          if (trailing case final trailing?) Flexible(child: trailing),
        ],
      ),
    );
    return onTap == null
        ? row
        : Pressable(onTap: onTap, scale: 1, selected: selected, child: row);
  }
}

/// A round button with a line icon, such as a sheet's close button.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    scale: 0.94,
    onTap: onTap,
    child: Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.card,
        border: Border.all(color: AppColors.line),
      ),
      child: LineIcon(icon, size: 18, strokeWidth: 1.7, color: AppColors.soft),
    ),
  );
}
