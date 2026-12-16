// Parsers for the Japanese content in assets/ja/. Every line is [ja, kana, en].
import 'japanese.dart';
import 'models.dart';

typedef Reading = ({String kana, String en});

/// Kana and English for every Japanese line, looked up by its written form.
class JaParser {
  final readings = <String, Reading>{};

  String _line(dynamic l) {
    readings['${l[0]}'] = (kana: '${l[1]}', en: '${l[2]}');
    return '${l[0]}';
  }

  String _en(dynamic l) => '${l[2]}';

  /// Rows of `ja|kana|en|pos|topic|example ja|example kana|example en`.
  List<VocabEntry> vocab(String text, String level) => [
        for (final row in text.split('\n'))
          if (row.trim().isNotEmpty && !row.startsWith('#')) _word(row.trim().split('|'), level),
      ];

  VocabEntry _word(List<String> f, String level) {
    final example = f.sublist(5, 8);
    return VocabEntry(
      id: _id('${f[0]}|${f[1]}'),
      de: f[0],
      lemma: f[0],
      kana: f[1],
      en: f[2],
      ipa: '${f[1]} · ${romaji(f[1])}',
      pos: f[3],
      level: level,
      topic: f[4],
      notes: '',
      examples: [Example(_line(example), example[2])],
    );
  }

  /// Stable across reordering of the word list, so saved progress keeps pointing at the same word.
  static int _id(String s) => s.codeUnits.fold(7, (h, c) => (h * 31 + c) & 0x3FFFFFFF);

  Scenario scenario(Map j) => Scenario(
        id: j['id'],
        level: j['level'],
        category: j['category'],
        titleDe: '${j['title'][0]} · ${j['title'][1]}',
        titleEn: j['title'][1],
        role: j['role'],
        roleEn: j['role'],
        introDe: _line(j['intro']),
        introEn: _en(j['intro']),
        function: '',
        grammar: '',
        outroDe: _line(j['outro']),
        outroEn: _en(j['outro']),
        turns: [
          for (final t in j['turns'] as List)
            Turn(
              callerDe: _line(t['caller']),
              callerEn: _en(t['caller']),
              hintEn: t['hint'],
              modelDe: _line(t['answer']),
              modelEn: _en(t['answer']),
              reactionDe: _line(t['reaction']),
              tip: t['tip'] ?? '',
              keywords: const [],
            ),
        ],
      );

  SmallTalk smallTalk(Map j) {
    List<String> lines(dynamic l) => [for (final x in l as List) _line(x)];
    return SmallTalk(
      {
        for (final e in (j['openers'] as Map).entries)
          '${e.key}': [
            for (final o in e.value as List) Opener(_line(o['line']), _en(o['line']), lines(o['followups'])),
          ],
      },
      {for (final e in (j['reactions'] as Map).entries) '${e.key}': lines(e.value)},
      {for (final e in (j['goodbyes'] as Map).entries) '${e.key}': lines(e.value)},
    );
  }
}
