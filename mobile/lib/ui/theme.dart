// Port of app/src/styles/tokens.css: warm paper, ink, coral and teal, with an
// editorial serif over a plain sans.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const ink950 = Color(0xFF2B2024);
  static const ink900 = Color(0xFF38292F);
  static const ink800 = Color(0xFF4E3B42);
  static const ink650 = Color(0xFF6F5A62);
  static const ink500 = Color(0xFF8E7980);
  static const ink300 = Color(0xFFB9A9AD);

  static const paper50 = Color(0xFFFFFDF9);
  static const paper100 = Color(0xFFFBF7F0);
  static const paper150 = Color(0xFFF7F0E8);
  static const paper200 = Color(0xFFF1E7DC);
  static const paper300 = Color(0xFFE8D8CB);

  static const rose700 = Color(0xFFB83E58);
  static const rose600 = Color(0xFFD64B68);
  static const rose500 = Color(0xFFEA6079);
  static const rose400 = Color(0xFFF17D8D);
  static const rose300 = Color(0xFFF6B4BD);
  static const rose200 = Color(0xFFF9D2D6);
  static const rose100 = Color(0xFFFBE8E7);
  static const coral400 = Color(0xFFF28B75);

  static const teal700 = Color(0xFF216F70);
  static const teal600 = Color(0xFF2F8584);
  static const teal500 = Color(0xFF45A29F);
  static const teal300 = Color(0xFF9BCFCA);
  static const teal200 = Color(0xFFCAE7E1);
  static const teal100 = Color(0xFFE5F2EE);

  static const yellow600 = Color(0xFFD49A2D);
  static const yellow500 = Color(0xFFEDB846);
  static const yellow300 = Color(0xFFF7D88E);
  static const yellow200 = Color(0xFFFBE8B8);
  static const yellow100 = Color(0xFFFFF3D6);

  static const clay500 = Color(0xFFB78368);
  static const clay200 = Color(0xFFEAD1C3);
  static const clay100 = Color(0xFFF3E3D9);
  static const purple500 = Color(0xFF856F9D);
  static const orange500 = Color(0xFFD88938);
  static const red500 = Color(0xFFC94747);

  /// Text on rose, teal and ink fills.
  static const onAccent = Color(0xFFFFFAF7);

  static const surfaceRaised = Color(0xF0FFFEFB);
  static const surfaceGlass = Color(0xC7FFFDF9);
  static const lineSoft = Color(0x17523941);
  static const lineMedium = Color(0x29523941);
}

abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x124B2D32), offset: Offset(0, 12), blurRadius: 36),
  ];
  static const float = [
    BoxShadow(color: Color(0x264B2D32), offset: Offset(0, 22), blurRadius: 60),
  ];
  static const rose = [
    BoxShadow(color: Color(0x38D54863), offset: Offset(0, 14), blurRadius: 28),
  ];
  static const yellow = [
    BoxShadow(color: Color(0x30D49A2D), offset: Offset(0, 14), blurRadius: 28),
  ];
}

abstract final class AppRadii {
  static const cta = 19.0;
  static const card = 24.0;
  static const large = 32.0;
}

abstract final class AppMotion {
  static const easeOut = Cubic(0.22, 1, 0.36, 1);
  static const spring = Cubic(0.34, 1.56, 0.64, 1);
}

abstract final class AppLayout {
  static const contentWidth = 520.0;

  /// Side margin of a page. Full-bleed children cancel it.
  static double gutter(BuildContext context) =>
      switch (MediaQuery.sizeOf(context).width) {
        <= 370 => 15,
        >= 560 => 26,
        _ => 20,
      };
}

abstract final class AppText {
  /// Newsreader. [tracking] and [height] are relative to the size, as in CSS.
  static TextStyle display(
    double size, {
    int weight = 500,
    Color color = AppColors.ink950,
    double tracking = -0.035,
    double height = 1.08,
    FontStyle? style,
  }) => TextStyle(
    fontFamily: 'Newsreader',
    fontSize: size,
    fontWeight: FontWeight(weight),
    fontVariations: [FontVariation('opsz', size.clamp(6, 72).toDouble())],
    fontStyle: style,
    color: color,
    letterSpacing: size * tracking,
    height: height,
  );

  /// Figtree.
  static TextStyle sans(
    double size, {
    int weight = 400,
    Color color = AppColors.ink900,
    double tracking = 0,
    double? height,
    FontStyle? style,
  }) => TextStyle(
    fontFamily: 'Figtree',
    fontSize: size,
    fontWeight: FontWeight(weight),
    fontStyle: style,
    color: color,
    letterSpacing: size * tracking,
    height: height,
  );

  /// The page's main heading: 10% of the width, between 38 and 50.
  static TextStyle pageTitle(BuildContext context) => display(
    (MediaQuery.sizeOf(context).width * 0.1).clamp(38, 50).toDouble(),
    height: 0.98,
  );
  static final heading = display(27);
  static final muted = sans(13, color: AppColors.ink500, height: 1.55);

  /// Small capitals above a section. Pass upper-case text.
  static final label = sans(
    10,
    weight: 800,
    color: AppColors.rose600,
    tracking: 0.12,
    height: 1.2,
  );
}

ThemeData appTheme() {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
  return ThemeData(
    brightness: Brightness.light,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: AppColors.paper100,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.rose600,
      primary: AppColors.rose600,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.teal600,
      surface: AppColors.paper100,
      onSurface: AppColors.ink900,
      error: AppColors.red500,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.rose600,
      selectionColor: AppColors.rose200,
      selectionHandleColor: AppColors.rose600,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: const Color(0xD1FFFDF9),
      hintStyle: AppText.sans(16, color: AppColors.ink300),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: border(AppColors.lineMedium),
      disabledBorder: border(AppColors.lineSoft),
      focusedBorder: border(AppColors.rose400, 1.5),
      errorBorder: border(AppColors.red500),
      focusedErrorBorder: border(AppColors.red500, 1.5),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.paper100,
      titleTextStyle: AppText.display(23, tracking: -0.02),
      contentTextStyle: AppText.sans(14, color: AppColors.ink650, height: 1.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
    ),
  );
}

/// Dark status bar icons over a transparent bar.
const appSystemUi = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: AppColors.paper100,
  systemNavigationBarIconBrightness: Brightness.dark,
);

/// Adds the bundled fonts' licences to the app's licence page.
void registerFontLicences() => LicenseRegistry.addLicense(() async* {
  for (final font in ['Newsreader', 'Figtree']) {
    yield LicenseEntryWithLineBreaks([
      font,
    ], await rootBundle.loadString('assets/fonts/$font-OFL.txt'));
  }
});
