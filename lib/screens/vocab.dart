import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../japanese.dart';
import '../lang.dart';
import '../models.dart';
import '../services.dart';
import '../ui.dart';

class VocabScreen extends StatefulWidget {
  const VocabScreen({super.key});
  @override
  State<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends State<VocabScreen> {
  String _q = '';
  String _filter = 'all'; // all | learned | new | a level
  String? _topic;

  bool _matches(VocabEntry v) {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (v.en.toLowerCase().contains(q)) return true;
    if (lang == Lang.ja) {
      // Japanese can be searched by kanji, kana or romaji.
      final kana = jaNorm(q);
      return v.de.contains(q) ||
          (kana.isNotEmpty && jaNorm(v.kana).contains(kana)) ||
          romaji(v.kana).replaceAll(' ', '').contains(q.replaceAll(' ', ''));
    }
    final de = Verifier.norm(_q);
    return de.isNotEmpty && Verifier.norm(v.de).contains(de);
  }

  List<VocabEntry> _items() {
    return Content.i.vocab.where((v) {
      final st = Store.i.words[v.id];
      final learned = st?.learned ?? false;
      if (_filter == 'learned' && !learned) return false;
      if (_filter == 'new' && learned) return false;
      if (_filter.length == 2 && v.level != _filter) return false;
      if (_topic != null && v.topic != _topic) return false;
      return _matches(v);
    }).toList();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.i,
        builder: (context, _) {
          final items = _items();
          final total = Content.i.vocab.length;
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Wörterbuch', 'Dictionary'), style: Theme.of(context).textTheme.headlineLarge),
                const SizedBox(height: 4),
                Text(tr('${Store.i.learnedCount()} von $total Kernwörtern gelernt', '${Store.i.learnedCount()} of $total core words learned'), style: const TextStyle(color: C.muted)),
                const SizedBox(height: 8),
                Bar(total == 0 ? 0 : Store.i.learnedCount() / total, color: C.blue, height: 6),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(
                      hintText: tr('Suchen: Deutsch oder Englisch', 'Search: 日本語, romaji or English'),
                      prefixIcon: const Icon(Icons.search),
                      isDense: true),
                ),
              ]),
            ),
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), children: [
                for (final (f, label) in [
                  ('all', tr('Alle', 'All')),
                  ('learned', tr('Gelernt', 'Learned')),
                  ('new', tr('Neu', 'New')),
                  for (final l in lang.vocabLevels) (l, l),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(label: Text(label), selected: _filter == f, onSelected: (_) => setState(() => _filter = f)),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    avatar: const Icon(Icons.category_outlined, size: 16),
                    label: Text(_topic == null ? tr('Thema', 'Topic') : topicNames[_topic] ?? _topic!),
                    onPressed: _pickTopic,
                  ),
                ),
              ]),
            ),
            Expanded(
              child: total == 0
                  ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(tr('Die Wortliste wird noch geladen.', 'The word list is still loading.'), style: const TextStyle(color: C.muted))))
                  : items.isEmpty
                      ? Center(child: Text(tr('Keine Treffer', 'No matches'), style: const TextStyle(color: C.muted)))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          itemCount: items.length,
                          itemBuilder: (_, i) => WordTile(items[i]),
                        ),
            ),
          ]);
        },
      );

  void _pickTopic() => showModalBottomSheet(
        context: context,
        backgroundColor: C.surface,
        builder: (c) => ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 12), children: [
          ListTile(title: Text(tr('Alle Themen', 'All topics')), onTap: () {
            setState(() => _topic = null);
            Navigator.pop(c);
          }),
          for (final e in topicNames.entries)
            ListTile(
              title: Text(e.value),
              trailing: Text('${Content.i.vocab.where((v) => v.topic == e.key).length}', style: const TextStyle(color: C.muted)),
              selected: _topic == e.key,
              onTap: () {
                setState(() => _topic = e.key);
                Navigator.pop(c);
              },
            ),
        ]),
      );
}

class WordTile extends StatefulWidget {
  final VocabEntry v;
  const WordTile(this.v, {super.key});
  @override
  State<WordTile> createState() => _WordTileState();
}

class _WordTileState extends State<WordTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.v;
    final st = Store.i.words[v.id];
    final learned = st?.learned ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardBox(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(v.de, locale: lang.locale, style: TextStyle(fontSize: lang == Lang.ja ? 21 : 17, fontWeight: FontWeight.w600))),
                  const SizedBox(width: 8),
                  LevelChip(v.level, small: true),
                ]),
                const SizedBox(height: 2),
                if (v.ipa.isNotEmpty)
                  Text(lang == Lang.ja ? v.ipa : '/${v.ipa}/', locale: lang.locale, style: TextStyle(color: C.accent, fontSize: 13)),
                Text(v.en, style: const TextStyle(color: C.muted)),
              ]),
            ),
            IconButton(
              tooltip: tr('Aussprache', 'Pronunciation'),
              icon: Icon(Icons.volume_up, color: C.accent),
              onPressed: () => Voice.i.say(v.spoken),
            ),
            IconButton(
              tooltip: learned ? tr('Gelernt', 'Learned') : tr('Als gelernt markieren', 'Mark as learned'),
              icon: Icon(learned ? Icons.check_circle : Icons.radio_button_unchecked, color: learned ? C.green : C.muted),
              onPressed: () => Store.i.toggleLearned(v.id),
            ),
          ]),
          if (v.notes.isNotEmpty) Text(v.notes, style: const TextStyle(color: C.muted, fontSize: 12, fontStyle: FontStyle.italic)),
          Row(children: [
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.expand_less : Icons.format_quote, size: 18),
              label: Text(_open ? tr('Beispiele ausblenden', 'Hide examples') : tr('Beispiele zeigen', 'Show examples')),
            ),
            const Spacer(),
            if (st != null && (st.seen > 0 || st.spoken > 0))
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(tr('gehört ${st.seen}× · gesagt ${st.spoken}×', 'heard ${st.seen}× · said ${st.spoken}×'), style: const TextStyle(color: C.muted, fontSize: 11.5)),
              ),
          ]),
          if (_open)
            for (final e in v.examples)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(e.de, locale: lang.locale, style: TextStyle(fontSize: lang == Lang.ja ? 17 : 15, height: 1.3)),
                      ...readingLines(e.de, size: 12.5),
                      Text(e.en, style: const TextStyle(color: C.muted, fontSize: 13)),
                    ]),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.play_circle_outline, size: 22),
                    onPressed: () => Voice.i.say(e.de),
                  ),
                ]),
              ),
        ]),
      ),
    );
  }
}
