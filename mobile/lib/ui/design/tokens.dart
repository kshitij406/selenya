// Colours, type, spacing and motion of the new design. docs/DESIGN.md says how
// to use them. This is the one place for values.
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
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

/// Every distance in the app, in points. Nothing in between is allowed:
/// test/screens/shared_values_test.dart looks for one-off numbers.
abstract final class Space {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s48 = 48.0;
  static final all = {0.0, s4, s8, s12, s16, s24, s32, s48};

  /// Between the screen edge and a card or a page title.
  static const side = s16;

  /// Between two cards of one group, and from a group's title to its cards.
  static const gap = s12;

  /// Between two groups.
  static const group = s32;

  /// Inside every card, on all four sides.
  static const card = s16;
  static const cardPadding = EdgeInsets.all(card);

  /// Above and below what is in a row. A card of rows adds [rowsEdge], so its
  /// first row starts [card] from the edge and still takes taps up to its line.
  static const row = s12;
  static const rowsEdge = card - row;

  /// From a row's title to its description.
  static const titleText = s4;

  /// From an icon to its text in cards and rows. Buttons and chips use [s8].
  static const iconText = s12;

  static const button = 52.0;
  static const smallButton = 44.0;

  /// The icon circle of a row, and so the height of one line in a row.
  static const rowIcon = 36.0;

  /// A row of one line without an icon.
  static const rowText = 48.0;

  /// The smallest area that takes a tap.
  static double get target =>
      defaultTargetPlatform == TargetPlatform.iOS ? 44 : 48;
}

/// Corners.
abstract final class Corner {
  static const card = 24.0;

  /// A control inside a card.
  static const control = 12.0;

  /// Buttons and chips: fully round, whatever their height.
  static const round = 100.0;
  static final all = {card, control, round};
}

/// A spring by how long it seems to take and how far it goes past its end.
/// Whatever it moves can be caught on the way and keeps its speed.
class Spring {
  Spring(this.name, this.usualMs, this.usualBounce);
  final String name;
  final int usualMs;
  final double usualBounce;

  /// Only the Feel lab changes these, in test builds.
  late int ms = usualMs;
  late double bounce = usualBounce;
  bool get isUsual => ms == usualMs && bounce == usualBounce;

  Duration get duration => Duration(milliseconds: ms);
  SpringDescription get description => SpringDescription.withDurationAndBounce(
    duration: duration,
    bounce: bounce,
  );

  /// For the few things that only take a curve. It lasts [settling].
  Curve get curve => _SpringCurve(this);
  Duration get settling => duration * (1.2 + bounce * 2);
}

class _SpringCurve extends Curve {
  const _SpringCurve(this.spring);
  final Spring spring;

  @override
  double transformInternal(double t) {
    final simulation = SpringSimulation(spring.description, 0, 1, 0);
    final end = spring.settling.inMicroseconds / 1e6;
    // Ends at exactly 1.
    return simulation.x(t * end) + (1 - simulation.x(end)) * t;
  }
}

/// Every movement in the app.
abstract final class Motion {
  /// A finger goes down on a card or a button.
  static final press = Spring('press', 150, 0);

  /// Chips, switches and the highlight of the tab bar.
  static final quick = Spring('quick', 250, 0);

  /// Pages, sheets and cards that move.
  static final standard = Spring('standard', 350, 0);

  /// The ring settling and a period being logged. Nowhere else.
  static final lively = Spring('lively', 450, 0.2);
  static final springs = [press, quick, standard, lively];

  /// A bar growing or a petal filling, which has no end to swing past.
  static Curve get easeOut => standard.curve;

  /// Changed words, and everything that would move with reduced motion.
  static const fade = Duration(milliseconds: 150);

  /// How far a card or a button shrinks under the finger.
  static const pressed = 0.97;

  /// Cards that follow each other onto a page.
  static const rise = 12.0;
  static const apart = Duration(milliseconds: 30);
  static const entry = Duration(milliseconds: 300);

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// [duration], or none when the phone asks for less motion.
  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;

  /// How long an implicit animation with [Spring.curve] runs.
  static Duration time(BuildContext context, Spring spring) =>
      of(context, spring.settling);
}

