// Vizuální identita: papír ze sešitu, modrá propiska, červená tužka učitele.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class Pen {
  static const paper = Color(0xFFFAFBFD); // list papíru
  static const rule = Color(0xFFD6E0F0); // linky a čtverečky sešitu
  static const blue = Color(0xFF1D3378); // modrá propiska
  static const red = Color(0xFFC8302B); // učitelská červená
  static const marker = Color(0xFFFFE45E); // zvýrazňovač
  static const graphite = Color(0xFF262A33); // text
  static const margin = Color(0xFFE8A3A0); // okraj linkovaného papíru
  static const ok = Color(0xFF2E7D4F); // správně (zelená propiska)
}

TextStyle handwritten({double size = 40, Color color = Pen.red}) =>
    GoogleFonts.caveat(fontSize: size, color: color, fontWeight: FontWeight.w700, height: 1);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Pen.blue,
    brightness: b,
    primary: dark ? const Color(0xFF9DB2F2) : Pen.blue,
    error: dark ? const Color(0xFFFF8A80) : Pen.red,
    surface: dark ? const Color(0xFF15181F) : Pen.paper,
    onSurface: dark ? const Color(0xFFE4E7EE) : Pen.graphite,
  );
  final body = GoogleFonts.atkinsonHyperlegibleTextTheme(ThemeData(brightness: b).textTheme);
  TextStyle? display(TextStyle? s, FontWeight w) => GoogleFonts.bricolageGrotesque(textStyle: s, fontWeight: w);
  final text = body.copyWith(
    displaySmall: display(body.displaySmall, FontWeight.w700),
    headlineMedium: display(body.headlineMedium, FontWeight.w700),
    headlineSmall: display(body.headlineSmall, FontWeight.w700),
    titleLarge: display(body.titleLarge, FontWeight.w600),
    titleMedium: display(body.titleMedium, FontWeight.w600),
  ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      titleTextStyle: text.titleLarge,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: dark ? Colors.white12 : Pen.rule)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF1C2029) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: dark ? Colors.white12 : Pen.rule),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.5)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      selectedColor: Pen.marker,
      labelStyle: text.labelLarge,
    ),
    dividerColor: dark ? Colors.white12 : Pen.rule,
  );
}
