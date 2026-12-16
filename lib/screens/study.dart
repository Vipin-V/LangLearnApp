import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../ja_grammar.dart';
import '../japanese.dart';
import '../lang.dart';
import '../models.dart';
import '../services.dart';
import '../ui.dart';
import 'kana.dart';

void _open(BuildContext context, Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

/// Japanese study path on the Today screen: read the script, learn the pattern, keep the words.
class StudyCard extends StatelessWidget {
  const StudyCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final kana = [...kanaChars(katakana: false), ...kanaChars(katakana: true)];
    final known = s.kanaLearned(kana);
    final next = jaLessons.where((l) => !s.grammar.contains(l.id)).firstOrNull;
    final queue = s.reviewQueue();
    return CardBox(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Label("Today's study")),
        const SizedBox(height: 6),
        _Step('あ', 'Kana', '$known of ${kana.length} learned', known / kana.length, () => _open(context, const KanaScreen())),
        _Step('文', 'Grammar', next == null ? 'All ${jaLessons.length} lessons passed' : 'Next: ${next.title}',
            s.grammar.length / jaLessons.length, () => _open(context, const GrammarScreen())),
        _Step('語', 'Word review', '${queue.due.length} to review · ${queue.fresh.length} new', null,
            () => _open(context, const ReviewScreen())),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  final String glyph, title, detail;
  final double? progress;
  final VoidCallback onTap;
  const _Step(this.glyph, this.title, this.detail, this.progress, this.onTap);
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: C.accent.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(13)),
              child: Text(glyph, locale: Lang.ja.locale, style: TextStyle(color: C.accent, fontSize: 20)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(detail, style: const TextStyle(color: C.muted, fontSize: 12.5)),
                if (progress != null) ...[const SizedBox(height: 6), Bar(progress!, height: 4)],
              ]),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: C.muted),
          ]),
        ),
      );
}

/// A Japanese line with its reading and, when enabled, romaji. Tap to hear it.
class _Line extends StatelessWidget {
  final String ja, kana, en;
  const _Line(this.ja, this.kana, this.en);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: CardBox(
          onTap: () => Voice.i.say(ja),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ja, locale: Lang.ja.locale, style: const TextStyle(fontSize: 20)),
                if (kana.replaceAll(' ', '') != ja) Text(kana, locale: Lang.ja.locale, style: TextStyle(color: C.accent)),
                if (Store.i.showRomaji)
                  Text(romaji(kana), style: const TextStyle(color: C.muted, fontSize: 12.5, fontStyle: FontStyle.italic)),
                const SizedBox(height: 4),
                Text(en, style: const TextStyle(color: C.muted)),
              ]),
            ),
            const Icon(Icons.volume_up, color: C.muted, size: 20),
          ]),
        ),
      );
}

class GrammarScreen extends StatelessWidget {
  const GrammarScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.i,
        builder: (context, _) {
          final done = Store.i.grammar;
          final next = jaLessons.where((l) => !done.contains(l.id)).firstOrNull;
          return Scaffold(
            appBar: AppBar(title: const Text('Grammar')),
            body: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: jaLessons.length,
              itemBuilder: (context, i) {
                final l = jaLessons[i];
                final passed = done.contains(l.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CardBox(
                    padding: const EdgeInsets.all(14),
                    color: l == next ? C.accent.withValues(alpha: 0.16) : null,
                    onTap: () => _open(context, LessonScreen(l)),
                    child: Row(children: [
                      SizedBox(width: 28, child: Text('${i + 1}', style: const TextStyle(color: C.muted))),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(l.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(l.pattern, locale: Lang.ja.locale, style: const TextStyle(color: C.muted, fontSize: 13)),
                        ]),
                      ),
                      Icon(passed ? Icons.check_circle : Icons.chevron_right, color: passed ? C.green : C.muted),
                    ]),
                  ),
                );
              },
            ),
          );
        },
      );
}

/// Explanation and examples, then three fill-the-gap questions.
class LessonScreen extends StatefulWidget {
  final Lesson lesson;
  const LessonScreen(this.lesson, {super.key});
  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  int _at = -1, _right = 0; // -1 while reading the lesson
  String? _chosen;
  List<String> _options = [];

  Lesson get l => widget.lesson;

  void _show(int at) => setState(() {
        _at = at;
        _chosen = null;
        if (at < l.drills.length) _options = l.drills[at].sublist(2)..shuffle();
        // passed only when every answer was right the first time
        if (at == l.drills.length && _right == at) Store.i.update(() => Store.i.grammar.add(l.id));
      });

