// The new design's colours and type for the pages that have not been rebuilt
// yet. They read the palette without a context. New screens use design/.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design/tokens.dart';

export 'design/tokens.dart' show ToneColors, designTheme;

/// [Palette] by name, for painters and helpers that have no context.
abstract final class AppColors {
  /// Follows the phone. The app sets it and then rebuilds every page.
  static Brightness brightness = Brightness.light;

  static Palette get _p =>
      brightness == Brightness.light ? Palette.light : Palette.dark;

  static Color get page => _p.page;
  static Color get card => _p.card;
  static Color get inset => _p.inset;
  static Color get ink => _p.ink;
  static Color get soft => _p.soft;
  static Color get line => _p.line;
  static Color get fade => _p.fade;
  static ToneColors get period => _p.period;
  static ToneColors get fertile => _p.fertile;
  static ToneColors get body => _p.body;
  static ToneColors get mood => _p.mood;
  static const clear = Color(0x00000000);
}

abstract final class AppRadii {
  static const card = Space.cardRadius;
}

abstract final class AppMotion {
  static const easeOut = Motion.easeOut;
  static const spring = Motion.overshoot;
}

abstract final class AppLayout {
  static const contentWidth = 520.0;

  /// Side margin of a page. Full-bleed children cancel it.
  static double gutter(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 560 ? 26 : Space.side;
}

abstract final class AppText {
  /// Titles and main numbers. [tracking] and [height] are relative to the size.
  static TextStyle display(
    double size, {
    int weight = 700,
    Color? color,
    double tracking = -0.01,
    double height = 1.2,
  }) => sans(
    size,
    weight: weight < 600 ? 600 : weight,
    color: color,
    tracking: tracking,
    height: height,
  );

  /// Everything else. Nothing is smaller than 12.
  static TextStyle sans(
    double size, {
    int weight = 400,
    Color? color,
    double tracking = 0,
    double? height,
    FontStyle? style,
  }) => TextStyle(
    fontFamily: TypeScale.textFamily,
    fontSize: size < 12 ? 12 : size,
    fontWeight: FontWeight(weight),
    fontStyle: style,
    color: color ?? AppColors.ink,
    letterSpacing: size * tracking,
    height: height,
  );

  static TextStyle get pageTitle =>
      TypeScale.largeTitle.copyWith(color: AppColors.ink);
  static TextStyle get heading => display(22);
  static TextStyle get muted => sans(15, color: AppColors.soft, height: 1.4);

  /// Above a section.
  static TextStyle get label => sans(14, weight: 600, color: AppColors.soft);
}

/// Status bar icons that show on the page's colour.
SystemUiOverlayStyle get appSystemUi =>
    (AppColors.brightness == Brightness.light
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light)
        .copyWith(
          statusBarColor: AppColors.clear,
          systemNavigationBarColor: AppColors.clear,
        );
