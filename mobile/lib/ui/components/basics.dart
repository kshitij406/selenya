// Shared building blocks: pages, cards, buttons, chips and form rows.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
                  ? Border.all(color: const Color(0x6B2F8584), width: 3)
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

/// The paper background with its two soft washes of coral and teal.
class PaperBackground extends StatelessWidget {
  const PaperBackground({
    super.key,
    required this.child,
    this.washes = _washes,
  });
  final Widget child;
  final List<RadialGradient> washes;

  static const _washes = [
    RadialGradient(
      center: Alignment(-0.72, -1.1),
      radius: 0.9,
      colors: [Color(0x26F28B75), Color(0x00F28B75)],
    ),
    RadialGradient(
      center: Alignment(0.92, -0.64),
      radius: 0.85,
      colors: [Color(0x1C45A29F), Color(0x0045A29F)],
    ),
  ];

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.paper100,
    child: DecoratedBox(
      decoration: BoxDecoration(gradient: washes[0]),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: washes[1]),
        child: child,
      ),
    ),
  );
}

/// The brand mark on its soft square, at the top of Today and onboarding.
class BrandTile extends StatelessWidget {
  const BrandTile({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: const RadialGradient(
        center: Alignment(-0.32, -0.52),
        radius: 0.7,
        colors: [Color(0xFFFFFDFD), AppColors.rose100],
      ),
      border: Border.all(color: const Color(0x24D64B68)),
      borderRadius: BorderRadius.circular(15),
      boxShadow: const [
        BoxShadow(
          color: Color(0x17B83E58),
          offset: Offset(0, 6),
          blurRadius: 18,
        ),
      ],
    ),
    child: const SelenyaMark(size: 24),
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
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.lineMedium)),
              ),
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
                  trailing ?? const SizedBox(width: 38),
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
  Widget build(BuildContext context) => Pressable(
    label: label,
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
        '‹',
        textScaler: TextScaler.noScaling,
        style: AppText.display(24, color: AppColors.ink800, height: 1),
      ),
    ),
  );
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(19),
    this.color = AppColors.surfaceRaised,
    this.borderColor = AppColors.lineSoft,
    this.radius = AppRadii.card,
    this.gradient,
    this.label,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;

  /// Replaces [color].
  final Gradient? gradient;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      clipBehavior: Clip.antiAlias,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? color : null,
        gradient: gradient,
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
    return onTap == null
        ? card
        : Pressable(onTap: onTap, scale: 0.985, label: label, child: card);
  }
}

enum CtaTone { primary, secondary, yellow }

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
    final (background, foreground, border, shadow) = onTap == null
        ? (
            AppColors.paper200,
            const Color(0x6B38292F),
            const Color(0x00000000),
            const <BoxShadow>[],
          )
        : switch (tone) {
            CtaTone.primary => (
              AppColors.rose600,
              AppColors.onAccent,
              const Color(0x2E8E273E),
              AppShadows.rose,
            ),
            CtaTone.secondary => (
              AppColors.rose100,
              AppColors.rose700,
              AppColors.rose200,
              const <BoxShadow>[],
            ),
            CtaTone.yellow => (
              AppColors.yellow500,
              AppColors.ink900,
              const Color(0x26875912),
              AppShadows.yellow,
            ),
          };
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: onTap != null && tone == CtaTone.primary ? null : background,
          gradient: onTap != null && tone == CtaTone.primary
              ? const LinearGradient(
                  begin: Alignment(-0.9, -1),
                  end: Alignment(0.9, 1),
                  colors: [Color(0xFFDB6279), AppColors.rose600],
                  stops: [0, 0.38],
                )
              : null,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(AppRadii.cta),
          boxShadow: shadow,
        ),
        foregroundDecoration: onTap == null
            ? null
            : ShapeDecoration(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.cta),
                  side: const BorderSide(
                    color: Color(0x2EFFFFFF),
                    strokeAlign: -3,
                  ),
                ),
              ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 12,
          children: [
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: AppText.sans(
                  16,
                  weight: 700,
                  color: foreground,
                  tracking: -0.01,
                ),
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
    this.icon,
    this.teal = false,
  });
  final String text;
  final bool selected;
  final VoidCallback? onTap;

  /// An emoji shown before the text and hidden from screen readers.
  final String? icon;
  final bool teal;

  @override
  Widget build(BuildContext context) {
    final (background, border, foreground) = !selected
        ? (const Color(0xC7FFFDF9), AppColors.lineMedium, AppColors.ink800)
        : teal
        ? (AppColors.teal100, AppColors.teal500, AppColors.teal700)
        : (AppColors.rose100, AppColors.rose400, AppColors.rose700);
    return Pressable(
      onTap: onTap,
      scale: 0.96,
      label: text,
      toggled: selected,
      excludeChildSemantics: true,
      haptic: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 39),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [
            BoxShadow(
              color: Color(0x094B2D32),
              offset: Offset(0, 2),
              blurRadius: 8,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (icon case final icon? when icon.isNotEmpty)
              Text(icon, style: const TextStyle(fontSize: 15, height: 1)),
            Flexible(
              child: Text(
                text,
                style: AppText.sans(13, weight: 650, color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small capitals above a section.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    semanticsLabel: text,
    style: color == null ? AppText.label : AppText.label.copyWith(color: color),
  );
}

/// Kicker, large serif title and an optional sentence.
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
        Semantics(
          header: true,
          child: Text(title, style: AppText.pageTitle(context)),
        ),
        if (text case final text?) ...[
          const SizedBox(height: 12),
          Text(
            text,
            style: AppText.sans(14, color: AppColors.ink650, height: 1.55),
          ),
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
          label.toUpperCase(),
          semanticsLabel: label,
          style: AppText.sans(
            10,
            weight: 800,
            color: AppColors.ink650,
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
    this.color = AppColors.ink800,
    this.selected,
  });
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Leaves out the line below.
  final bool last;
  final Color color;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.lineSoft)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 12,
        children: [
          Flexible(
            child: Text(
              title,
              style: AppText.sans(13, weight: 650, color: color),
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
        color: const Color(0x94FFFFFF),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: LineIcon(
        icon,
        size: 18,
        strokeWidth: 1.7,
        color: AppColors.ink650,
      ),
    ),
  );
}