  void _choose(String o) {
    if (_chosen != null) return;
    final d = l.drills[_at];
    if (o == d[2]) {
      HapticFeedback.lightImpact();
      _right++;
    }
    Voice.i.say(d[0].replaceFirst('＿', d[2]).replaceAll(RegExp('[AB]：| '), ''));
    setState(() => _chosen = o);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l.title)),
        body: SafeArea(child: _at < 0 ? _read() : (_at < l.drills.length ? _drill() : _result())),
      );

  Widget _read() => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Text(l.pattern, locale: Lang.ja.locale, style: TextStyle(color: C.accent, fontSize: 24, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Text(l.explain, locale: Lang.ja.locale, style: const TextStyle(height: 1.5)),
        const SizedBox(height: 18),
        const Label('Examples · tap to hear and repeat'),
        const SizedBox(height: 10),
        for (final e in l.examples) _Line(e[0], e[1], e[2]),
        const SizedBox(height: 8),
        FilledButton(onPressed: () => _show(0), child: const Text('Practise')),
      ]);

  Widget _drill() {
    final d = l.drills[_at];
    final shown = _chosen == null ? d[0] : d[0].replaceFirst('＿', d[2]);
    return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
      Bar(_at / l.drills.length),
      const SizedBox(height: 28),
      Text(shown.replaceAll(' B：', '\nB：'), locale: Lang.ja.locale, style: const TextStyle(fontSize: 22, height: 1.6)),
      const SizedBox(height: 8),
      Text(d[1], style: const TextStyle(color: C.muted)),
      const SizedBox(height: 24),
      for (final o in _options)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CardBox(
            color: _chosen != null && o == d[2]
                ? C.green.withValues(alpha: 0.35)
                : o == _chosen
                    ? C.red.withValues(alpha: 0.35)
                    : C.surface2,
            onTap: () => _choose(o),
            child: Center(child: Text(o, locale: Lang.ja.locale, style: const TextStyle(fontSize: 19))),
          ),
        ),
      if (_chosen != null) FilledButton(onPressed: () => _show(_at + 1), child: const Text('Continue')),
    ]);
  }

  Widget _result() {
    final passed = _right == l.drills.length;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(passed ? 'よくできました！' : 'もう一度！', locale: Lang.ja.locale, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 10),
        Text('$_right of ${l.drills.length} correct', style: const TextStyle(color: C.muted)),
        const SizedBox(height: 24),
        if (!passed)
          FilledButton(
              onPressed: () {
                _right = 0;
                _show(-1);
              },
              child: const Text('Read it again')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back to lessons')),
      ]),
    );
  }
}

/// Spaced review with active recall: think of the answer before seeing it.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  // (word, first meeting): a new word is shown once, then recalled at the end of the queue
  late final List<(VocabEntry, bool)> _cards = () {
    final q = Store.i.reviewQueue();
    return [for (final v in q.due) (v, false), for (final v in q.fresh) (v, true)];
  }();
  final _missed = <int>{};
  int _at = 0;
  bool _shown = false;

  void _next() => setState(() {
        _at++;
        _shown = false;
      });

  void _met(VocabEntry v) {
    _cards.add((v, false));
    _next();
  }

  void _answer(VocabEntry v, bool knew) {
    if (!knew) {
      Store.i.reviewWord(v.id, false);
      _missed.add(v.id);
      _cards.add((v, false));
    } else if (!_missed.contains(v.id)) {
      Store.i.reviewWord(v.id, true); // a word missed today stays due tomorrow
    }
    _next();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Word review')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: _at >= _cards.length ? _finished() : _card(),
          ),
        ),
      );

  Widget _card() {
    final (v, fresh) = _cards[_at];
    // Early on recognise the Japanese; once it has stuck, produce it from the meaning.
    final produce = !fresh && (Store.i.words[v.id]?.box ?? 0) > 0;
    final reveal = fresh || _shown;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Bar(_at / _cards.length),
      const SizedBox(height: 14),
      Text(fresh ? 'New word' : (produce ? 'Say it in Japanese' : 'What does it mean?'),
          textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            child: Column(children: [
              if (!produce || reveal)
                Text(v.de, locale: Lang.ja.locale, textAlign: TextAlign.center, style: const TextStyle(fontSize: 46)),
              if (reveal) ...[
                if (v.kana != v.de) Text(v.kana, locale: Lang.ja.locale, style: TextStyle(color: C.accent, fontSize: 18)),
                if (Store.i.showRomaji)
                  Text(romaji(v.kana), style: const TextStyle(color: C.muted, fontStyle: FontStyle.italic)),
                IconButton(onPressed: () => Voice.i.say(v.spoken), icon: const Icon(Icons.volume_up), tooltip: 'Listen'),
              ],
              if (produce || reveal) ...[
                const SizedBox(height: 8),
                Text(v.en, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              ],
              if (reveal)
                for (final e in v.examples.take(1)) ...[
                  const SizedBox(height: 22),
                  CardBox(
                    onTap: () => Voice.i.say(e.de),
                    child: Column(children: [
                      Text(e.de, locale: Lang.ja.locale, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
                      ...readingLines(e.de),
                      const SizedBox(height: 4),
                      Text(e.en, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
                    ]),
                  ),
                ],
            ]),
          ),
        ),
      ),
      if (fresh)
        FilledButton(onPressed: () => _met(v), child: const Text('Got it'))
      else if (!_shown)
        FilledButton(
          onPressed: () {
            Voice.i.say(v.spoken);
            setState(() => _shown = true);
          },
          child: const Text('Show answer'),
        )
      else
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => _answer(v, false), child: const Text('Again'))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: () => _answer(v, true), child: const Text('I knew it'))),
        ]),
    ]);
  }

  Widget _finished() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('おつかれさま！', locale: Lang.ja.locale, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 10),
          Text(_cards.isEmpty ? 'Nothing is due. Come back tomorrow.' : 'Review done. Words come back just before you would forget them.',
              textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
          const SizedBox(height: 24),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ]),
      );
}
