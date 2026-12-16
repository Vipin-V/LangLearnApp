import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../lang.dart';
import '../models.dart';
import '../services.dart';
import '../ui.dart';
import 'call.dart';
import 'settings.dart';
import 'study.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  late final Timer _tick;
  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    final i = h < 11 ? 0 : (h < 17 ? 1 : 2);
    return lang == Lang.ja ? const ['おはよう', 'こんにちは', 'こんばんは'][i] : const ['Guten Morgen', 'Guten Tag', 'Guten Abend'][i];
  }

  void _pickLanguage() => showModalBottomSheet(
        context: context,
        backgroundColor: C.surface,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Label(tr('Was lernst du?', 'What are you learning?')),
              const SizedBox(height: 12),
              for (final l in Lang.all)
                _LanguageCard(l, onTap: () {
                  Navigator.pop(c);
                  if (l != lang) switchLanguage(l);
                }),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.i,
        builder: (context, _) {
          final s = Store.i;
          final p = Curriculum.progress(s.level);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(children: [
                ActionChip(
                  avatar: Text(lang.flag, style: const TextStyle(fontSize: 16)),
                  label: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(lang.name, locale: lang.locale, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(width: 4),
                    const Icon(Icons.expand_more, size: 18, color: C.muted),
                  ]),
                  backgroundColor: C.surface,
                  side: BorderSide(color: C.accent.withValues(alpha: 0.4)),
                  shape: const StadiumBorder(),
                  onPressed: _pickLanguage,
                ),
                const Spacer(),
                IconButton(
                  tooltip: tr('Einstellungen', 'Settings'),
                  icon: const Icon(Icons.tune, color: C.muted),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ]),
              const SizedBox(height: 10),
              Text(_greeting(), locale: lang.locale, style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 4),
              Text(
                  tr('Dein Abendanruf auf Deutsch – jeden Tag ein Stück näher an C1.',
                      'Your evening call in Japanese, a little closer to N4 every day.'),
                  style: const TextStyle(color: C.muted)),
              const SizedBox(height: 20),
              _NextCallCard(),
              const SizedBox(height: 14),
              if (lang == Lang.ja) ...[const StudyCard(), const SizedBox(height: 14)],
              Row(children: [
                Expanded(child: _Stat(icon: Icons.local_fire_department, color: C.accent, value: '${s.streak}', label: tr('Tage in Folge', 'Day streak'))),
                const SizedBox(width: 10),
                Expanded(child: _Stat(icon: Icons.call, color: C.green, value: '${s.calls.where((c) => c.completed).length}', label: tr('Anrufe', 'Calls'))),
                const SizedBox(width: 10),
                Expanded(child: _Stat(icon: Icons.translate, color: C.blue, value: '${s.learnedCount()}', label: tr('Wörter gelernt', 'Words learned'))),
              ]),
              const SizedBox(height: 14),
              CardBox(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Label(tr('Dein Weg', 'Your path')),
                    const Spacer(),
                    LevelChip(s.level),
                  ]),
                  const SizedBox(height: 14),
                  _Journey(),
                  const SizedBox(height: 16),
                  Text('${tr('Niveau', 'Level')} ${s.level}: ${(p.mastery * 100).round()} % ${tr('gemeistert', 'mastered')}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Bar(p.mastery, color: C.levelColors[s.level]!),
                  const SizedBox(height: 8),
                  Text(
                    p.ready
                        ? tr('Bereit für ${Curriculum.nextLevel(s.level) ?? 'mehr'}! Steig im Fortschritt-Tab auf.',
                            'Ready for ${Curriculum.nextLevel(s.level) ?? 'more'}! Move up in the Progress tab.')
                        : tr('Noch ${(p.callsTarget - p.callsDone).clamp(0, 999)} Anrufe · ${(p.wordsTarget - p.wordsLearned).clamp(0, 9999)} Wörter bis zum nächsten Niveau',
                            '${(p.callsTarget - p.callsDone).clamp(0, 999)} calls · ${(p.wordsTarget - p.wordsLearned).clamp(0, 9999)} words to the next level'),
                    style: const TextStyle(color: C.muted, fontSize: 13),
                  ),
                ]),
              ),
              if (s.calls.isNotEmpty) ...[
                const SizedBox(height: 22),
                Label(tr('Letzte Anrufe', 'Recent calls')),
                const SizedBox(height: 10),
                for (final c in s.calls.reversed.take(4)) _CallRow(c),
              ],
            ],
          );
        },
      );
}

