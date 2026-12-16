import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../brain.dart';
import '../data.dart';
import '../lang.dart';
import '../services.dart';
import '../ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _token = TextEditingController(text: Brain.i.hfToken);
  String _pick = Brain.i.installedId ?? brainModels.first.id;

  @override
  void initState() {
    super.initState();
    Translator.i.ready();
  }

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _time() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: Store.i.callHour, minute: Store.i.callMinute));
    if (t == null) return;
    Store.i.update(() {
      Store.i.callHour = t.hour;
      Store.i.callMinute = t.minute;
    });
    await CallAlarm.i.schedule();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Einstellungen', 'Settings')), backgroundColor: C.bg),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        // ── Daily call
        _Head(tr('Täglicher Anruf', 'Daily call')),
        CardBox(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            SwitchListTile(
              title: Text(tr('Lena ruft täglich an', 'Yuki calls every day')),
              value: s.dailyCall,
              onChanged: (v) async {
                s.update(() => s.dailyCall = v);
                await CallAlarm.i.schedule();
                setState(() {});
              },
            ),
            ListTile(
              title: Text(tr('Uhrzeit', 'Time')),
              trailing: Text('${s.callHour.toString().padLeft(2, '0')}:${s.callMinute.toString().padLeft(2, '0')}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: C.accent)),
              onTap: _time,
            ),
            ListTile(
              title: Text(tr('Test-Anruf in 10 Sekunden', 'Test call in 10 seconds')),
              subtitle: Text(tr('Sperre das Handy, um den Klingelbildschirm zu sehen.', 'Lock the phone to see the ringing screen.')),
              trailing: const Icon(Icons.ring_volume),
              onTap: () async {
                await CallAlarm.i.testRing();
                _snack(tr('Lena ruft in 10 Sekunden an…', 'Yuki will call in 10 seconds…'));
              },
            ),
            ListTile(
              title: Text(tr('Berechtigungen prüfen', 'Check permissions')),
              subtitle: Text(tr('Benachrichtigungen, exakte Wecker, Vollbild-Anruf, Mikrofon', 'Notifications, exact alarms, full-screen call, microphone')),
              trailing: const Icon(Icons.verified_user_outlined),
              onTap: () async {
                await CallAlarm.i.requestPermissions();
                await Permission.microphone.request();
                await CallAlarm.i.schedule();
                _snack(tr('Erledigt. Fehlende Rechte bitte in den Systemeinstellungen erlauben.', 'Done. Allow any missing permissions in system settings.'));
              },
            ),
          ]),
        ),
        // ── Voice
        _Head(tr('Stimme & Tempo', 'Voice & speed')),
        CardBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(tr('Sprechtempo', 'Speaking speed')),
              const Spacer(),
              Text('${s.speed.toStringAsFixed(2)}×', style: TextStyle(color: C.accent, fontWeight: FontWeight.w700)),
            ]),
            Slider(value: s.speed, min: 0.5, max: 1.5, divisions: 20, onChanged: (v) => setState(() => s.update(() => s.speed = v))),
            if (Voice.i.voices.isNotEmpty) ...[
              const SizedBox(height: 4),
              DropdownButtonFormField<String>(
                initialValue: Voice.i.voices.any((v) => v['name'] == s.voiceName) ? s.voiceName : null,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('Deutsche Stimme', 'Japanese voice'), isDense: true),
                items: [
                  for (final v in Voice.i.voices)
                    DropdownMenuItem(value: v['name'], child: Text('${v['name']}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) async {
                  s.update(() => s.voiceName = v);
                  await Voice.i.applyVoice();
                },
              ),
            ] else
              Text(
                  Platform.isIOS
                      ? tr('Keine deutsche Stimme gefunden: Lade sie unter Einstellungen → Bedienungshilfen → Gesprochene Inhalte → Stimmen.',
                          'No Japanese voice found: download one under Settings → Accessibility → Spoken Content → Voices.')
                      : tr('Keine deutsche Stimme gefunden: Installiere in den Android-Einstellungen unter „Sprachausgabe“ Deutsch.',
                          'No Japanese voice found: install Japanese under “Text-to-speech” in Android settings.'),
                  style: TextStyle(color: C.accent, fontSize: 13)),
            const SizedBox(height: 8),
            Row(children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: Text(tr('Probe hören', 'Hear a sample')),
                onPressed: () => Voice.i.say(tr('Hallo, ich bin Lena. Wie war dein Tag heute?', 'こんにちは、ゆきです。今日はどうでしたか。')),
              ),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Englische Untertitel standardmäßig', 'English subtitles by default')),
              value: s.showEnglish,
              onChanged: (v) => setState(() => s.update(() => s.showEnglish = v)),
            ),
            if (lang == Lang.ja)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show romaji under Japanese'),
                value: s.showRomaji,
                onChanged: (v) => setState(() => s.update(() => s.showRomaji = v)),
              ),
          ]),
        ),
        // ── Offline translation
        _Head(tr('Offline-Übersetzung (Englisch → Deutsch)', 'Offline translation (English → Japanese)')),
        CardBox(
          child: ValueListenableBuilder(
            valueListenable: Translator.i.status,
            builder: (_, st, _) => Row(children: [
              Icon(st == 'ready' ? Icons.check_circle : Icons.download, color: st == 'ready' ? C.green : C.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(switch (st) {
                  'ready' => tr('Sprachpaket installiert (~30 MB)', 'Language pack installed (~30 MB)'),
                  'downloading' => tr('Wird heruntergeladen…', 'Downloading…'),
                  'error' => tr('Download fehlgeschlagen', 'Download failed'),
                  _ => tr('Sprachpaket fehlt (~30 MB, einmalig)', 'Language pack missing (~30 MB, once)'),
                }),
              ),
              if (st != 'ready')
                st == 'downloading'
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : FilledButton(onPressed: () => Translator.i.download(), child: Text(tr('Laden', 'Get'))),
            ]),
          ),
        ),
        // ── Offline AI
        _Head(tr('Lenas Gehirn: Offline-KI', 'Yuki\'s brain: offline AI')),
        _brainCard(),
        const SizedBox(height: 24),
        Center(child: Text('Anruf · ${Content.i.vocab.length} ${tr('Wörter', 'words')} · ${Content.i.scenarios.length} ${tr('Szenarien', 'scenarios')}', style: const TextStyle(color: C.muted, fontSize: 12))),
      ]),
    );
  }

  Widget _brainCard() => ValueListenableBuilder(
        valueListenable: Brain.i.state,
        builder: (_, st, _) {
          final installed = Brain.i.current;
          final pick = brainModels.firstWhere((m) => m.id == _pick);
          return CardBox(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                tr(
                    'Ein kleines Sprachmodell läuft komplett auf dem Handy: Lena reagiert dann frei auf das, was du sagst, ohne Internet. '
                        'Ohne Modell antwortet sie mit vorbereiteten Sätzen.',
                    'A small language model runs entirely on the phone, so Yuki can react freely to what you say, without internet. '
                        'Without a model she uses prepared lines.'),
                style: const TextStyle(color: C.muted, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              if (installed != null) ...[
                Row(children: [
                  const Icon(Icons.memory, color: C.green),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${installed.name} · ${installed.size}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  TextButton(
                    onPressed: st == 'downloading' ? null : () async => {await Brain.i.remove(), setState(() {})},
                    child: Text(tr('Entfernen', 'Remove'), style: const TextStyle(color: C.red)),
                  ),
                ]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('KI-Antworten verwenden', 'Use AI replies')),
                  value: Brain.i.enabled,
                  onChanged: (v) async {
                    Brain.i.enabled = v;
                    await Brain.i.savePrefs();
                    setState(() {});
                  },
                ),
              ] else ...[
                RadioGroup<String>(
                  groupValue: _pick,
                  onChanged: (v) => setState(() => _pick = v ?? _pick),
                  child: Column(children: [
                    for (final m in brainModels)
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: m.id,
                        title: Text('${m.name} · ${m.size}'),
                        subtitle: Text(tr(m.blurb, m.blurbEn), style: const TextStyle(fontSize: 12)),
                      ),
                  ]),
                ),
                if (pick.needsToken) ...[
                  TextField(
                    controller: _token,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: tr('Hugging Face Token (für Gemma nötig)', 'Hugging Face token (needed for Gemma)'),
                      helperText: tr('huggingface.co → Settings → Access Tokens; Gemma-Lizenz vorher akzeptieren',
                          'huggingface.co → Settings → Access Tokens; accept the Gemma licence first'),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (st == 'downloading')
                  ValueListenableBuilder(
                    valueListenable: Brain.i.progress,
                    builder: (_, p, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${tr('Lade herunter', 'Downloading')}… $p %  (${tr('WLAN empfohlen', 'Wi-Fi recommended')})', style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 6),
                      Bar(p / 100, height: 6),
                    ]),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.download),
                      label: Text(tr('${pick.name} herunterladen (${pick.size})', 'Download ${pick.name} (${pick.size})')),
                      onPressed: () async {
                        if (pick.needsToken && _token.text.trim().isEmpty) {
                          _snack(tr('Bitte zuerst einen Hugging Face Token eingeben.', 'Please enter a Hugging Face token first.'));
                          return;
                        }
                        Brain.i.hfToken = _token.text.trim();
                        await Brain.i.savePrefs();
                        final ok = await Brain.i.install(pick);
                        if (mounted) {
                          setState(() {});
                          _snack(ok
                              ? tr('Lena ist jetzt schlauer! 🧠', 'Yuki just got smarter! 🧠')
                              : '${tr('Fehler', 'Error')}: ${Brain.i.error ?? tr('unbekannt', 'unknown')}');
                        }
                      },
                    ),
                  ),
                if (st == 'error' && Brain.i.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(Brain.i.error!, style: const TextStyle(color: C.red, fontSize: 12)),
                  ),
              ],
            ]),
          );
        },
      );
}

class _Head extends StatelessWidget {
  final String t;
  const _Head(this.t);
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(4, 20, 4, 8), child: Label(t));
}
