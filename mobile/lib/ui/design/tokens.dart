// Colours, type, spacing and motion of the new design. docs/DESIGN.md says how
// to use them. ui/theme.dart
// gives the same values to pages that have not been rebuilt yet.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What a colour stands for. Never pick one for decoration.
enum Tone { period, fertile, body, mood }

@immutable
class ToneColors {
  const ToneColors({
    required this.fill,
    required this.text,
    required this.tint,
    required this.onFill,
  });
  final Color fill;

  /// For words and icons on a card or on [tint].
  final Color text;
  final Color tint;

  /// For words and icons on [fill].
  final Color onFill;
}

@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette._({
    required this.brightness,
    required this.page,
    required this.fade,
    required this.card,
    required this.inset,
    required this.ink,
    required this.soft,
    required this.line,
    required this.idle,
    required this.period,
    required this.fertile,
    required this.body,
    required this.mood,
    required this.glass,
    required this.glassEdge,
    required this.shadow,
    this.plain = false,
  });

  final Brightness brightness;

  /// After a pregnancy has ended: every tone is a neutral dark one.
  final bool plain;
  final Color page;

  /// Top of the page, fading into [page].
  final Color fade;
  final Color card;

  /// Grooves and unselected shapes on a card.
  final Color inset;
  final Color ink;
  final Color soft;
  final Color line;

  /// An ordinary day.
  final Color idle;
  final ToneColors period;
  final ToneColors fertile;
  final ToneColors body;
  final ToneColors mood;
  final Color glass;
  final Color glassEdge;
  final Color shadow;

  static const light = Palette._(
    brightness: Brightness.light,
    page: Color(0xFFF5F1F3),
    fade: Color(0xFFFFD5DC),
    card: Color(0xFFFFFFFF),
    inset: Color(0xFFF3EDF0),
    ink: Color(0xFF20121A),
    soft: Color(0xFF69595F),
    line: Color(0xFFE9E1E5),
    idle: Color(0xFFD9CED4),
    period: ToneColors(
      fill: Color(0xFFD9143F),
      text: Color(0xFFC20F36),
      tint: Color(0xFFFDE4E9),
      onFill: Color(0xFFFFFFFF),
    ),
    fertile: ToneColors(
      fill: Color(0xFF7557E8),
      text: Color(0xFF6243D6),
      tint: Color(0xFFECE7FF),
      onFill: Color(0xFFFFFFFF),
    ),
    body: ToneColors(
      fill: Color(0xFFF07C12),
      text: Color(0xFFAD5000),
      tint: Color(0xFFFFEEDD),
      onFill: Color(0xFF20121A),
    ),
    mood: ToneColors(
      fill: Color(0xFF1784D8),
      text: Color(0xFF0B66AE),
      tint: Color(0xFFE0F1FF),
      onFill: Color(0xFFFFFFFF),
    ),
    glass: Color(0xC7FFFFFF),
    glassEdge: Color(0xE6FFFFFF),
    shadow: Color(0x243C0A1E),
  );

  static const dark = Palette._(
    brightness: Brightness.dark,
    page: Color(0xFF0B0709),
    fade: Color(0xFF4A0F20),
    card: Color(0xFF1F181C),
    inset: Color(0xFF2F252B),
    ink: Color(0xFFFFF5F8),
    soft: Color(0xFFB3A2AB),
    line: Color(0xFF372C32),
    idle: Color(0xFF55474F),
    period: ToneColors(
      fill: Color(0xFFFF4468),
      text: Color(0xFFFF7590),
      tint: Color(0xFF48161F),
      onFill: Color(0xFF1A0A10),
    ),
    fertile: ToneColors(
      fill: Color(0xFFA48DFF),
      text: Color(0xFFB8A6FF),
      tint: Color(0xFF2F2650),
      onFill: Color(0xFF1A0A10),
    ),
    body: ToneColors(
      fill: Color(0xFFFF9B3D),
      text: Color(0xFFFFB069),
      tint: Color(0xFF48290F),
      onFill: Color(0xFF1A0A10),
    ),
    mood: ToneColors(
      fill: Color(0xFF4FB3FF),
      text: Color(0xFF7CC6FF),
      tint: Color(0xFF10344F),
      onFill: Color(0xFF1A0A10),
    ),
    glass: Color(0xC730262C),
    glassEdge: Color(0x24FFFFFF),
    shadow: Color(0x80000000),
  );

  static const _neutral = ToneColors(
    fill: Color(0xFF524A4E),
    text: Color(0xFF453D41),
    tint: Color(0xFFF3EDF0),
    onFill: Color(0xFFFFFFFF),
  );
  static const _neutralDark = ToneColors(
    fill: Color(0xFF969093),
    text: Color(0xFFD3CDD0),
    tint: Color(0xFF2F252B),
    onFill: Color(0xFF1A0A10),
  );

  /// The same page without category colours. Shapes and words stay.
  Palette toPlain() {
    final tone = brightness == Brightness.light ? _neutral : _neutralDark;
    return Palette._(
      brightness: brightness,
      page: page,
      fade: page,
      card: card,
      inset: inset,
      ink: ink,
      soft: soft,
      line: line,
      idle: idle,
      period: tone,
      fertile: tone,
      body: tone,
      mood: tone,
      glass: glass,
      glassEdge: glassEdge,
      shadow: shadow,
      plain: true,
    );
  }

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  ToneColors tone(Tone tone) => switch (tone) {
    Tone.period => period,
    Tone.fertile => fertile,
    Tone.body => body,
    Tone.mood => mood,
  };

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

