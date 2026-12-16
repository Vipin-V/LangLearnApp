import 'dart:io';
import 'dart:convert';

import 'package:anruf/data.dart';
import 'package:anruf/ja_grammar.dart';
import 'package:anruf/japanese.dart';
import 'package:anruf/lang.dart';
import 'package:anruf/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => lang = Lang.de);

  test('every grammar drill has one gap, three different options and a readable sentence', () {
    expect({for (final l in jaLessons) l.id}.length, jaLessons.length);
    for (final l in jaLessons) {
      expect(l.examples, hasLength(3), reason: l.id);
      expect(l.drills, hasLength(3), reason: l.id);
      for (final e in l.examples) {
        expect(e, hasLength(3), reason: l.id);
        expect(romaji(e[1]), isNot(matches(RegExp(r'[ぁ-ゖァ-ヺ一-鿿]'))), reason: e[1]);
      }
      for (final d in l.drills) {
        expect(d, hasLength(5), reason: '${l.id} ${d[0]}');
        expect('＿'.allMatches(d[0]), hasLength(1), reason: d[0]);
        expect(d.sublist(2).toSet(), hasLength(3), reason: d[0]);
        expect(d[0], isNot(matches(RegExp(r'[一-鿿]'))), reason: d[0]);
      }
    }
  });

  test('every Japanese reading turns fully into romaji', () {
    final lines = <String>[];
    for (final f in Directory('assets/ja/vocab').listSync().whereType<File>()) {
      for (final row in f.readAsLinesSync()) {
        if (row.isEmpty || row.startsWith('#')) continue;
        final c = row.split('|');
        lines.addAll([c[1], c[6]]);
      }
    }
    void walk(dynamic n) {
      if (n is Map) {
        n.values.forEach(walk);
      } else if (n is List && n.length == 3 && n.every((x) => x is String)) {
        lines.add(n[1]);
      } else if (n is List) {
        n.forEach(walk);
      }
    }

    for (final f in Directory('assets/ja/scenarios').listSync().whereType<File>()) {
      walk(jsonDecode(f.readAsStringSync()));
    }
    for (final l in lines) {
      expect(romaji(l), isNot(matches(RegExp(r'[ぁ-ゖァ-ヺー]'))), reason: l);
    }
    expect(romaji('こんや'), "kon'ya");
  });

  test('a remembered word waits longer, a forgotten one returns tomorrow', () {
    final day = DateTime(2026, 1, 1, 20);
    final w = WordState();
    w.review(true, day);
    expect(w.due, DateTime(2026, 1, 2));
    expect(w.learned, isTrue);
    w.review(true, DateTime(2026, 1, 2));
    expect(w.due, DateTime(2026, 1, 5));
    expect(w.isDue(DateTime(2026, 1, 4)), isFalse);
    expect(w.isDue(DateTime(2026, 1, 5)), isTrue);
    w.review(false, DateTime(2026, 1, 5));
    expect(w.due, DateTime(2026, 1, 6));
    expect(w.box, 0);
    expect(WordState.fromJson(w.toJson()).due, w.due);
    expect(WordState(learnedAt: day).isDue(day), isFalse);
    expect(WordState(learnedAt: day).isDue(DateTime(2026, 1, 2)), isTrue);
  });

  test('the review queue offers new words of the current level and then brings them back', () async {
    SharedPreferences.setMockInitialValues({'lang': 'ja', 'showRomaji': true});
    lang = Lang.ja;
    await Content.i.load();
    await Store.i.load();
    final first = Store.i.reviewQueue();
    expect(first.due, isEmpty);
    expect(first.fresh, hasLength(Store.newPerSession));
    final id = first.fresh.first.id;
    Store.i.reviewWord(id, true);
    expect(Store.i.reviewQueue().fresh.map((v) => v.id), isNot(contains(id)));
    final later = Store.i.reviewQueue(DateTime.now().add(const Duration(days: 2)));
    expect(later.due.map((v) => v.id), [id]);
  });

  test('romaji is on for a beginner and fades once the basic hiragana are learned', () async {
    SharedPreferences.setMockInitialValues({'lang': 'ja'});
    await Store.i.load();
    expect(Store.i.showRomaji, isTrue);
    for (final k in kanaChars(katakana: false).take(46)) {
      Store.i.kana[k] = Store.kanaGoal;
    }
    expect(Store.i.showRomaji, isFalse);
    Store.i.showRomaji = true;
    expect(Store.i.showRomaji, isTrue);
  });
}
