// Vizuální identita „Sešit 2.0“: světlý režim = papír ze sešitu, tmavý = školní tabule.
// Modrá propiska je hlavní barva, červená tužka jen pro hodnocení, předměty
// rozlišuje zvýrazňovač (čeština modrá, matematika růžová).
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'models.dart';

class Pen {
  static const paper = Color(0xFFFAFBFD); // list papíru
  static const rule = Color(0xFFD6E0F0); // linky a čtverečky sešitu
  static const blue = Color(0xFF1D3378); // modrá propiska
  static const red = Color(0xFFC8302B); // učitelská červená
  static const marker = Color(0xFFFFE45E); // žlutý zvýrazňovač (dochází čas, aktuální úloha)
  static const graphite = Color(0xFF262A33); // text
  static const margin = Color(0xFFE8A3A0); // okraj sešitu
  static const ok = Color(0xFF2E7D4F); // správně (zelená propiska)

  // zvýrazňovače předmětů
  static const hlCestina = Color(0xFF6EC1FF);
  static const hlMatematika = Color(0xFFFF8DC4);

  // tabule (tmavý režim)
  static const board = Color(0xFF22342B);
  static const boardCard = Color(0xFF2A3D33);
  static const chalk = Color(0xFFECEDE4);
  static const chalkBlue = Color(0xFF9CC8F2); // modrá křída (hlavní barva na tabuli)
  static const chalkPink = Color(0xFFF2A2B5);
  static const chalkGreen = Color(0xFFB8E0A8);
}

Color subjectHighlight(Subject s) => s == Subject.cestina ? Pen.hlCestina : Pen.hlMatematika;

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

/// Červená „učitelská“ barva v obou režimech (na tabuli růžová křída).
Color gradeRed(BuildContext c) => isDark(c) ? Pen.chalkPink : Pen.red;
Color gradeOk(BuildContext c) => isDark(c) ? Pen.chalkGreen : Pen.ok;

TextStyle handwritten({double size = 40, Color color = Pen.red}) =>
    GoogleFonts.caveat(fontSize: size, color: color, fontWeight: FontWeight.w700, height: 1);

/// Číslice jako v políčkách záznamového archu (časomíra, body).
TextStyle archDigits({double size = 16, Color? color}) =>
    GoogleFonts.archivoNarrow(fontSize: size, color: color, fontWeight: FontWeight.w700, height: 1);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Pen.blue,
    brightness: b,
    primary: dark ? Pen.chalkBlue : Pen.blue,
    onPrimary: dark ? Pen.board : Colors.white,
    error: dark ? Pen.chalkPink : Pen.red,
    surface: dark ? Pen.board : Pen.paper,
    onSurface: dark ? Pen.chalk : Pen.graphite,
  );
  final body = GoogleFonts.lexendTextTheme(ThemeData(brightness: b).textTheme);
  TextStyle? display(TextStyle? s, FontWeight w) => GoogleFonts.bricolageGrotesque(textStyle: s, fontWeight: w);
  final text = body.copyWith(
    displaySmall: display(body.displaySmall, FontWeight.w700),
    headlineMedium: display(body.headlineMedium, FontWeight.w700),
    headlineSmall: display(body.headlineSmall, FontWeight.w700),
    titleLarge: display(body.titleLarge, FontWeight.w600),
    titleMedium: display(body.titleMedium, FontWeight.w600),
  ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  final line = dark ? Pen.chalk.withValues(alpha: 0.16) : Pen.rule;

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
      shape: Border(bottom: BorderSide(color: line)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? Pen.boardCard : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4), side: BorderSide(color: line)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: dark ? Pen.boardCard : Colors.white, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: dark ? Pen.boardCard : Colors.white, surfaceTintColor: Colors.transparent),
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
      selectedColor: dark ? Pen.chalkBlue : Pen.marker,
      labelStyle: text.labelLarge,
    ),
    dividerColor: line,
  );
}
