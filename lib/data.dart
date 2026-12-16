import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ja_content.dart';
import 'japanese.dart';
import 'lang.dart';
import 'models.dart';

// ───────────────────────── Content (bundled assets) ─────────────────────────

class Content {
  static final Content i = Content._();
  Content._();

  List<VocabEntry> vocab = [];
  Map<int, VocabEntry> byId = {};
  List<Scenario> scenarios = [];
  SmallTalk smallTalk = SmallTalk.fallback;
  late VocabIndex index;

  Map<String, Reading> _readings = {};

  /// Kana and English of a Japanese line (or of several lines joined by spaces).
  Reading? readingOf(String text) {
    final whole = _readings[text];
    if (whole != null) return whole;
    final parts = [for (final p in text.split(' ')) _readings[p]];
    if (parts.contains(null)) return null;
    return (kana: parts.map((p) => p!.kana).join(' '), en: parts.map((p) => p!.en).join(' '));
  }

  /// Loads one language's bundled content and swaps it in once it is complete.
  Future<void> load([Lang? of]) async {
    final l = of ?? lang;
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets();
    final ja = JaParser();
    final words = <VocabEntry>[];
    final found = <Scenario>[];
    var talk = SmallTalk.fallback;

    final vocabFiles = assets.where((a) => a.startsWith('${l.assets}vocab/')).toList()..sort();
    // N5 before N4: a word listed in both keeps the easier level.
    if (l == Lang.ja) vocabFiles.sort((a, b) => b.compareTo(a));
    final seen = <String>{};
    for (final f in vocabFiles) {
      try {
        final text = await rootBundle.loadString(f);
        final entries = l == Lang.ja
            ? ja.vocab(text, f.split('/').last.split('.').first.toUpperCase())
            : [for (final e in jsonDecode(text) as List) VocabEntry.fromJson(e)];
        for (final v in entries) {
          if (seen.add('${v.lemma.toLowerCase()}|${v.kana}')) words.add(v);
        }
      } catch (e) {
        debugPrint('vocab $f: $e');
      }
    }
    // German ids follow the word list; Japanese keeps file order (ids are hashes).
    if (l == Lang.de) words.sort((a, b) => a.id.compareTo(b.id));

    for (final f in assets.where((a) => a.startsWith('${l.assets}scenarios/') && a.endsWith('.json'))) {
      try {
        final data = jsonDecode(await rootBundle.loadString(f));
        if (f.endsWith('smalltalk.json')) {
          talk = l == Lang.ja ? ja.smallTalk(data) : SmallTalk.fromJson(data);
        } else {
          for (final s in data as List) {
            final sc = l == Lang.ja ? ja.scenario(s) : Scenario.fromJson(s);
            if (sc.turns.isNotEmpty) found.add(sc);
          }
        }
      } catch (e) {
        debugPrint('scenario $f: $e');
      }
    }

    vocab = words;
    byId = {for (final v in words) v.id: v};
    scenarios = found;
    smallTalk = talk;
    _readings = ja.readings;
    index = VocabIndex(words);
  }

  List<VocabEntry> wordsAt(String level) => vocab.where((v) => v.level == level).toList();
  List<Scenario> scenariosAt(String level) => scenarios.where((s) => s.level == level).toList();
}

/// Finds which dictionary words occur in a German sentence (inflection-tolerant).
class VocabIndex {
  final Map<String, int> _exact = {};
  final List<MapEntry<String, int>> _stems = [];

  final Map<String, int> _ja = {};
  int _longestJa = 1;

  VocabIndex(List<VocabEntry> vocab) {
    for (final v in vocab) {
      if (isJapanese(v.lemma)) {
        _addJa(v);
        continue;
      }
      final lemma = Verifier.norm(v.lemma);
      if (lemma.isEmpty || lemma.contains(' ')) continue; // multi-word phrases: skip
      _exact.putIfAbsent(lemma, () => v.id);
      if (v.pos == 'verb' && lemma.length > 5) {
        final stem = lemma.endsWith('en') ? lemma.substring(0, lemma.length - 2) : lemma.substring(0, lemma.length - 1);
        if (stem.length >= 4) _stems.add(MapEntry(stem, v.id));
      }
    }
  }

