import 'dart:convert';
import 'dart:io';

import 'package:anruf/data.dart';
import 'package:anruf/lang.dart';
import 'package:anruf/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => lang = Lang.de);

  final kanaOnly = RegExp(r'^[ぁ-ゖァ-ヺー 。、？！]+$');

  test('every Japanese vocab row is complete and its kana has no kanji', () {
    for (final f in Directory('assets/ja/vocab').listSync().whereType<File>()) {
      for (final row in f.readAsLinesSync()) {
        if (row.trim().isEmpty || row.startsWith('#')) continue;
        final cols = row.split('|');
        expect(cols.length, 8, reason: row);
        expect(cols.every((c) => c.trim().isNotEmpty), isTrue, reason: row);
        expect(cols[1], matches(kanaOnly), reason: row);
        expect(cols[6], matches(kanaOnly), reason: row);
        expect(topicLabels.keys, contains(cols[4]), reason: row);
      }
    }
  });

  test('every Japanese scenario line is [ja, kana, en]', () {
    void walk(dynamic node, String at) {
      if (node is Map) {
        for (final e in node.entries) {
          if (e.key != 'title') walk(e.value, '$at.${e.key}');
        }
      } else if (node is List) {
        if (node.length == 3 && node.every((x) => x is String)) {
          expect(node[1], matches(kanaOnly), reason: '$at ${node[0]}');
          expect(node[0].contains(' '), isFalse, reason: 'joined lines are split on spaces: ${node[0]}');
        } else {
          for (final x in node) {
            walk(x, at);
          }
        }
      }
    }

    for (final f in Directory('assets/ja/scenarios').listSync().whereType<File>()) {
      walk(jsonDecode(f.readAsStringSync()), f.path);
    }
  });

  test('Japanese content loads with readings and unique ids', () async {
    lang = Lang.ja;
    final c = Content.i;
    await c.load();
    expect(c.vocab.length, greaterThan(350));
    expect(c.byId.length, c.vocab.length);
    expect(c.scenariosAt('N5').length, 12);
    expect(c.scenariosAt('N4').length, 6);
    expect(c.smallTalk.openers['N5'], isNotEmpty);
    expect(c.smallTalk.openers['N4'], isNotEmpty);
    for (final s in c.scenarios) {
      for (final t in s.turns) {
        expect(c.readingOf(t.callerDe), isNotNull);
        expect(c.readingOf(t.modelDe), isNotNull);
      }
    }
    final joined = '${c.smallTalk.reactions['positive']!.first} ${c.smallTalk.reactions['bridge']!.first}';
    expect(c.readingOf(joined)!.kana, contains('れんしゅう'));
  });

  test('German content still loads', () async {
    await Content.i.load(Lang.de);
    expect(Content.i.vocab.length, 1894, reason: '1904 rows, 10 repeated lemmas');
    expect(Content.i.scenarios.length, 57);
  });

  test('Japanese speech is scored against writing and reading', () {
    expect(Verifier.compare('コーヒーをください。', 'コーヒーをください').passed, isTrue);
    expect(Verifier.compare('三時に会いましょう。', '3時に会いましょう').passed, isTrue);
    expect(Verifier.compare('私は学生です。', 'わたしはがくせいです', kana: 'わたし は がくせい です。').passed, isTrue);
    expect(Verifier.compare('15分待ってください。', '十五分待ってください').passed, isTrue);
    final miss = Verifier.compare('駅はどこですか。', 'コーヒーをください', kana: 'えき は どこ です か。');
    expect(miss.passed, isFalse);
    expect(miss.targetHits, contains(false));
    expect(Verifier.compare('駅はどこですか。', '').score, 0);
    expect(Verifier.heardEnough('そうです'), isTrue);
    expect(Verifier.heardEnough('あ'), isFalse);
  });

  test('Japanese words are found inside sentences, including conjugated verbs', () async {
    lang = Lang.ja;
    await Content.i.load();
    final found = {for (final id in Content.i.index.find('毎朝コーヒーを飲みます。')) Content.i.byId[id]!.de};
    expect(found, containsAll(['コーヒー', '飲む']));
    final travel = {for (final id in Content.i.index.find('旅行が好きです。')) Content.i.byId[id]!.de};
    expect(travel, contains('旅行'));
    expect(travel, isNot(contains('行く')));
  });

  test('each language keeps its own progress; German keys are unchanged', () async {
    SharedPreferences.setMockInitialValues({
      'level': 'B2',
      'words': '{"1":{"s":2,"p":1,"l":"2026-01-01T00:00:00.000"}}',
    });
    final s = Store.i;
    await s.load();
    expect(s.level, 'B2');
    expect(s.learnedCount(), 1);

    s.setLang('ja');
    expect(s.level, 'N5');
    expect(s.words, isEmpty);
    s.toggleLearned(99);
    s.addCall(CallRecord(
        start: DateTime.now(), seconds: 60, level: 'N5', scenarioId: 'x', scenarioTitle: 'x', category: 'travel',
        turnsDone: 4, turnsTotal: 4, attempts: 4, accuracy: 1, wordIds: const [], completed: true));

    s.setLang('de');
    expect(s.level, 'B2');
    expect(s.words.keys, [1]);
    expect(s.calls, isEmpty);
    expect(s.streak, 1, reason: 'a Japanese call keeps the streak');
    final p = await SharedPreferences.getInstance();
    expect(p.getString('ja_words'), contains('99'));
    expect(p.getString('words'), isNot(contains('99')));
  });
}