/// Text styles without a colour: they take it from what surrounds them.
///
/// On an iPhone the values are the ones Apple publishes for SF Pro and SF Pro
/// Rounded, one or two steps below its usual size, so that the app does not feel
/// zoomed in. The phone's own text size still applies. Every style says its letter spacing, because Flutter does not add
/// Apple's own and Material would add its own.
abstract final class TypeScale {
  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  /// Text so large that side by side parts go below each other.
  static bool isLarge(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 13;

  /// Null means the system font.
  static String? get textFamily => _ios ? null : 'Inter';

  /// [apple] is the letter spacing in points on an iPhone. Inter is drawn for
  /// no extra spacing at these sizes.
  static TextStyle _text(
    double size,
    double line,
    FontWeight weight,
    double apple,
  ) => TextStyle(
    fontFamily: textFamily,
    fontSize: size,
    height: line / size,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: weight,
    letterSpacing: _ios ? apple : 0,
  );

  static TextStyle get largeTitle => _text(32, 39, FontWeight.w700, 0.41);
  static TextStyle get title => _text(26, 32, FontWeight.w700, 0.22);
  static TextStyle get section => _text(20, 25, FontWeight.w700, -0.45);
  static TextStyle get cardTitle => _text(18, 23, FontWeight.w600, -0.44);
  static TextStyle get heading => _text(16, 21, FontWeight.w600, -0.31);
  static TextStyle get body => _text(16, 21, FontWeight.w400, -0.31);
  static TextStyle get small => _text(14, 19, FontWeight.w400, -0.15);
  static TextStyle get caption => _text(13, 18, FontWeight.w400, -0.08);
  static TextStyle get tiny => _text(12, 16, FontWeight.w400, 0);

  // The same sizes for words that name something.
  static TextStyle get smallStrong =>
      small.copyWith(fontWeight: FontWeight.w600);
  static TextStyle get label => caption.copyWith(fontWeight: FontWeight.w600);
  static TextStyle get tinyStrong => tiny.copyWith(fontWeight: FontWeight.w600);

  static List<TextStyle> get all => [
    largeTitle,
    title,
    section,
    cardTitle,
    heading,
    body,
    small,
    caption,
    tiny,
  ];

  /// Size, line height and letter spacing of SF Pro Rounded.
  static final numbers = <double, (double, double)>{
    12: (16, 0.54),
    17: (22, 0.37),
    20: (25, 0.36),
    22: (28, 0.34),
    28: (34, 0.36),
    34: (41, 0.38),
    44: (52, 0.37),
  };

  /// Rounded digits of equal width, so changing ones do not move the rest.
  /// [size] is one of [numbers].
  static TextStyle number(double size) {
    final (line, apple) = numbers[size]!;
    return TextStyle(
      fontFamily: _ios ? '.AppleSystemUIFontRounded' : 'Nunito',
      fontFamilyFallback: const ['Nunito'],
      fontSize: size,
      height: line / size,
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: FontWeight.w700,
      letterSpacing: _ios ? apple : 0,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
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
    borderRadius: BorderRadius.circular(Corner.control),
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
    // All of them, or Material adds its own letter spacing to the rest.
    textTheme: TextTheme(
      displayLarge: TypeScale.largeTitle,
      displayMedium: TypeScale.largeTitle,
      displaySmall: TypeScale.largeTitle,
      headlineLarge: TypeScale.largeTitle,
      headlineMedium: TypeScale.title,
      headlineSmall: TypeScale.section,
      titleLarge: TypeScale.section,
      titleMedium: TypeScale.heading,
      titleSmall: TypeScale.smallStrong,
      bodyLarge: TypeScale.body,
      bodyMedium: TypeScale.body,
      bodySmall: TypeScale.caption,
      labelLarge: TypeScale.heading,
      labelMedium: TypeScale.label,
      labelSmall: TypeScale.tinyStrong,
    ).apply(bodyColor: p.ink, displayColor: p.ink),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: p.inset,
      hintStyle: TypeScale.body.copyWith(color: p.soft),
      contentPadding: const EdgeInsets.all(Space.s12),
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
        borderRadius: BorderRadius.circular(Corner.card),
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
        borderRadius: BorderRadius.circular(Corner.card),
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
        borderRadius: BorderRadius.circular(Corner.card),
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