  static const _endings = ['', 'e', 'en', 'n', 'er', 'es', 'em', 's', 'st', 't', 'te', 'ten', 'est'];

  /// Dictionary form plus, for verbs and adjectives, the stem that survives conjugation.
  void _addJa(VocabEntry v) {
    void add(String key) {
      // One kana would match almost anywhere; one kanji is specific enough.
      if (key.length < 2 && !RegExp(r'[\u4e00-\u9fff]').hasMatch(key)) return;
      _ja.putIfAbsent(key, () => v.id);
      _longestJa = max(_longestJa, key.length);
    }

    final word = jaNorm(v.lemma);
    add(word);
    if (v.pos == 'verb' || v.pos == 'adj-i') {
      final cut = word.endsWith('する') ? 2 : 1;
      if (word.length > cut) add(word.substring(0, word.length - cut));
    }
  }

  /// Longest match first, because Japanese has no spaces.
  Set<int> _findJa(String sentence) {
    final s = jaNorm(sentence);
    final out = <int>{};
    var i = 0;
    while (i < s.length) {
      var step = 1;
      for (var len = min(_longestJa, s.length - i); len > 0; len--) {
        final hit = _ja[s.substring(i, i + len)];
        if (hit != null) {
          out.add(hit);
          step = len;
          break;
        }
      }
      i += step;
    }
    return out;
  }

  Set<int> find(String sentence) {
    if (isJapanese(sentence)) return _findJa(sentence);
    final out = <int>{};
    for (final tok in Verifier.tokens(sentence)) {
      int? hit;
      for (final end in _endings) {
        if (tok.length > end.length + 1 && tok.endsWith(end)) {
          hit = _exact[tok.substring(0, tok.length - end.length)];
          if (hit != null) break;
        }
      }
      if (hit == null && tok.length >= 5) {
        for (final s in _stems) {
          if (tok.startsWith(s.key)) {
            hit = s.value;
            break;
          }
        }
      }
      if (hit != null) out.add(hit);
    }
    return out;
  }
}

// ───────────────────────── Spoken-answer verification ─────────────────────────

class MatchResult {
  final double score; // 0..1
  final List<bool> targetHits; // per target token
  final List<String> targetWords; // display tokens of the target
  const MatchResult(this.score, this.targetHits, this.targetWords);
  bool get passed => score >= Verifier.passMark;
}

class Verifier {
  static const passMark = 0.75;

  static const _digits = {
    '0': 'null', '1': 'eins', '2': 'zwei', '3': 'drei', '4': 'vier', '5': 'fuenf', '6': 'sechs',
    '7': 'sieben', '8': 'acht', '9': 'neun', '10': 'zehn', '11': 'elf', '12': 'zwoelf',
    '15': 'fuenfzehn', '20': 'zwanzig', '30': 'dreissig',
  };

