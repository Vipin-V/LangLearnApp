import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brain.dart';
import '../data.dart';
import '../japanese.dart';
import '../lang.dart';
import '../models.dart';
import '../services.dart';
import '../ui.dart';

// ───────────────────────── Incoming call (ringing) ─────────────────────────

class IncomingCallScreen extends StatefulWidget {
  const IncomingCallScreen({super.key});
  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  Timer? _buzz;

  @override
  void initState() {
    super.initState();
    _buzz = Timer.periodic(const Duration(milliseconds: 1500), (_) => HapticFeedback.heavyImpact());
  }

  @override
  void dispose() {
    _buzz?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _stopRinging() {
    _buzz?.cancel();
    CallAlarm.i.schedule(); // dismisses the ringing notification and re-arms tomorrow's call
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [lang.ring, C.bg], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          ),
          child: Waves(child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 70),
              Text(tr('Eingehender Anruf', 'Incoming call'), style: const TextStyle(color: C.muted, letterSpacing: 1.2)),
              const SizedBox(height: 40),
              AnimatedBuilder(
                animation: _pulse,
                builder: (_, child) => Stack(alignment: Alignment.center, children: [
                  for (final d in [0.0, 0.5])
                    Opacity(
                      opacity: (1 - ((_pulse.value + d) % 1)).clamp(0, 1) * 0.5,
                      child: Container(
                        width: 120 + 100 * ((_pulse.value + d) % 1),
                        height: 120 + 100 * ((_pulse.value + d) % 1),
                        decoration: BoxDecoration(shape: BoxShape.circle, color: C.accent),
                      ),
                    ),
                  child!,
                ]),
                child: const CallerAvatar(60),
              ),
              const SizedBox(height: 36),
              Text(lang.caller, style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 6),
              Text('${tr('Dein Deutschtraining', 'Your Japanese practice')} · ${Store.i.level}', style: const TextStyle(color: C.muted)),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(48, 0, 48, 60),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _RoundButton(
                    color: C.red,
                    icon: Icons.call_end,
                    label: tr('Ablehnen', 'Decline'),
                    onTap: () {
                      _stopRinging();
                      Navigator.pop(context);
                    },
                  ),
                  _RoundButton(
                    color: C.green,
                    icon: Icons.call,
                    label: tr('Annehmen', 'Answer'),
                    onTap: () {
                      _stopRinging();
                      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const CallScreen()));
                    },
                  ),
                ]),
              ),
            ]),
          )),
        ),
      );
}

class _RoundButton extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  const _RoundButton({required this.color, required this.icon, required this.label, this.onTap, this.size = 72});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: size, height: size, child: Icon(icon, color: Colors.white, size: size * 0.42)),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(color: C.muted, fontSize: 12)),
      ]);
}

// ───────────────────────── The call ─────────────────────────

enum Phase { connecting, lena, thinking, yourTurn, listening, ended }

class _Line {
  final bool lena;
  final String de;
  String? en;
  final MatchResult? match;
  _Line({required this.lena, required this.de, this.en, this.match});
}

class _Answer {
  final String de;
  final double score;
  const _Answer(this.de, this.score);
}

class CallScreen extends StatefulWidget {
  const CallScreen({super.key});
  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final _rng = Random();
  final _lines = <_Line>[];
  final _scroll = ScrollController();
  final _enCtl = TextEditingController();
  final _deCtl = TextEditingController();
  final _start = DateTime.now();
  final _watch = Stopwatch()..start();
  Timer? _clock;

  Phase _phase = Phase.connecting;
  bool _paused = false, _ended = false, _interrupted = false;
  bool _showEn = Store.i.showEnglish;
  Completer<void>? _resume;
  Completer<_Answer>? _answer;
  String _currentLena = '';