class _NextCallCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, s.callHour, s.callMinute);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    final diff = next.difference(now);
    final hh = '${s.callHour.toString().padLeft(2, '0')}:${s.callMinute.toString().padLeft(2, '0')}';
    final line = !s.dailyCall
        ? tr('Täglicher Anruf ist ausgeschaltet', 'The daily call is off')
        : s.calledToday
            ? tr('Heute schon telefoniert ✓  Nächster Anruf morgen um $hh', 'Done for today ✓  Next call tomorrow at $hh')
            : tr('Lena ruft in ${diff.inHours} Std. ${diff.inMinutes % 60} Min. an ($hh)',
                'Yuki calls in ${diff.inHours} h ${diff.inMinutes % 60} min ($hh)');
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(colors: [lang.hero, lang.heroEnd], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Waves(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const CallerAvatar(24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${lang.caller} ${tr('aus', 'from')} ${lang.city}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(line, style: const TextStyle(color: C.muted, fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: C.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            icon: const Icon(Icons.call),
            label: Text(tr('Jetzt anrufen', 'Call now'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            onPressed: () => Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const CallScreen())),
          ),
        ),
      ]))),
    );
  }
}

class _Journey extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final levels = lang.levels;
    final cur = levels.indexOf(Store.i.level);
    return Row(children: [
      for (var i = 0; i < levels.length; i++) ...[
        Column(children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= cur ? C.levelColors[levels[i]] : C.surface2,
            ),
            child: i < cur
                ? const Icon(Icons.check, size: 20, color: C.bg)
                : Text(levels[i], style: TextStyle(fontWeight: FontWeight.w700, color: i == cur ? C.bg : C.muted)),
          ),
        ]),
        if (i < levels.length - 1)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Bar(i < cur ? 1 : (i == cur ? Curriculum.progress(levels[i]).mastery : 0),
                  color: C.levelColors[levels[i]]!, height: 4),
            ),
          ),
      ],
    ]);
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value, label;
  const _Stat({required this.icon, required this.color, required this.value, required this.label});
  @override
  Widget build(BuildContext context) => CardBox(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          Text(label, style: const TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );
}

class _CallRow extends StatelessWidget {
  final CallRecord c;
  const _CallRow(this.c);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: CardBox(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Icon(c.completed ? Icons.call_received : Icons.call_missed, color: c.completed ? C.green : C.red, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.scenarioTitle, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${tr('${c.start.day}.${c.start.month}.', '${c.start.day}/${c.start.month}')} · ${fmtDuration(c.seconds)} · ${c.turnsDone}/${c.turnsTotal} ${tr('Antworten', 'answers')}',
                    style: const TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ),
            LevelChip(c.level, small: true),
            const SizedBox(width: 8),
            Text('${(c.accuracy * 100).round()} %', style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

class _LanguageCard extends StatelessWidget {
  final Lang l;
  final VoidCallback onTap;
  const _LanguageCard(this.l, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    final active = l == lang;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(colors: [l.hero, l.heroEnd], begin: Alignment.topLeft, end: Alignment.bottomRight),
              border: Border.all(color: active ? l.accent : Colors.transparent, width: 1.5),
            ),
            child: Row(children: [
              Text(l.flag, style: const TextStyle(fontSize: 30)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.name, locale: l.locale, style: Theme.of(context).textTheme.titleLarge),
                  Text('${l.caller} · ${l.city} · ${Store.i.levelOf(l)}', style: const TextStyle(color: C.muted, fontSize: 13)),
                ]),
              ),
              if (active) Icon(Icons.check_circle, color: l.accent),
            ]),
          ),
        ),
      ),
    );
  }
}
