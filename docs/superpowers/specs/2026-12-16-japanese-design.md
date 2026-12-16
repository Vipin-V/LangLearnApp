# Add Japanese to Anruf — design (approved and built)

## Intent
Add Japanese next to German in the same app, with the same daily-call loop, and keep it beautiful.
Assumption to confirm: the learner is a **beginner** in Japanese (German starts at B1; Japanese starts at N5).

## How the app works today
- `main.dart`: 4 tabs (Heute, Wörter, Fortschritt, Notizen), notification launch into the call.
- `models.dart`: `VocabEntry`, `Scenario`/`Turn`, `SmallTalk`, records; levels `B1,B2,C1`; fields named `de`.
- `data.dart`: `Content` (bundled JSON), `VocabIndex` (German stemming), `Verifier` (speech scoring),
  `Store` (SharedPreferences), `Curriculum` (mastery, promotion, scenario picking).
- `services.dart`: TTS + STT (fixed `de`), ML Kit EN↔DE, daily ringing notification.
- `brain.dart`: optional on-device LLM; German prompts.
- `screens/call.dart`: ringing → small talk → 5-turn role-play → goodbye → summary.
- Content: 1904 words, 57 scenarios. UI text is German.

## What blocks Japanese
1. `Verifier.norm` keeps only `a-z0-9`: all Japanese becomes empty, so scoring and free speech always fail.
2. `VocabIndex` splits on spaces; Japanese has none.
3. Word ids and progress share one set of storage keys: languages would overwrite each other.
4. TTS, STT, translator, AI prompts, reply cleanup, notification text and `Content.load` paths are German-only.

## Approaches
| | What | Trade-off |
|---|---|---|
| **A (recommended)** | One `Lang` profile (locale, caller, levels, colors, asset folder, storage prefix); existing screens read it | Edits most files once; no duplicated screens |
| B | Separate Japanese screens | German untouched, but copies the 880-line call screen |
| C | Full l10n + downloadable content packs | Only pays off with a third language |

## Design (approach A)

### Switching
A language pill on Heute opens a bottom sheet: 🇩🇪 Deutsch · B1 / 🇯🇵 日本語 · N5. Content, progress and
accent change with a short cross-fade. The daily call comes from the active language's caller.

### Data
- German: same files, same storage keys. **No migration, existing progress untouched.**
- Japanese: `assets/ja/vocab/`, `assets/ja/scenarios/`; keys prefixed `ja_` (level, calls, words, notes, voice).
- Shared: call time, speed, subtitles, daily-call switch. **Streak counts a call in either language.**
- Japanese lines carry `ja` (kanji), `kana` (spaced into chunks), `en`; romaji is derived from the kana.

### Look
Same dark "evening call" style. German stays sunset amber; Japanese is sakura pink (`#F28BA8`).
Caller **Yuki (ゆき) from Tokyo**, avatar ゆ. Japanese text uses the Android system CJK font with `ja`
locale (correct glyph shapes, no download). Faint enso circle / seigaiha wave behind the hero card,
drawn with `CustomPainter` (no image assets).

```
 こんばんは                  [🇯🇵 N5 ▾] ⚙
 ┌───────────────────────────────┐
 │ (ゆ) Yuki · Tokyo             │
 │      calls in 2 h 10 min      │
 │ [        📞 Call now        ] │
 └───────────────────────────────┘
 ┌ Kana ─────────────────────────┐
 │ ひらがな 18/46   カタカナ 0/46 │
 └───────────────────────────────┘

 Call bubble:   お元気ですか。
                おげんきですか
                o-genki desu ka        (romaji toggle)
                How are you?           (English toggle)
```

### Beginner help
- Kana line under every Japanese bubble, plus a romaji toggle next to the English one.
- New **Kana** screen: hiragana and katakana charts (tap to hear), and a 10-question quiz with
  4 choices; a kana counts as learned after 3 correct answers. Entry: card on Today.

### Speech scoring
Strip Japanese punctuation and spaces, fold katakana to hiragana, normalise digits. Score what was heard
against both `ja` and `kana` by characters and keep the better one. Highlight the kana chunks green/red.
Free speech passes with 3 or more Japanese characters. Vocabulary is found by substring match
(dictionary form and its stem).

### Translator, AI, UI language
- ML Kit English→Japanese (one more ~30 MB download). Translated sentences have **no kana/romaji**;
  tap to hear them.
- Offline AI gets Japanese prompts; replies without Japanese characters are rejected and the scripted
  line is used. Small models are weak in Japanese, so scripted lines are the reliable path.
- UI text is **English in Japanese mode**, German in German mode.

### Content in this release
All 46+46 base kana (plus voiced forms), 370 words
(287 N5, 83 N4), 12 N5 and 6 N4 calls,
small talk. N3 later. All written by Claude and **not checked by a native speaker**.

## Build order (each step leaves a working app)
1. `Lang` profile, per-language storage, German behaves exactly as before.
2. Japanese scoring and vocabulary matching, with tests.
3. Japanese content, with a test that every file parses and every line has all four fields.
4. Voice, speech recognition, translator, AI prompts, notification.
5. Switcher, sakura theme, English strings, kana/romaji lines.
6. Kana screen.
7. `flutter analyze`, `flutter test`, release APK build.

## Not included
Handwriting / stroke order, grammar lessons, spaced repetition, true ruby furigana, N3–N1,
third languages, accounts or sync.

## Testing limits
Voice and microphone quality can only be checked on your phone.