abstract final class Space {
  /// Between the screen edge and a card.
  static const side = 16.0;

  /// Between two cards.
  static const gap = 12.0;
  static const cardPadding = EdgeInsets.fromLTRB(16, 14, 16, 16);
  static const cardRadius = 26.0;
  static const button = 56.0;
  static const smallButton = 44.0;

  /// The smallest area that takes a tap.
  static double get target =>
      defaultTargetPlatform == TargetPlatform.iOS ? 44 : 48;
}

abstract final class Motion {
  static const press = Duration(milliseconds: 160);
  static const slide = Duration(milliseconds: 280);
  static const level = Duration(milliseconds: 340);
  static const liquid = Duration(milliseconds: 450);

  static const easeOut = Cubic(0.2, 0.8, 0.3, 1);

  /// Goes a little past the end, like liquid.
  static const overshoot = Cubic(0.3, 1.25, 0.5, 1);
  static const rise = Cubic(0.3, 0.9, 0.3, 1);
  static const snap = SpringDescription(mass: 1, stiffness: 420, damping: 34);

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// [duration], or none when the phone asks for less motion.
  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}

/// Text styles without a colour: they take it from what surrounds them.
abstract final class TypeScale {
  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  /// Text so large that side by side parts go below each other.
  static bool isLarge(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 13;

  /// Null means the system font.
  static String? get textFamily => _ios ? null : 'Inter';

  static TextStyle _text(
    double size,
    double line,
    FontWeight weight, [
    double tracking = 0,
  ]) => TextStyle(
    fontFamily: textFamily,
    fontSize: size,
    height: line / size,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: weight,
    letterSpacing: size * tracking,
  );

  static TextStyle get largeTitle => _text(34, 41, FontWeight.w700, -0.01);
  static TextStyle get section => _text(22, 28, FontWeight.w700);
  static TextStyle get cardTitle => _text(20, 25, FontWeight.w700);
  static TextStyle get heading => _text(17, 22, FontWeight.w600);
  static TextStyle get body => _text(17, 22, FontWeight.w400);
  static TextStyle get small => _text(15, 20, FontWeight.w400);
  static TextStyle get label => _text(14, 18, FontWeight.w600);
  static TextStyle get caption => _text(13, 18, FontWeight.w400);
  static TextStyle get tab => _text(12, 16, FontWeight.w600);

  /// Rounded digits of equal width, so changing ones do not move the rest.
  static TextStyle number(double size, {FontWeight weight = FontWeight.w700}) =>
      TextStyle(
        fontFamily: _ios ? '.AppleSystemUIFontRounded' : 'Nunito',
        fontFamilyFallback: const ['Nunito'],
        fontSize: size,
        height: 1.1,
        leadingDistribution: TextLeadingDistribution.even,
        fontWeight: weight,
        letterSpacing: size >= 38 ? size * -0.02 : 0,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

/// Text on what is chosen in a date or time picker, and on the rest.
WidgetStateColor _picked(Palette p, {Color? off}) =>
    WidgetStateColor.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? p.card
          : states.contains(WidgetState.disabled)
          ? off ?? p.ink
          : p.ink,
    );

/// The fill behind [_picked].
WidgetStateColor _filled(Palette p, {Color idle = Colors.transparent}) =>
    WidgetStateColor.resolveWith(
      (states) => states.contains(WidgetState.selected) ? p.ink : idle,
    );

ThemeData designTheme(Brightness brightness, {bool plain = false}) {
  final colours = brightness == Brightness.light ? Palette.light : Palette.dark;
  final p = plain ? colours.toPlain() : colours;
  OutlineInputBorder field([Color? line]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: line == null
        ? BorderSide.none
        : BorderSide(color: line, width: 2),
  );
  return ThemeData(
    brightness: brightness,
    fontFamily: TypeScale.textFamily,
    scaffoldBackgroundColor: p.page,
    splashFactory: NoSplash.splashFactory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: p.period.fill,
      brightness: brightness,
      primary: p.period.fill,
      onPrimary: p.period.onFill,
      surface: p.page,
      onSurface: p.ink,
      onSurfaceVariant: p.soft,
      outlineVariant: p.line,
    ),
    textTheme: TextTheme(
      bodyMedium: TypeScale.body.copyWith(color: p.ink),
      bodyLarge: TypeScale.body.copyWith(color: p.ink),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: p.inset,
      hintStyle: TypeScale.body.copyWith(color: p.soft),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: field(),
      enabledBorder: field(),
      focusedBorder: field(p.ink),
    ),
    iconTheme: IconThemeData(color: p.ink),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.period.fill,
      selectionColor: p.period.fill.withValues(alpha: 0.3),
      selectionHandleColor: p.period.fill,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      titleTextStyle: TypeScale.cardTitle.copyWith(color: p.ink),
      contentTextStyle: TypeScale.small.copyWith(color: p.soft),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Space.cardRadius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.ink,
        textStyle: TypeScale.heading,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(disabledForegroundColor: p.soft),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      headerForegroundColor: p.ink,
      weekdayStyle: TypeScale.label.copyWith(color: p.soft),
      dayStyle: TypeScale.small,
      dayForegroundColor: _picked(p, off: p.soft),
      dayBackgroundColor: _filled(p),
      todayForegroundColor: _picked(p, off: p.soft),
      todayBackgroundColor: _filled(p),
      todayBorder: BorderSide(color: p.ink, width: 1.5),
      yearForegroundColor: _picked(p, off: p.soft),
      yearBackgroundColor: _filled(p),
      subHeaderForegroundColor: p.ink,
      dividerColor: p.line,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Space.cardRadius),
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: p.card,
      helpTextStyle: TypeScale.small.copyWith(color: p.soft),
      hourMinuteColor: _filled(p, idle: p.inset),
      hourMinuteTextColor: _picked(p),
      dayPeriodColor: _filled(p, idle: p.inset),
      dayPeriodTextColor: _picked(p),
      dayPeriodBorderSide: BorderSide(color: p.line),
      dialBackgroundColor: p.inset,
      dialHandColor: p.ink,
      dialTextColor: _picked(p),
      entryModeIconColor: p.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Space.cardRadius),
      ),
    ),
    extensions: [p],
  );
}

/// Adds the licences of the design's fonts to the app's licence page.
void registerDesignFontLicences() => LicenseRegistry.addLicense(() async* {
  for (final font in ['Inter', 'Nunito']) {
    yield LicenseEntryWithLineBreaks([
      font,
    ], await rootBundle.loadString('assets/fonts/$font-OFL.txt'));
  }
});

/// Gives [child] the plain palette. Wrap every page in it, Log too, from the
/// end of a pregnancy until normal tracking is turned back on.
class PlainLook extends StatelessWidget {
  const PlainLook({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: designTheme(Theme.of(context).brightness, plain: true),
    child: child,
  );
}