  Scenario? _scenario;
  String _level = Store.i.level;
  String _hintEn = '', _modelDe = '', _modelEn = '', _tip = '';
  bool _showHint = false;
  bool _translating = false;
  String _heard = '';
  MatchResult? _result;
  int _tries = 0, _attempts = 0, _turnsDone = 0, _turnsTotal = 0;
  final _scores = <double>[];
  final _seenWords = <int>{}, _spokenWords = <int>{};
  bool _usedBrain = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _ended = true;
    Voice.i.stop();
    Voice.i.cancelListening();
    Brain.i.unload();
    super.dispose();
  }

  // ── flow helpers

  Future<void> _waitIfPaused() async {
    while (_paused && !_ended) {
      _resume ??= Completer<void>();
      await _resume!.future;
    }
  }

  /// Lena says a line (re-says it after a pause interrupted it).
  Future<void> _say(String de, {String? en}) async {
    if (_ended || de.trim().isEmpty) return;
    await _waitIfPaused();
    final line = _Line(lena: true, de: de, en: en);
    setState(() {
      _lines.add(line);
      _phase = Phase.lena;
      _currentLena = de;
    });
    _seenWords.addAll(Content.i.index.find(de));
    _scrollDown();
    line.en ??= Content.i.readingOf(de)?.en;
    if (line.en == null) Translator.i.toEnglish(de).then((t) => mounted ? setState(() => line.en = t) : null);
    while (!_ended) {
      await _waitIfPaused();
      if (_ended) return;
      _interrupted = false;
      await Voice.i.say(de);
      if (!_interrupted) break;
    }
  }

  Future<String?> _think(Future<String?> Function() f) async {
    if (!Brain.i.available) return null;
    setState(() => _phase = Phase.thinking);
    final r = await f();
    if (r != null) _usedBrain = true;
    await _waitIfPaused();
    return r;
  }

  Future<_Answer?> _awaitAnswer({String hintEn = '', String modelDe = '', String modelEn = '', String tip = ''}) async {
    if (_ended) return null;
    _answer = Completer<_Answer>();
    setState(() {
      _phase = Phase.yourTurn;
      _hintEn = hintEn;
      _modelDe = modelDe;
      _modelEn = modelEn;
      _tip = tip;
      _showHint = false;
      _enCtl.clear();
      _deCtl.clear();
      _heard = '';
      _result = null;
      _tries = 0;
    });
    _scrollDown();
    final a = await _answer!.future;
    if (_ended) return null;
    _scores.add(a.score);
    _turnsDone++;
    return a;
  }

  String _pick(List<String>? l, String fallback) => (l == null || l.isEmpty) ? fallback : l[_rng.nextInt(l.length)];

  // ── the script

  Future<void> _run() async {
    _scenario = Curriculum.pick();
    _level = _scenario?.level ?? Store.i.level;
    Brain.i.warmUp(); // load the offline model while Lena says hello
    final st = Content.i.smallTalk;
    final openers = st.openers[Store.i.level]?.isNotEmpty == true
        ? st.openers[Store.i.level]!
        : st.openers.values.firstOrNull ?? SmallTalk.fallback.openers['B1']!;
    final opener = openers[_rng.nextInt(openers.length)];
    final smallTalkRounds = _scenario == null ? 4 : 2;
    _turnsTotal = smallTalkRounds + (_scenario?.turns.length ?? 0);

    await Future.delayed(const Duration(milliseconds: 600));
    // 1) Small talk: "Wie war dein Tag?"
    var asked = opener.de;
    await _say(opener.de, en: opener.en);
    for (var r = 0; r < smallTalkRounds && !_ended; r++) {
      final a = await _awaitAnswer(
        hintEn: r == 0
            ? 'Tell ${lang.caller} how your day was: what you did, how you felt.'
            : 'Answer ${lang.caller}\'s question in one or two sentences.',
      );
      if (a == null) return;
      final last = r == smallTalkRounds - 1;
      final smart = await _think(() => Brain.i.chat(level: Store.i.level, asked: asked, answer: a.de, lastRound: last));
      final reply = smart ??
          (last
              ? '${_pick(st.reactions['positive'], 'Schön!')} ${_pick(st.reactions['bridge'], 'Lass uns jetzt zusammen etwas üben.')}'
              : '${_pick(st.reactions['neutral'], 'Verstehe.')} ${opener.followups.isEmpty ? _pick(st.reactions['ask'], 'Und was hast du heute Abend noch vor?') : opener.followups[r % opener.followups.length]}');
      await _say(reply);
      asked = reply;
    }

    // 2) Scenario role-play
    final sc = _scenario;
    if (sc != null && !_ended) {
      await _say(sc.introDe, en: sc.introEn.isEmpty ? null : sc.introEn);
      for (final t in sc.turns) {
        if (_ended) return;
        _seenWords.addAll(t.keywords.expand((k) => Content.i.index.find(k)));
        await _say(t.callerDe, en: t.callerEn);
        final a = await _awaitAnswer(hintEn: t.hintEn, modelDe: t.modelDe, modelEn: t.modelEn, tip: t.tip);
        if (a == null) return;
        final smart = await _think(() => Brain.i.react(
              level: sc.level,
              role: sc.roleEn.isNotEmpty ? sc.roleEn : sc.role,
              asked: t.callerDe,
              answer: a.de,
              freeSpeech: _enCtl.text.trim().isEmpty,
            ));
        await _say(smart ?? t.reactionDe);
      }
      await _say(sc.outroDe, en: sc.outroEn.isEmpty ? null : sc.outroEn);
    }

    // 3) Goodbye
    final bye = st.goodbyes[Store.i.level] ?? st.goodbyes.values.firstOrNull ?? SmallTalk.fallback.goodbyes['B1']!;
    await _say(_pick(bye, 'Tschüss, bis morgen um sieben!'));
    if (!_ended) _finish(completed: true);
  }

  // ── learner actions

  Future<void> _translate() async {
    final en = _enCtl.text.trim();
    if (en.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _translating = true);
    try {
      _deCtl.text = await Translator.i.fromEnglish(en);
    } catch (e) {
      _snack('${tr('Übersetzung nicht möglich', 'Translation failed')}: $e');
    }
    if (mounted) setState(() => _translating = false);
  }

  Future<void> _speak() async {
    if (_phase == Phase.listening) {
      await Voice.i.stopListening();
      return;
    }
    FocusScope.of(context).unfocus();
    if (!await Voice.i.ensureMic()) {
      _snack(tr('Mikrofon oder deutsche Spracherkennung nicht verfügbar.', 'Microphone or Japanese speech recognition is unavailable.'));
      return;
    }
    setState(() {
      _phase = Phase.listening;
      _heard = '';
      _result = null;
    });
    final heard = await Voice.i.listen(onPartial: (t) => mounted ? setState(() => _heard = t) : null);
    if (!mounted || _ended || _paused) return;
    _attempts++;
    _tries++;
    final target = _deCtl.text.trim();
    if (target.isEmpty) {
      // Free speech: any clearly recognised sentence counts.
      final ok = Verifier.heardEnough(heard);
      setState(() {
        _heard = heard;
        _phase = Phase.yourTurn;
      });
      if (ok) {
        _accept(heard, 1.0, null);
      } else {
        _snack(tr('Ich habe dich nicht verstanden. Noch einmal, bitte!', 'I didn\'t catch that. Once more, please!'));
      }
      return;
    }
    final r = Verifier.compare(target, heard, kana: Content.i.readingOf(target)?.kana);
    setState(() {
      _heard = heard;
      _result = r;
      _phase = Phase.yourTurn;
    });
    if (r.passed) {
      HapticFeedback.mediumImpact();
      _accept(target, r.score, r);
    }
  }

  void _accept(String de, double score, MatchResult? r) {
    _spokenWords.addAll(Content.i.index.find(de));
    final en = _enCtl.text.trim().isEmpty ? Content.i.readingOf(de)?.en : _enCtl.text.trim();
    setState(() => _lines.add(_Line(lena: false, de: de, en: en, match: r)));
    _scrollDown();
    _answer?.complete(_Answer(de, score));
  }

  void _skip() {
    final de = _deCtl.text.trim().isNotEmpty ? _deCtl.text.trim() : _modelDe;
    _accept(de.isEmpty ? '…' : de, _result?.score ?? 0, _result);
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    if (_paused) {
      _watch.stop();
      _interrupted = true;
      Voice.i.stop();
      if (_phase == Phase.listening) {
        Voice.i.cancelListening();
        _phase = Phase.yourTurn;
      }
    } else {
      _watch.start();
      _resume?.complete();
      _resume = null;
    }
  }

  Future<void> _hangUp() async {
    if (_ended) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.surface,
        title: Text(tr('Auflegen?', 'Hang up?')),
        content: Text(_turnsDone < _turnsTotal
            ? tr('Der Anruf ist noch nicht fertig. Dein Fortschritt bis hier wird gespeichert.', 'The call isn\'t finished yet. Your progress so far is saved.')
            : tr('Anruf beenden.', 'End the call.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Weiter telefonieren', 'Keep talking'))),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.red), onPressed: () => Navigator.pop(c, true), child: Text(tr('Auflegen', 'Hang up'))),
        ],
      ),
    );
    if (ok == true) _finish(completed: false);
  }

  Future<void> _finish({required bool completed}) async {
    if (_ended) return;
    _ended = true;
    _watch.stop();
    _resume?.complete();
    if (_answer != null && !_answer!.isCompleted) _answer!.complete(const _Answer('', 0));
    await Voice.i.stop();
    await Voice.i.cancelListening();
    final before = Store.i.learnedCount();
    Store.i.markSeen(_seenWords);
    Store.i.markSpoken(_spokenWords);
    final acc = _scores.isEmpty ? 0.0 : _scores.reduce((a, b) => a + b) / _scores.length;
    final rec = CallRecord(
      start: _start,
      seconds: _watch.elapsed.inSeconds,
      level: _level,
      scenarioId: _scenario?.id ?? 'smalltalk',
      scenarioTitle: _scenario?.titleDe ?? 'Smalltalk',
      category: _scenario?.category ?? 'smalltalk',
      turnsDone: _turnsDone,
      turnsTotal: _turnsTotal,
      attempts: _attempts,
      accuracy: acc,
      wordIds: {..._seenWords, ..._spokenWords}.toList(),
      completed: completed || (_turnsTotal > 0 && _turnsDone >= _turnsTotal),
    );
    if (_turnsDone > 0) Store.i.addCall(rec);
    if (!mounted) return;
    setState(() => _phase = Phase.ended);
    await showModalBottomSheet(
      context: context,
      backgroundColor: C.surface,
      isDismissible: false,
      builder: (_) => _Summary(rec: rec, newWords: Store.i.learnedCount() - before, usedBrain: _usedBrain),
    );
    if (mounted) Navigator.pop(context);
  }

  // ── notes

  Future<void> _addNote({String? quoteDe, String? quoteEn}) async {
    final wasPaused = _paused;
    if (!wasPaused) _togglePause();
    final ctl = TextEditingController();
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.surface,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(c).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Label(tr('Notiz · Anruf pausiert', 'Note · call paused')),
          if (quoteDe != null) ...[
            const SizedBox(height: 10),
            Text('„$quoteDe“', locale: lang.locale, style: const TextStyle(fontStyle: FontStyle.italic)),
            ...readingLines(quoteDe),
            if (quoteEn != null) Text(quoteEn, style: const TextStyle(color: C.muted, fontSize: 13)),
          ],
          const SizedBox(height: 12),
          TextField(controller: ctl, autofocus: true, minLines: 3, maxLines: 6, decoration: InputDecoration(hintText: tr('Was willst du dir merken?', 'What do you want to remember?'))),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: Text(tr('Speichern', 'Save'))),
          ),
        ]),
      ),
    );
    if (text != null && (text.trim().isNotEmpty || quoteDe != null)) {
      Store.i.addNote(Note(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        created: DateTime.now(),
        text: text.trim(),
        source: _scenario?.titleDe ?? 'Smalltalk',
        quoteDe: quoteDe,
        quoteEn: quoteEn,
      ));
      _snack(tr('Notiz gespeichert', 'Note saved'));
    }
    if (!wasPaused && _paused && mounted) _togglePause();
  }

  // ── speed

  void _speedSheet() => showModalBottomSheet(
        context: context,
        backgroundColor: C.surface,
        builder: (c) => StatefulBuilder(
          builder: (c, set) => Padding(
            padding: const EdgeInsets.all(22),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Label(tr('Sprechtempo', 'Speaking speed')),
                const Spacer(),
                Text('${Store.i.speed.toStringAsFixed(2)}×', style: TextStyle(fontWeight: FontWeight.w700, color: C.accent)),
              ]),
              Slider(
                value: Store.i.speed,
                min: 0.5,
                max: 1.5,
                divisions: 20,
                onChanged: (v) => set(() => Store.i.update(() => Store.i.speed = v)),
              ),
              Wrap(spacing: 8, children: [
                for (final v in [0.6, 0.8, 1.0, 1.2])
                  ChoiceChip(
                    label: Text('$v×'),
                    selected: (Store.i.speed - v).abs() < 0.01,
                    onSelected: (_) => set(() => Store.i.update(() => Store.i.speed = v)),
                  ),
              ]),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.replay),
                label: Text(tr('Letzten Satz wiederholen', 'Repeat last line')),
                onPressed: _currentLena.isEmpty ? null : () => Voice.i.say(_currentLena),
              ),
            ]),
          ),
        ),
      ).then((_) => setState(() {}));

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  void _scrollDown() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent + 200, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      });

  // ── UI

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _ended,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _hangUp();
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(children: [
              _header(),
              Expanded(
                // The answer panel may take all the room between header and call buttons; it scrolls
                // only when even that is too little (small phone with the keyboard open).
                child: LayoutBuilder(
                  builder: (context, room) => Column(children: [
                    Expanded(
                      child: Stack(children: [
                        ListView(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          children: [
                            for (final l in _lines) _bubble(l),
                            if (_phase == Phase.thinking) _typing(),
                          ],
                        ),
                        if (_paused) _pausedOverlay(),
                      ]),
                    ),
                    if (!_paused && (_phase == Phase.yourTurn || _phase == Phase.listening))
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: room.maxHeight),
                        child: SingleChildScrollView(child: _composer()),
                      ),
                  ]),
                ),
              ),
              _controls(),
            ]),
          ),
        ),
      );

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Row(children: [
          ValueListenableBuilder(
            valueListenable: Voice.i.speaking,
            builder: (_, speaking, _) => AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: speaking ? C.accent : Colors.transparent, width: 2)),
              child: const CallerAvatar(21),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_scenario == null ? lang.caller : '${lang.caller} · ${lang == Lang.ja ? _scenario!.titleEn : _scenario!.titleDe}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(
                '${fmtDuration(_watch.elapsed.inSeconds)} · ${_paused ? tr('pausiert', 'paused') : _phaseLabel()}${Brain.i.available ? tr(' · KI offline', ' · offline AI') : ''}',
                style: const TextStyle(color: C.muted, fontSize: 12.5),
              ),
            ]),
          ),
          if (lang == Lang.ja) ...[
            FilterChip(
              label: const Text('romaji', style: TextStyle(fontSize: 11)),
              visualDensity: VisualDensity.compact,
              showCheckmark: false,
              selected: Store.i.showRomaji,
              onSelected: (v) => setState(() => Store.i.update(() => Store.i.showRomaji = v)),
            ),
            const SizedBox(width: 8),
          ],
          LevelChip(_level, small: true),
        ]),
      );

  String _phaseLabel() => switch (_phase) {
        Phase.connecting => tr('verbinde…', 'connecting…'),
        Phase.lena => tr('Lena spricht', 'Yuki is speaking'),
        Phase.thinking => tr('Lena denkt nach…', 'Yuki is thinking…'),
        Phase.yourTurn => tr('Du bist dran', 'Your turn'),
        Phase.listening => tr('Ich höre zu…', 'Listening…'),
        Phase.ended => tr('beendet', 'ended'),
      };

  Widget _bubble(_Line l) {
    final align = l.lena ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    final color = l.lena ? C.surface2 : C.blue.withValues(alpha: 0.18);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: align, children: [
        GestureDetector(
          onTap: () => Voice.i.say(l.de),
          onLongPress: () => _addNote(quoteDe: l.de, quoteEn: l.en),
          child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(l.lena ? 4 : 18),
                bottomRight: Radius.circular(l.lena ? 18 : 4),
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.de, locale: lang.locale, style: TextStyle(fontSize: lang == Lang.ja ? 19 : 16, height: 1.35)),
              ...readingLines(l.de),
              if (_showEn && l.en != null && l.en!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(l.en!, style: const TextStyle(color: C.muted, fontSize: 13)),
              ],
              if (l.match != null) ...[
                const SizedBox(height: 4),
                Text('${tr('Aussprache', 'Pronunciation')} ${(l.match!.score * 100).round()} %',
                    style: TextStyle(color: l.match!.passed ? C.green : C.accent, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _typing() => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: C.accent)),
          const SizedBox(width: 10),
          Text(_phaseLabel(), style: const TextStyle(color: C.muted)),
        ]),
      );

  Widget _pausedOverlay() => Positioned.fill(
        child: Container(
          color: C.bg.withValues(alpha: 0.88),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.pause_circle_outline, size: 64, color: C.accent),
            const SizedBox(height: 10),
            Text(tr('Anruf pausiert', 'Call paused'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(tr('Lass dir Zeit. Mach dir Notizen.', 'Take your time. Make some notes.'), style: const TextStyle(color: C.muted)),
            const SizedBox(height: 20),
            Row(mainAxisSize: MainAxisSize.min, children: [
              OutlinedButton.icon(onPressed: () => _addNote(), icon: const Icon(Icons.edit_note), label: Text(tr('Notiz', 'Note'))),
              const SizedBox(width: 12),
              FilledButton.icon(onPressed: _togglePause, icon: const Icon(Icons.play_arrow), label: Text(tr('Fortsetzen', 'Resume'))),
            ]),
          ]),
        ),
      );

  Widget _composer() {
    final listening = _phase == Phase.listening;
    final r = _result;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: const BoxDecoration(color: C.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_hintEn.isNotEmpty || _modelDe.isNotEmpty)
          InkWell(
            onTap: () => setState(() => _showHint = !_showHint),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.lightbulb_outline, size: 16, color: C.accent),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_hintEn.isEmpty ? tr('Hilfe anzeigen', 'Show help') : _hintEn, style: const TextStyle(color: C.muted, fontSize: 13))),
                  if (_modelDe.isNotEmpty) Icon(_showHint ? Icons.expand_less : Icons.expand_more, size: 18, color: C.muted),
                ]),
                if (_showHint && _modelDe.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${tr('Beispiel', 'Example')}: $_modelDe', locale: lang.locale, style: TextStyle(fontSize: lang == Lang.ja ? 16 : 14)),
                        ...readingLines(_modelDe),
                        if (_modelEn.isNotEmpty) Text(_modelEn, style: const TextStyle(color: C.muted, fontSize: 12)),
                        if (_tip.isNotEmpty) Text('💡 $_tip', style: TextStyle(color: C.accent, fontSize: 12)),
                      ]),
                    ),
                    IconButton(icon: const Icon(Icons.volume_up, size: 20), onPressed: () => Voice.i.say(_modelDe)),
                    IconButton(
                      icon: const Icon(Icons.north_west, size: 20),
                      tooltip: tr('Übernehmen', 'Use this'),
                      onPressed: () => setState(() => _deCtl.text = _modelDe),
                    ),
                  ]),
                ],
              ]),
            ),
          ),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _enCtl,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _translate(),
              decoration: InputDecoration(hintText: tr('Auf Englisch tippen…', 'Type in English…'), isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            onPressed: _translating ? null : _translate,
            icon: _translating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.translate),
          ),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: _deCtl,
          minLines: 1,
          maxLines: 3,
          onChanged: (_) => setState(() => _result = null),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: tr('Deutscher Satz (oder direkt frei sprechen)', 'Japanese sentence (or just speak)'),
            isDense: true,
            suffixIcon: _deCtl.text.isEmpty ? null : IconButton(icon: const Icon(Icons.volume_up, size: 20), onPressed: () => Voice.i.say(_deCtl.text)),
          ),
        ),
        if (listening || _heard.isNotEmpty || r != null) ...[
          const SizedBox(height: 8),
          if (r != null)
            // Japanese written form is scored per character, so those sit flush.
            Wrap(spacing: isJapanese(_deCtl.text) && r.targetWords.join() == _deCtl.text.trim() ? 0 : 5, runSpacing: 2, children: [
              for (var k = 0; k < r.targetWords.length; k++)
                Text(r.targetWords[k], locale: lang.locale, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: r.targetHits[k] ? C.green : C.red)),
            ]),
          Text(
            listening ? (_heard.isEmpty ? tr('Sprich jetzt…', 'Speak now…') : _heard) : '${tr('Gehört', 'Heard')}: ${_heard.isEmpty ? '—' : _heard}',
            locale: lang.locale,
            style: const TextStyle(color: C.muted, fontSize: 13, fontStyle: FontStyle.italic),
          ),
          if (r != null && !r.passed)
            Text('${(r.score * 100).round()} %: ${tr('rot markierte Wörter noch einmal deutlich sagen.', 'say the parts marked red again, clearly.')}',
                style: TextStyle(color: C.accent, fontSize: 12.5)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          if (_tries >= 2)
            TextButton(onPressed: _skip, child: Text(tr('Weiter', 'Skip'), style: const TextStyle(color: C.muted)))
          else
            const SizedBox(width: 64),
          const Spacer(),
          GestureDetector(
            onTap: _speak,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              decoration: BoxDecoration(color: listening ? C.red : C.accent, borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(listening ? Icons.stop : Icons.mic, color: C.bg),
                const SizedBox(width: 8),
                Text(listening ? tr('Fertig', 'Done') : (_deCtl.text.isEmpty ? tr('Frei sprechen', 'Speak freely') : tr('Laut sagen', 'Say it aloud')),
                    style: const TextStyle(color: C.bg, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          const Spacer(),
          const SizedBox(width: 64),
        ]),
      ]),
    );
  }

  Widget _controls() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _Ctl(icon: Icons.speed, label: '${Store.i.speed.toStringAsFixed(1)}×', onTap: _speedSheet),
          _Ctl(icon: _paused ? Icons.play_arrow : Icons.pause, label: _paused ? tr('Weiter', 'Resume') : 'Pause', onTap: _ended ? null : _togglePause, active: _paused),
          _Ctl(icon: Icons.subtitles_outlined, label: tr('Englisch', 'English'), active: _showEn, onTap: () => setState(() => _showEn = !_showEn)),
          _Ctl(icon: Icons.edit_note, label: tr('Notiz', 'Note'), onTap: _ended ? null : () => _addNote()),
          _RoundButton(color: C.red, icon: Icons.call_end, label: tr('Auflegen', 'Hang up'), size: 54, onTap: _ended ? null : _hangUp),
        ]),
      );
}

