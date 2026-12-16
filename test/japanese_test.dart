import 'package:anruf/japanese.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('romaji: particles, digraphs, small tsu, long vowel', () {
    expect(romaji('わたし は がくせい です'), 'watashi wa gakusei desu');
    expect(romaji('がっこう へ いきます。'), 'gakkou e ikimasu.');
    expect(romaji('コーヒー を ください'), 'koohii o kudasai');
    expect(romaji('こんにちは、ちょっと まって'), 'konnichiwa, chotto matte');
    expect(romaji('じゃあ、しゅくだい'), 'jaa, shukudai');
    expect(romaji('まっちゃ'), 'matcha');
    expect(romaji('ファミリー'), 'famirii');
    expect(romaji('はは'), 'haha');
  });

  test('normalising folds katakana, punctuation and digits', () {
    expect(jaNorm('コーヒー、ください。'), 'こーひーください');
    expect(jaNorm('３時 です！'), '三時です');
    expect(jaNorm('15分'), '十五分');
    expect(jaNorm('hello?'), 'hello');
  });

  test('kana charts are complete and ignore particle readings', () {
    expect(kanaChars(katakana: false).length, 71);
    expect(kanaChars(katakana: true).toSet().length, 71);
    expect(kanaChars(katakana: true).first, 'ア');
    expect(kanaSound('は'), 'ha');
    expect(kanaSound('ヘ'), 'he');
    expect(kanaRows(katakana: false).every((r) => r.length == 5), isTrue);
  });

  test('detects Japanese', () {
    expect(isJapanese('元気'), isTrue);
    expect(isJapanese('Termin'), isFalse);
  });
}
