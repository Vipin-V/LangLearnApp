// Pure helpers for Japanese text: romaji, comparison form, detection.

final _japanese = RegExp(r'[ぁ-ゖァ-ヺー一-鿿々]');
bool isJapanese(String s) => _japanese.hasMatch(s);

String toHiragana(String s) =>
    String.fromCharCodes([for (final c in s.runes) c >= 0x30A1 && c <= 0x30F6 ? c - 0x60 : c]);

const _numerals = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];

String _kanjiNumber(int n) {
  if (n < 10) return _numerals[n];
  if (n > 99) return '$n';
  final tens = n ~/ 10, ones = n % 10;
  return '${tens > 1 ? _numerals[tens] : ''}十${ones > 0 ? _numerals[ones] : ''}';
}

/// Comparison form: hiragana, kanji numerals, no punctuation or spaces.
String jaNorm(String s) {
  final half = String.fromCharCodes([for (final c in s.runes) c >= 0xFF10 && c <= 0xFF19 ? c - 0xFEE0 : c]);
  return toHiragana(half)
      .toLowerCase()
      .replaceAllMapped(RegExp(r'\d+'), (m) => _kanjiNumber(int.parse(m[0]!)))
      .replaceAll(RegExp(r'[^a-z0-9ぁ-ゖー一-鿿々]'), '');
}

const _kana = 'あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽゔぁぃぅぇぉゃゅょ';
const _latin =
    'a i u e o ka ki ku ke ko sa shi su se so ta chi tsu te to na ni nu ne no ha hi fu he ho ma mi mu me mo ya yu yo ra ri ru re ro wa o n ga gi gu ge go za ji zu ze zo da ji zu de do ba bi bu be bo pa pi pu pe po vu a i u e o ya yu yo';
final Map<String, String> _table = () {
  final latin = _latin.split(' ');
  return {for (var i = 0; i < _kana.length; i++) _kana[i]: latin[i]};
}();

const _combos = {
  'ふぁ': 'fa', 'ふぃ': 'fi', 'ふぇ': 'fe', 'ふぉ': 'fo', 'てぃ': 'ti', 'でぃ': 'di', 'うぃ': 'wi',
  'うぇ': 'we', 'ちぇ': 'che', 'じぇ': 'je', 'しぇ': 'she',
};

/// Words whose は / へ / を are read as particles. Kana content keeps particles as separate words.
const _words = {
  'は': 'wa', 'へ': 'e', 'を': 'o', 'では': 'dewa', 'には': 'niwa', 'とは': 'towa', 'こんにちは': 'konnichiwa', 'こんばんは': 'konbanwa',
};

String _word(String kana) {
  final k = toHiragana(kana);
  final out = StringBuffer();
  var double = false;
  var last = '';
  for (var i = 0; i < k.length; i++) {
    final c = k[i];
    if (c == 'っ') {
      double = true;
      continue;
    }
    if (c == 'ー') {
      if (last.isNotEmpty) out.write(last[last.length - 1]);
      continue;
    }
    var r = _table[c];
    final next = i + 1 < k.length ? k[i + 1] : '';
    final combo = _combos['$c$next'];
    if (combo != null) {
      r = combo;
      i++;
    } else if (r != null && r.length > 1 && r.endsWith('i') && next.isNotEmpty && 'ゃゅょ'.contains(next)) {
      final stem = r.substring(0, r.length - 1); // ki -> k, shi -> sh
      final vowel = _table[next]!.substring(1);
      r = const ['sh', 'ch', 'j'].contains(stem) ? '$stem$vowel' : '${stem}y$vowel';
      i++;
    }
    if (r == 'n' && next.isNotEmpty && 'あいうえおやゆよ'.contains(next)) r = "n'"; // こんや kon'ya, not ko-nya
    r ??= const {'。': '.', '、': ',', '？': '?', '！': '!'}[c] ?? c;
    if (double) {
      out.write(r.startsWith('ch') ? 't' : r[0]);
      double = false;
    }
    out.write(r);
    last = r;
  }
  return out.toString();
}

/// The sound of a single kana, ignoring particle readings (は is "ha" in a chart).
String kanaSound(String kana) => _word(kana);

/// Chart rows: five columns, a space marks a gap.
const hiraganaRows = [
  'あいうえお', 'かきくけこ', 'さしすせそ', 'たちつてと', 'なにぬねの', 'はひふへほ', 'まみむめも', 'や ゆ よ', 'らりるれろ', 'わ   を', 'ん    ',
  'がぎぐげご', 'ざじずぜぞ', 'だぢづでど', 'ばびぶべぼ', 'ぱぴぷぺぽ',
];

String toKatakana(String s) => String.fromCharCodes([for (final c in s.runes) c >= 0x3041 && c <= 0x3096 ? c + 0x60 : c]);

List<String> kanaRows({required bool katakana}) => [for (final r in hiraganaRows) katakana ? toKatakana(r) : r];

List<String> kanaChars({required bool katakana}) =>
    [for (final r in kanaRows(katakana: katakana)) ...r.split('').where((c) => c != ' ')];

final _punct = RegExp(r'[。、？！.,?!]+$');

/// Hepburn romaji for spaced kana.
String romaji(String kana) => kana
    .split(RegExp(r'\s+|(?<=[、。？！])'))
    .where((w) => w.isNotEmpty)
    .map((w) {
      final tail = _punct.firstMatch(w)?[0] ?? '';
      final head = w.substring(0, w.length - tail.length);
      return (_words[head] ?? _word(head)) + _word(tail);
    })
    .join(' ');