class _Ctl extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  const _Ctl({required this.icon, required this.label, this.onTap, this.active = false});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Material(
          color: active ? C.accent.withValues(alpha: 0.25) : C.surface2,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 54, height: 54, child: Icon(icon, color: active ? C.accent : C.text)),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(color: C.muted, fontSize: 12)),
      ]);
}

class _Summary extends StatelessWidget {
  final CallRecord rec;
  final int newWords;
  final bool usedBrain;
  const _Summary({required this.rec, required this.newWords, required this.usedBrain});
  @override
  Widget build(BuildContext context) {
    final p = Curriculum.progress(Store.i.level);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(rec.completed ? tr('Toll gemacht! 🎉', 'よくできました！🎉') : tr('Anruf beendet', 'Call ended'), style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(rec.scenarioTitle, style: const TextStyle(color: C.muted)),
        const SizedBox(height: 18),
        Row(children: [
          _kv(tr('Dauer', 'Time'), fmtDuration(rec.seconds)),
          _kv(tr('Antworten', 'Answers'), '${rec.turnsDone}/${rec.turnsTotal}'),
          _kv(tr('Aussprache', 'Speech'), '${(rec.accuracy * 100).round()} %'),
          _kv(tr('Neue Wörter', 'New words'), '$newWords'),
        ]),
        const SizedBox(height: 18),
        Text('${tr('Niveau', 'Level')} ${Store.i.level}: ${(p.mastery * 100).round()} %', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Bar(p.mastery, color: C.levelColors[Store.i.level]!),
        if (usedBrain) ...[
          const SizedBox(height: 10),
          Text(tr('Lena hat mit dem Offline-KI-Modell auf deine Antworten reagiert.', 'Yuki reacted to your answers with the offline AI model.'),
              style: const TextStyle(color: C.muted, fontSize: 12)),
        ],
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Fertig', 'Done')))),
      ]),
    );
  }

  Widget _kv(String k, String v) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          Text(k, style: const TextStyle(color: C.muted, fontSize: 11.5)),
        ]),
      );
}
