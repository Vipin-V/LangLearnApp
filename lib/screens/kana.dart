import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../japanese.dart';
import '../lang.dart';
import '../services.dart';
import '../ui.dart';

/// Hiragana and katakana charts with a short quiz.
class KanaScreen extends StatefulWidget {
  const KanaScreen({super.key});
  @override
  State<KanaScreen> createState() => _KanaScreenState();
}

class _KanaScreenState extends State<KanaScreen> {
  bool _katakana = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.i,
        builder: (context, _) {
          final chars = kanaChars(katakana: _katakana);
          return Scaffold(
            appBar: AppBar(title: const Text('Kana')),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('ひらがな')),
                  ButtonSegment(value: true, label: Text('カタカナ')),
                ],
                selected: {_katakana},
                onSelectionChanged: (v) => setState(() => _katakana = v.first),
              ),
              const SizedBox(height: 10),
              Text('${Store.i.kanaLearned(chars)} of ${chars.length} learned · tap a kana to hear it',
                  textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13)),
              const SizedBox(height: 12),
              for (final row in kanaRows(katakana: _katakana))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    for (var i = 0; i < row.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: row[i] == ' ' ? const SizedBox() : _KanaTile(row[i]),
                        ),
                      ),
                  ]),
                ),
            ]),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  icon: const Icon(Icons.bolt),
                  label: Text('Quiz: 10 ${_katakana ? 'katakana' : 'hiragana'} questions'),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => KanaQuiz(katakana: _katakana))),
                ),
              ),
            ),
          );
        },
      );
}

class _KanaTile extends StatelessWidget {
  final String kana;
  const _KanaTile(this.kana);
  @override
  Widget build(BuildContext context) {
    final score = min(Store.i.kana[kana] ?? 0, Store.kanaGoal);
    final learned = score == Store.kanaGoal;
    final sound = kana == 'を' || kana == 'ヲ' ? 'wo' : kanaSound(kana);
    return Material(
      color: learned ? C.accent.withValues(alpha: 0.22) : C.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Voice.i.say(kana),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(kana, locale: Lang.ja.locale, style: const TextStyle(fontSize: 22)),
            Text(sound, style: const TextStyle(color: C.muted, fontSize: 11)),
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < Store.kanaGoal; i++)
                Container(
                  width: 4,
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i < score ? C.accent : C.line),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class KanaQuiz extends StatefulWidget {
  final bool katakana;
  const KanaQuiz({super.key, required this.katakana});
  @override
  State<KanaQuiz> createState() => _KanaQuizState();
}

class _KanaQuizState extends State<KanaQuiz> {
  final _rng = Random();
  late final List<String> _all = kanaChars(katakana: widget.katakana);
  late final List<String> _questions = _pickQuestions();
  late List<String> _options = _optionsFor(_questions.first);
  int _at = 0, _right = 0;
  String? _chosen;

  /// The next unlearned kana in chart order, topped up with review once few are left.
  List<String> _pickQuestions() {
    bool learned(String k) => (Store.i.kana[k] ?? 0) >= Store.kanaGoal;
    final open = _all.where((k) => !learned(k)).take(10).toList();
    final review = _all.where(learned).toList()..shuffle(_rng);
    return [...open, ...review.take(10 - open.length)]..shuffle(_rng);
  }

  List<String> _optionsFor(String kana) {
    final answer = kanaSound(kana);
    final others = {for (final k in _all) kanaSound(k)}.where((s) => s != answer).toList()..shuffle(_rng);
    return [answer, ...others.take(3)]..shuffle(_rng);
  }

  Future<void> _choose(String sound) async {
    if (_chosen != null) return;
    final kana = _questions[_at];
    final right = sound == kanaSound(kana);
    setState(() => _chosen = sound);
    Voice.i.say(kana);
    if (right) {
      HapticFeedback.lightImpact();
      _right++;
      Store.i.update(() => Store.i.kana[kana] = (Store.i.kana[kana] ?? 0) + 1);
    }
    await Future.delayed(Duration(milliseconds: right ? 700 : 1500));
    if (!mounted) return;
    setState(() {
      _at++;
      _chosen = null;
      if (_at < _questions.length) _options = _optionsFor(_questions[_at]);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.katakana ? 'Katakana quiz' : 'Hiragana quiz')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: _at >= _questions.length ? _result() : _question(),
          ),
        ),
      );

  Widget _question() {
    final kana = _questions[_at];
    final answer = kanaSound(kana);
    return Column(children: [
      Bar(_at / _questions.length),
      Expanded(
        child: Center(
          child: Container(
            width: 220,
            height: 220,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(40),
              gradient: LinearGradient(colors: [lang.hero, lang.heroEnd], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: Waves(child: Center(child: Text(kana, locale: lang.locale, style: const TextStyle(fontSize: 104)))),
          ),
        ),
      ),
      for (var row = 0; row < 2; row++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            for (final o in _options.skip(row * 2).take(2))
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: CardBox(
                    color: _chosen == null
                        ? C.surface2
                        : o == answer
                            ? C.green.withValues(alpha: 0.35)
                            : o == _chosen
                                ? C.red.withValues(alpha: 0.35)
                                : C.surface2,
                    onTap: () => _choose(o),
                    child: Center(child: Text(o, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600))),
                  ),
                ),
              ),
          ]),
        ),
    ]);
  }

  Widget _result() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(_right >= 8 ? 'すごい！' : 'がんばって！', locale: lang.locale, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 10),
        Text('$_right of ${_questions.length} correct', style: const TextStyle(color: C.muted, fontSize: 16)),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => KanaQuiz(katakana: widget.katakana))),
          child: const Text('Another round'),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back to chart')),
      ]);
}
