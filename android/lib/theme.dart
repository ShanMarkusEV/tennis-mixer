// The web app's look: its colours (light and dark), the Archivo typeface, hard-edged cards and lime buttons.
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// The web app's CSS variables.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.muted,
    required this.faint,
    required this.line,
    required this.edge,
    required this.green,
    required this.warn,
    required this.court,
  });

  final Color bg, surface, surface2, text, muted, faint, line, edge, green, warn, court;

  static const lime = Color(0xFFC6EF3A), limeInk = Color(0xFF0A1633);
  static const levelColors = [Color(0xFF94A3B8), Color(0xFF60A5FA), Color(0xFF2DD4BF), Color(0xFF4ADE80), lime, Color(0xFFF59E0B)];

  static const light = Palette(
    bg: Color(0xFFE9EEF5),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFEEF2F8),
    text: Color(0xFF0A1633),
    muted: Color(0xFF56627D),
    faint: Color(0xFF97A2B8),
    line: Color(0x1A0A1633),
    edge: Color(0xFF0A1633),
    green: Color(0xFF0E8A4A),
    warn: Color(0xFFD9481C),
    court: Color(0xFF2459D8),
  );
  static const dark = Palette(
    bg: Color(0xFF060B19),
    surface: Color(0xFF0E1630),
    surface2: Color(0xFF16203F),
    text: Color(0xFFEEF2FF),
    muted: Color(0xFF94A0BF),
    faint: Color(0xFF56628A),
    line: Color(0x14FFFFFF),
    edge: Color(0xFF2B3A68),
    green: Color(0xFF4ADE80),
    warn: Color(0xFFFF7A45),
    court: Color(0xFF1D4FC4),
  );

  @override
  Palette copyWith() => this;
  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) => t < .5 || other is! Palette ? this : other;
}

extension PaletteOf on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
}

ThemeData appTheme(Brightness b) {
  final p = b == Brightness.dark ? Palette.dark : Palette.light;
  final base = ThemeData(
    brightness: b,
    useMaterial3: true,
    scaffoldBackgroundColor: p.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: Palette.lime, brightness: b).copyWith(
      surface: p.bg,
      // Dialogs, sheets and pickers sit on the card colour, not Material's tinted grey.
      surfaceContainerLowest: p.surface,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface,
      surfaceContainerHighest: p.surface,
      surfaceTint: Colors.transparent,
      onSurface: p.text,
      primary: Palette.lime,
      onPrimary: Palette.limeInk,
      error: p.warn,
    ),
    extensions: [p],
  );
  return base.copyWith(
    textTheme: GoogleFonts.archivoTextTheme(base.textTheme).apply(bodyColor: p.text, displayColor: p.text),
    appBarTheme: AppBarTheme(backgroundColor: p.bg, foregroundColor: p.text, elevation: 0, scrolledUnderElevation: 0),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: p.text, textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
    navigationBarTheme: NavigationBarThemeData(
      iconTheme: WidgetStateProperty.resolveWith(
          (st) => IconThemeData(color: st.contains(WidgetState.selected) ? Palette.limeInk : p.muted)),
      backgroundColor: p.surface,
      indicatorColor: Palette.lime,
      labelTextStyle: WidgetStatePropertyAll(GoogleFonts.archivo(fontSize: 12, fontWeight: FontWeight.w800, color: p.text)),
    ),
  );
}
