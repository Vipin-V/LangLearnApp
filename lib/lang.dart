import 'package:flutter/painting.dart';

/// Everything that differs between the languages the app teaches.
class Lang {
  final String code, prefix, name, flag, tts, caller, city, avatar, assets;
  final List<String> levels, vocabLevels;
  final Map<String, int> callsTarget;
  final Color accent, hero, heroEnd, ring;
  const Lang({
    required this.code,
    required this.prefix,
    required this.name,
    required this.flag,
    required this.tts,
    required this.caller,
    required this.city,
    required this.avatar,
    required this.assets,
    required this.levels,
    required this.vocabLevels,
    required this.callsTarget,
    required this.accent,
    required this.hero,
    required this.heroEnd,
    required this.ring,
  });

  Locale get locale => Locale(code);

  static const de = Lang(
    code: 'de',
    prefix: '', // the original storage keys: existing progress stays where it is
    name: 'Deutsch',
    flag: '🇩🇪',
    tts: 'de-DE',
    caller: 'Lena',
    city: 'Berlin',
    avatar: 'L',
    assets: 'assets/',
    levels: ['B1', 'B2', 'C1'],
    vocabLevels: ['A1', 'A2', 'B1', 'B2', 'C1'],
    callsTarget: {'B1': 20, 'B2': 25, 'C1': 30},
    accent: Color(0xFFF2A65A), // the 7 pm sunset
    hero: Color(0xFF3A2A1E),
    heroEnd: Color(0xFF1C1A24),
    ring: Color(0xFF2B1F18),
  );

  static const ja = Lang(
    code: 'ja',
    prefix: 'ja_',
    name: '日本語',
    flag: '🇯🇵',
    tts: 'ja-JP',
    caller: 'Yuki',
    city: 'Tokyo',
    avatar: 'ゆ',
    assets: 'assets/ja/',
    levels: ['N5', 'N4'],
    vocabLevels: ['N5', 'N4'],
    callsTarget: {'N5': 15, 'N4': 20},
    accent: Color(0xFFF28BA8), // sakura
    hero: Color(0xFF3D1F2D),
    heroEnd: Color(0xFF1A1A2A),
    ring: Color(0xFF2E1824),
  );

  static const all = [de, ja];
  static Lang of(String code) => all.firstWhere((l) => l.code == code, orElse: () => de);
}

/// The active language. Only Store.setLang changes it.
Lang lang = Lang.de;

/// UI text: German while learning German, English while learning Japanese.
String tr(String de, String en) => lang == Lang.de ? de : en;
