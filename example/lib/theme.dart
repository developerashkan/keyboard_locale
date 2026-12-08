// Design tokens for the example app, adapted from the Vercel-inspired system in
// the design-md library (ink on near-white, hairline rules, mono labels). One
// accent colour is used, and only where it means something: the live
// keyboard language.
import 'package:flutter/material.dart';

abstract final class Palette {
  static const ink = Color(0xFF171717);
  static const body = Color(0xFF4D4D4D);
  static const mute = Color(
    0xFF6F6F6F,
  ); // darker than the reference's #888 for AA contrast
  static const hairline = Color(0xFFEBEBEB);
  static const hairlineStrong = Color(0xFFA1A1A1);
  static const canvas = Color(0xFFFFFFFF);
  static const canvasSoft = Color(0xFFFAFAFA);
  static const live = Color(0xFF0070F3);
  static const error = Color(0xFFC50000);

  static const inkDark = Color(0xFFEDEDED);
  static const bodyDark = Color(0xFFA1A1A1);
  static const hairlineDark = Color(0xFF2E2E2E);
  static const canvasDark = Color(0xFF0A0A0A);
  static const canvasSoftDark = Color(0xFF111111);
  static const liveDark = Color(0xFF3291FF);
}

abstract final class Space {
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

class Tokens extends ThemeExtension<Tokens> {
  const Tokens({
    required this.hairline,
    required this.mute,
    required this.live,
    required this.soft,
  });

  final Color hairline;
  final Color mute;
  final Color live;
  final Color soft;

  static Tokens of(BuildContext context) =>
      Theme.of(context).extension<Tokens>()!;

  @override
  Tokens copyWith({Color? hairline, Color? mute, Color? live, Color? soft}) =>
      Tokens(
        hairline: hairline ?? this.hairline,
        mute: mute ?? this.mute,
        live: live ?? this.live,
        soft: soft ?? this.soft,
      );

  @override
  Tokens lerp(Tokens? other, double t) => other == null
      ? this
      : Tokens(
          hairline: Color.lerp(hairline, other.hairline, t)!,
          mute: Color.lerp(mute, other.mute, t)!,
          live: Color.lerp(live, other.live, t)!,
          soft: Color.lerp(soft, other.soft, t)!,
        );
}

const monoFamily = 'Consolas';
const monoFallback = [
  'JetBrains Mono',
  'Menlo',
  'SF Mono',
  'Roboto Mono',
  'monospace',
];

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final ink = dark ? Palette.inkDark : Palette.ink;
  final body = dark ? Palette.bodyDark : Palette.body;
  final hairline = dark ? Palette.hairlineDark : Palette.hairline;
  final canvas = dark ? Palette.canvasDark : Palette.canvas;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: ink,
    onPrimary: canvas,
    secondary: ink,
    onSecondary: canvas,
    error: Palette.error,
    onError: Colors.white,
    surface: canvas,
    onSurface: ink,
    onSurfaceVariant: body,
    outline: hairline,
    outlineVariant: hairline,
  );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    brightness: brightness,
  );
  final text = base.textTheme.apply(bodyColor: ink, displayColor: ink);
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(6),
    borderSide: BorderSide(color: c, width: w),
  );
  return base.copyWith(
    scaffoldBackgroundColor: dark ? Palette.canvasSoftDark : Palette.canvasSoft,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontSize: 32,
        height: 40 / 32,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.28,
      ),
      titleMedium: text.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      bodyLarge: text.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.5,
        color: body,
      ),
      bodyMedium: text.bodyMedium?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        color: body,
      ),
      labelSmall: text.labelSmall?.copyWith(
        fontSize: 12,
        fontFamily: monoFamily,
        fontFamilyFallback: monoFallback,
        color: body,
        letterSpacing: 0,
      ),
    ),
    dividerTheme: DividerThemeData(color: hairline, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: canvas,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: border(hairline),
      enabledBorder: border(hairline),
      focusedBorder: border(ink, 1.5),
      hintStyle: TextStyle(color: dark ? Palette.bodyDark : Palette.mute),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(48, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
    ),
    extensions: [
      Tokens(
        hairline: hairline,
        mute: dark ? Palette.bodyDark : Palette.mute,
        live: dark ? Palette.liveDark : Palette.live,
        soft: dark ? Palette.canvasSoftDark : Palette.canvasSoft,
      ),
    ],
  );
}
