import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'japanese.dart';
import 'lang.dart';

/// Design tokens: a dusky "evening call" palette.
class C {
  static const bg = Color(0xFF0D1015);
  static const surface = Color(0xFF161A21);
  static const surface2 = Color(0xFF1E232C);
  static const line = Color(0xFF2A303B);
  static const text = Color(0xFFF1EDE6);
  static const muted = Color(0xFF9AA1AD);
  static Color get accent => lang.accent; // sunset amber for German, sakura for Japanese
  static const green = Color(0xFF34C77B); // answer / correct
  static const red = Color(0xFFE5484D); // decline / missed
  static const blue = Color(0xFF7AA7FF); // learner bubbles
  static const levelColors = {
    'B1': Color(0xFF7FD6C6),
    'B2': Color(0xFFF2A65A),
    'C1': Color(0xFFC79BFF),
    'N5': Color(0xFFF28BA8),
    'N4': Color(0xFFB7A0F5),
  };
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  final body = GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: C.text, displayColor: C.text);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: ColorScheme.dark(
      primary: C.accent,
      secondary: C.green,
      surface: C.surface,
      error: C.red,
      // Selected chips and toggles: sakura for Japanese; German keeps its original green.
      secondaryContainer: lang == Lang.ja ? Color.alphaBlend(C.accent.withValues(alpha: 0.28), C.surface) : null,
      onSecondaryContainer: lang == Lang.ja ? C.text : null,
    ),
    textTheme: body.copyWith(
      headlineLarge: GoogleFonts.fraunces(fontSize: 34, fontWeight: FontWeight.w600, color: C.text),
      headlineMedium: GoogleFonts.fraunces(fontSize: 26, fontWeight: FontWeight.w600, color: C.text),
      titleLarge: GoogleFonts.fraunces(fontSize: 21, fontWeight: FontWeight.w600, color: C.text),
    ),
    appBarTheme: const AppBarTheme(backgroundColor: C.bg, elevation: 0, scrolledUnderElevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.surface,
      indicatorColor: C.accent.withValues(alpha: 0.18),
      labelTextStyle: WidgetStatePropertyAll(GoogleFonts.inter(fontSize: 12, color: C.muted)),
    ),
    sliderTheme: SliderThemeData(activeTrackColor: C.accent, thumbColor: C.accent, inactiveTrackColor: C.line),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.surface2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      hintStyle: const TextStyle(color: C.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: C.surface2, contentTextStyle: TextStyle(color: C.text)),
  );
}

class CardBox extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  const CardBox({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color, this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: color ?? C.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}

class Label extends StatelessWidget {
  final String text;
  const Label(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: const TextStyle(fontSize: 11.5, letterSpacing: 1.3, fontWeight: FontWeight.w600, color: C.muted));
}

class LevelChip extends StatelessWidget {
  final String level;
  final bool small;
  const LevelChip(this.level, {super.key, this.small = false});
  @override
  Widget build(BuildContext context) {
    final c = C.levelColors[level] ?? C.muted;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 7 : 10, vertical: small ? 2 : 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
      child: Text(level, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: small ? 11 : 13)),
    );
  }
}

class Bar extends StatelessWidget {
  final double value;
  final Color? color; // null = the language accent
  final double height;
  const Bar(this.value, {super.key, this.color, this.height = 8});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1),
          minHeight: height,
          color: color ?? C.accent,
          backgroundColor: C.line,
        ),
      );
}

String fmtDuration(int seconds) {
  final m = seconds ~/ 60, s = seconds % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

/// The caller's initial on the accent colour.
class CallerAvatar extends StatelessWidget {
  final double radius;
  const CallerAvatar(this.radius, {super.key});
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: radius,
        backgroundColor: C.accent,
        child: Text(lang.avatar, locale: lang.locale, style: TextStyle(fontSize: radius * 0.85, fontWeight: FontWeight.w700, color: C.bg)),
      );
}

/// Kana and romaji under a Japanese line; nothing for German or unknown lines.
List<Widget> readingLines(String text, {double size = 13}) {
  final r = lang == Lang.ja ? Content.i.readingOf(text) : null;
  if (r == null) return const [];
  return [
    if (r.kana.replaceAll(' ', '') != text)
      Text(r.kana, locale: lang.locale, style: TextStyle(color: C.accent, fontSize: size)),
    if (Store.i.showRomaji) Text(romaji(r.kana), style: TextStyle(color: C.muted, fontSize: size - 1, fontStyle: FontStyle.italic)),
  ];
}

/// Seigaiha (blue-sea waves) behind the Japanese hero surfaces.
class Waves extends StatelessWidget {
  final Widget child;
  const Waves({super.key, required this.child});
  @override
  Widget build(BuildContext context) =>
      lang == Lang.ja ? CustomPaint(painter: _Seigaiha(C.accent.withValues(alpha: 0.10)), child: child) : child;
}

class _Seigaiha extends CustomPainter {
  final Color color;
  const _Seigaiha(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const r = 26.0;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color;
    final erase = Paint()..blendMode = BlendMode.clear;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.saveLayer(Offset.zero & size, Paint());
    // Rows overlap from the top down: each disc erases the lines it covers.
    for (var row = 0; row * r / 2 < size.height + r; row++) {
      for (var x = row.isOdd ? r : 0.0; x < size.width + r; x += 2 * r) {
        final at = Offset(x, row * r / 2);
        canvas.drawCircle(at, r, erase);
        for (final k in const [1.0, 0.7, 0.4]) {
          canvas.drawCircle(at, r * k - 0.6, line);
        }
      }
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Seigaiha old) => old.color != color;
}