  static String norm(String s) => s
      .toLowerCase()
      .replaceAll('ä', 'ae')
      .replaceAll('ö', 'oe')
      .replaceAll('ü', 'ue')
      .replaceAll('ß', 'ss')
      .replaceAll(RegExp(r"[^a-z0-9 ]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static List<String> tokens(String s) =>
      [for (final t in norm(s).split(' ')) if (t.isNotEmpty) _digits[t] ?? t];

  static int _lev(String a, String b) {
    if (a == b) return 0;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = [i, ...List.filled(b.length, 0)];
      for (var j = 1; j <= b.length; j++) {
        cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)].reduce(min);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  static bool _close(String a, String b) {
    if (a == b) return true;
    final longest = max(a.length, b.length);
    if (longest <= 3) return false;
    return _lev(a, b) / longest <= 0.25;
  }

  /// Whether free speech produced a real sentence.
  static bool heardEnough(String heard) => isJapanese(heard) ? jaNorm(heard).length >= 3 : tokens(heard).length >= 2;

  /// Japanese is compared character by character, against the written form and the reading.
  // shortcut: a transcript mixing kanji and kana unlike both forms scores low; a reading dictionary would fix it.
  static MatchResult _compareJa(String target, String heard, String? kana) {
    final h = jaNorm(heard);
    final written = _chars([for (final m in RegExp(r'\d+|.').allMatches(target)) m[0]!], h);
    if (kana == null) return written;
    final spoken = _chars(kana.split(' '), h);
    return spoken.score > written.score ? spoken : written;
  }

  static MatchResult _chars(List<String> display, String h) {
    final units = [for (final d in display) jaNorm(d)];
    final t = units.join();
    final dp = List.generate(t.length + 1, (_) => List.filled(h.length + 1, 0));
    for (var i = t.length - 1; i >= 0; i--) {
      for (var j = h.length - 1; j >= 0; j--) {
        dp[i][j] = t[i] == h[j] ? dp[i + 1][j + 1] + 1 : max(dp[i + 1][j], dp[i][j + 1]);
      }
    }
    final hit = List.filled(t.length, false);
    var i = 0, j = 0;
    while (i < t.length && j < h.length) {
      if (t[i] == h[j]) {
        hit[i++] = true;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }
    var at = 0;
    final hits = <bool>[];
    for (final u in units) {
      final got = hit.sublist(at, at + u.length).where((x) => x).length;
      hits.add(got >= u.length * 0.6); // punctuation has length 0 and always counts
      at += u.length;
    }
    final total = t.length + h.length;
    return MatchResult(total == 0 ? 0 : 2 * dp[0][0] / total, hits, display);
  }

  /// Fuzzy LCS alignment between what should be said and what was heard.
  static MatchResult compare(String target, String heard, {String? kana}) {
    if (isJapanese(target)) return _compareJa(target, heard, kana);
    final display = target.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final t = [for (final w in display) tokens(w).join()];
    final h = tokens(heard);
    final n = t.length, m = h.length;
    final dp = List.generate(n + 1, (_) => List.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        dp[i][j] = t[i].isNotEmpty && _close(t[i], h[j]) ? dp[i + 1][j + 1] + 1 : max(dp[i + 1][j], dp[i][j + 1]);
      }
    }
    final hits = List.filled(n, false);
    var i = 0, j = 0;
    while (i < n && j < m) {
      if (t[i].isNotEmpty && _close(t[i], h[j]) && dp[i][j] == dp[i + 1][j + 1] + 1) {
        hits[i] = true;
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }
    final matched = dp[0][0];
    final denom = n + m;
    final score = denom == 0 ? 0.0 : 2 * matched / denom;
    return MatchResult(score, hits, display);
  }
}

// ───────────────────────── Persistent learner state ─────────────────────────

class Store extends ChangeNotifier {
  static final Store i = Store._();
  Store._();
  late SharedPreferences _p;

  String level = 'B1';
  Map<String, String> levelReachedAt = {}; // level -> ISO date
  List<CallRecord> calls = [];
  List<Note> notes = [];
  Map<int, WordState> words = {};

  // Settings
  double speed = 0.85; // 1.0 = natural TTS speed
  int callHour = 19, callMinute = 0;
  bool dailyCall = true;
  String? voiceName;
  bool showEnglish = false; // show caller subtitles by default
  bool? romajiChoice; // null until set in settings or a call
  /// On by default only until the basic hiragana are learned: reading kana is the goal.
  bool get showRomaji => romajiChoice ?? kanaLearned(kanaChars(katakana: false).take(46)) < 46;
  set showRomaji(bool v) => romajiChoice = v;
  Set<String> grammar = {}; // ids of passed grammar lessons
  Map<String, int> kana = {}; // kana -> correct quiz answers
  Set<DateTime> _otherDays = {}; // days with a completed call in another language

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    speed = _p.getDouble('speed') ?? 0.85;
    callHour = _p.getInt('callHour') ?? 19;
    callMinute = _p.getInt('callMinute') ?? 0;
    dailyCall = _p.getBool('dailyCall') ?? true;
    showEnglish = _p.getBool('showEnglish') ?? false;
    romajiChoice = _p.getBool('romaji');
    _read(_p.getString('lang') ?? 'de');
  }

  /// Switches the language and loads its separate progress.
  void setLang(String code) {
    _read(code);
    _p.setString('lang', lang.code);
    notifyListeners();
  }

  /// The level reached in any language, without switching to it.
  String levelOf(Lang l) => _p.getString('${l.prefix}level') ?? l.levels.first;

  int kanaLearned(Iterable<String> chars) => chars.where((c) => (kana[c] ?? 0) >= kanaGoal).length;
  static const kanaGoal = 3; // correct quiz answers until a kana counts as learned

  List<CallRecord> _calls(String prefix) =>
      [for (final c in jsonDecode(_p.getString('${prefix}calls') ?? '[]')) CallRecord.fromJson(c)];

  void _read(String code) {
    lang = Lang.of(code);
    final k = lang.prefix;
    level = _p.getString('${k}level') ?? lang.levels.first;
    levelReachedAt = Map<String, String>.from(jsonDecode(_p.getString('${k}levelReachedAt') ?? '{}'));
    levelReachedAt.putIfAbsent(lang.levels.first, () => DateTime.now().toIso8601String());
    calls = _calls(k);
    notes = [for (final n in jsonDecode(_p.getString('${k}notes') ?? '[]')) Note.fromJson(n)];
    words = {
      for (final e in (jsonDecode(_p.getString('${k}words') ?? '{}') as Map).entries)
        int.parse(e.key): WordState.fromJson(e.value)
    };
    voiceName = _p.getString('${k}voiceName');
    kana = Map<String, int>.from(jsonDecode(_p.getString('${k}kana') ?? '{}'));
    grammar = Set<String>.from(jsonDecode(_p.getString('${k}grammar') ?? '[]'));
    _otherDays = {
      for (final other in Lang.all)
        if (other != lang)
          for (final c in _calls(other.prefix))
            if (c.completed) _day(c.start)
    };
  }

  void _save() {
    final k = lang.prefix;
    _p.setString('${k}level', level);
    _p.setString('${k}levelReachedAt', jsonEncode(levelReachedAt));
    _p.setString('${k}calls', jsonEncode([for (final c in calls) c.toJson()]));
    _p.setString('${k}notes', jsonEncode([for (final n in notes) n.toJson()]));
    _p.setString('${k}words', jsonEncode({for (final e in words.entries) '${e.key}': e.value.toJson()}));
    _p.setString('${k}kana', jsonEncode(kana));
    if (romajiChoice != null) _p.setBool('romaji', romajiChoice!);
    _p.setString('${k}grammar', jsonEncode(grammar.toList()));
    _p.setDouble('speed', speed);
    _p.setInt('callHour', callHour);
    _p.setInt('callMinute', callMinute);
    _p.setBool('dailyCall', dailyCall);
    if (voiceName != null) _p.setString('${k}voiceName', voiceName!);
    _p.setBool('showEnglish', showEnglish);
    notifyListeners();
  }

  void update(VoidCallback f) {
    f();
    _save();
  }

  // ── words
  static const newPerSession = 8;

  /// Words to review today (at most 20), and new words from the current level to meet.
  ({List<VocabEntry> due, List<VocabEntry> fresh}) reviewQueue([DateTime? at]) {
    final now = at ?? DateTime.now();
    return (
      due: [for (final v in Content.i.vocab) if (words[v.id]?.isDue(now) ?? false) v].take(20).toList(),
      fresh: [
        for (final v in Content.i.vocab)
          if (v.level == level && words[v.id]?.due == null && !(words[v.id]?.learned ?? false)) v
      ].take(newPerSession).toList(),
    );
  }

  void reviewWord(int id, bool knew) => update(() => word(id).review(knew, DateTime.now()));
  WordState word(int id) => words.putIfAbsent(id, () => WordState());
  void markSeen(Iterable<int> ids) => update(() {
        for (final id in ids) {
          word(id).seen++;
        }
      });
  void markSpoken(Iterable<int> ids) => update(() {
        for (final id in ids) {
          final w = word(id);
          w.spoken++;
          w.learnedAt ??= DateTime.now();
        }
      });
  void toggleLearned(int id) => update(() {
        final w = word(id);
        w.learnedAt = w.learned ? null : DateTime.now();
      });
  int learnedCount([String? atLevel]) => words.entries
      .where((e) => e.value.learned && (atLevel == null || Content.i.byId[e.key]?.level == atLevel))
      .length;

  // ── calls / notes
  void addCall(CallRecord c) => update(() => calls.add(c));
  void addNote(Note n) => update(() => notes.insert(0, n));
  void deleteNote(String id) => update(() => notes.removeWhere((n) => n.id == id));

  // ── streak
  /// A completed call in any language keeps the streak.
  Set<DateTime> get _days => {..._otherDays, for (final c in calls) if (c.completed) _day(c.start)};

  int get streak {
    final days = _days;
    var d = _day(DateTime.now());
    if (!days.contains(d)) d = d.subtract(const Duration(days: 1)); // today's call may still be ahead
    var n = 0;
    while (days.contains(d)) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  bool get calledToday => _days.contains(_day(DateTime.now()));
  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);
}

// ───────────────────────── Curriculum: B1 → B2 → C1 ─────────────────────────

/// Mastery of a level is built from three parts so that promotion needs
/// consistent practice, good pronunciation AND vocabulary growth.
class LevelProgress {
  final String level;
  final double calls, accuracy, words; // each 0..1
  final int callsDone, callsTarget, wordsLearned, wordsTarget;
  final double avgAccuracy;
  const LevelProgress(this.level, this.calls, this.accuracy, this.words, this.callsDone, this.callsTarget,
      this.wordsLearned, this.wordsTarget, this.avgAccuracy);
  double get mastery => 0.3 * calls + 0.3 * accuracy + 0.4 * words;
  bool get ready => mastery >= 0.999;
}

class Curriculum {
  static const accuracyTarget = 0.85;
  static const wordShare = 0.6; // share of a level's word list to learn

  static LevelProgress progress(String level) {
    final s = Store.i;
    final done = s.calls.where((c) => c.completed && c.level == level).toList();
    final recent = done.length > 10 ? done.sublist(done.length - 10) : done;
    final avg = recent.isEmpty ? 0.0 : recent.map((c) => c.accuracy).reduce((a, b) => a + b) / recent.length;
    final levelWords = Content.i.wordsAt(level).length;
    final wordsTarget = levelWords == 0 ? 300 : (levelWords * wordShare).round();
    final learned = s.learnedCount(level);
    final ct = lang.callsTarget[level]!;
    return LevelProgress(
      level,
      min(1, done.length / ct),
      min(1, avg / accuracyTarget),
      min(1, learned / wordsTarget),
      done.length,
      ct,
      learned,
      wordsTarget,
      avg,
    );
  }

  /// 0..1 along the whole B1 → C1 journey.
  static double journey() {
    final idx = lang.levels.indexOf(Store.i.level);
    return ((idx + progress(Store.i.level).mastery) / lang.levels.length).clamp(0, 1);
  }

  static String? nextLevel(String l) {
    final i = lang.levels.indexOf(l);
    return i + 1 < lang.levels.length ? lang.levels[i + 1] : null;
  }

  static void promote() {
    final next = nextLevel(Store.i.level);
    if (next == null) return;
    Store.i.update(() {
      Store.i.level = next;
      Store.i.levelReachedAt[next] = DateTime.now().toIso8601String();
    });
  }

  /// 70 % current level, 15 % review of the level below, 15 % preview of the
  /// next one (only once mastery passes 50 %), least-recently-used first.
  static Scenario? pick({Random? rng}) {
    rng ??= Random();
    final cur = Store.i.level;
    final levels = lang.levels;
    final idx = levels.indexOf(cur);
    final roll = rng.nextDouble();
    var target = cur;
    if (roll < 0.15 && idx > 0) {
      target = levels[idx - 1];
    } else if (roll > 0.85 && idx < levels.length - 1 && progress(cur).mastery >= 0.5) {
      target = levels[idx + 1];
    }
    var pool = Content.i.scenariosAt(target);
    if (pool.isEmpty) pool = Content.i.scenariosAt(cur);
    if (pool.isEmpty) pool = Content.i.scenarios;
    if (pool.isEmpty) return null;
    final lastUsed = <String, DateTime>{};
    for (final c in Store.i.calls) {
      lastUsed[c.scenarioId] = c.start;
    }
    pool.shuffle(rng);
    pool.sort((a, b) => (lastUsed[a.id] ?? DateTime(2000)).compareTo(lastUsed[b.id] ?? DateTime(2000)));
    return pool.first;
  }
}
