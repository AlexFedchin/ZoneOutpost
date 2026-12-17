# Translating the game: how strings are marked

The game ships in Russian and English. English stays the source language in the code: every string you see in
`game/scripts/*.gd` remains English, and a table `game/data/i18n/ru.json` (English → Russian) is loaded into
Godot's `TranslationServer` at start. `tr("English")` returns the Russian text when the language is Russian.

## What is translated automatically (leave these alone)
- **Spoken lines and their subtitles.** Everything passed to `Voice.say()`, `npc.speak()`, `Game.say.emit()`, radio
  calls, story/dialogue/radio lines from `game/data/*.json`: the voice and subtitle code translates the finished line
  as a whole (it looks it up in the table). Do not wrap these.
- **`Game.notify.emit("constant text")`**, `hud.big("constant text")`: translated where they are shown, as long as
  the text is a constant. If the text is built from parts, see "Formatting" below.
- **`Game.log_event(...)`**: this goes to the LLM, in English. Never wrap it.

## What you mark: `tr("...")`
Wrap every other string literal the player can see: label and button texts, tooltips, item and weapon names and
descriptions where they are shown, PDA, journal, map marks, notes and papers to read, prompts such as
"E  Search", progress texts on the loading screen, end titles, signs drawn with `draw_string` or `Label3D`.

- In an instance method: `tr("Search")`. In a `static func`: `TranslationServer.translate("Search")`.
- Constants cannot call `tr()`. Keep them English and translate where they are **displayed**:
  `label.text = tr(ITEM_DESC[id])`. Items, guns, suits, upgrades: their names are often ids too; never change the
  stored value, only what is put on screen.
- **Formatting:** translate the pattern, then fill it: `tr("Day %d") % day`, `tr("%s sold for %d K") % [tr(name), price]`.
  Turn concatenations into one pattern so the translator sees the whole sentence:
  `"Sold " + n + " for " + str(p)` → `tr("Sold %s for %d") % [tr(n), p]`. The same for notify texts built from parts:
  `Game.notify.emit(tr("Picked up %s") % tr(name))`.
- Keep words a translator must not split apart in one pattern; do not translate halves of sentences separately.
- Key names in prompts ("E", "Tab", "LMB") stay as they are, inside the pattern: `tr("E  Search")`.

## Never wrap
Ids and dictionary keys, node names, group names, file paths, `print()`/`push_warning()` text, test output,
`Game.log_event`, LLM prompts, BBCode tags themselves, the `--` command line switches, signal names, animation names.

## Done when
- Every player-visible literal in your files is in `tr()` (or `TranslationServer.translate()` in a static function),
  and formatted texts translate the pattern, not the result.
- The game still parses: `engine/Godot_v4.7.2-stable_win64_console.exe --headless --path game --quit-after 3 -- --no-llm --no-voice --no-autostart`
  prints no `SCRIPT ERROR` / `Parse Error` (run from the project root; the exe name may differ: use the `Godot_*win64_console.exe` in `engine/`).
- Then run the self test once: `--headless --path game -- --no-llm --no-voice --no-autostart --selftest` and report its last lines.
  Other agents run Godot at the same time: set `ZO_LOG` to a log file of your own and pass `--log-file <that file>` to Godot.
  Never commit; never edit files outside your own list.
