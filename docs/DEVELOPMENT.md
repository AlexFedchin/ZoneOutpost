# Zone Outpost: developer notes

How the game is built, run, tested and extended. The player-facing overview is the [README](../README.md).

**Map:** a small Soviet panel microdistrict, about 200 × 220 m.

**The outpost** is an ordinary yard the stalkers took over, between Blocks 6, 8, 10 and 12:
- **Barricades:** wrecked cars, toppled slabs, rubbish containers, tyres and sheet metal close the gaps between the buildings. There are two gates where the yard driveway comes in, north and east.
- **Trader:** Kuzmich trades from the yard kiosk.
- **Shelter:** the brick heating substation.
- **Floodlights:** bolted onto the yard lamp posts.
- **Campfire:** by the playground, with yard benches, tents and a tarp over the radio table.
- **District:** 16 residential blocks of 5, 9, 12 and 16 storeys at varied angles, forming separate yards.
- **Other buildings:** a school and gym, a kindergarten, a grocery, a boiler house with a tall chimney, two garage rows, a substation, a kiosk and a bus depot office.
- **Streets:** a main street off the highway, plus side streets, lanes and driveways.
- **Highway:** runs along the east side, littered with abandoned trucks.
- **Forest:** mixed pine and birch all around. The edge of the world is inside it, about 50–60 m deep.
- **Ways out:** the highway to the north and south, and a dirt track west into the forest.
- **Beyond the forest:** the world keeps going.
  - The Chernobyl NPP sits about 700 m to the south-east: reactor units, the New Safe Confinement arch, the red-and-white stack with aviation lights and two unfinished cooling towers. Boggy clearings open a view of it.
  - Pripyat's high-rises and the ferris wheel stand about 450 m to the north.
  - The Duga radar is a faint silhouette about a kilometre to the west.
  - A high-voltage line runs through a cleared corridor south of the district.
  - Heating pipes leave the boiler house, arch over the lane and the highway, and run on into the forest.
  - Concrete poles carry wires along the main street.
- **Shelter and loot:** every building's ground floor can be entered and used as cover. Blocks of flats have stairwells and furnished apartments (29 stand open), and the school, gym, kindergarten, shop, boiler house and the rest have rooms of their own (`interiors.gd`). Furniture and crates can be searched.
- **At night:** mutants come out of the forest and along the highway.


A playable prototype: an abandoned Soviet microdistrict with a stalker outpost in one of its yards.

- **Day:** talk to the stalkers, take their jobs, loot crates in the buildings, hunt for artifacts in the anomaly fields, sell what you find and buy upgrades and defences.
- **Night (21:00–05:30):** mutants come from the edges of the map and attack the outpost. Kills don't pay: cut up the bodies and sell the parts. Some nights are special (a dog pack, a horde down the highway, brutes in fog), and from night 5 a bloodsucker may come.
- **Emissions:** some days the siren goes off. You have about 50 seconds to get inside any building before the storm hits. The first one comes on day 1 at 12:30. Afterwards new artifacts grow in the anomaly fields.
- **The story:** fix the outpost's radio, and you'll hear a voice from the plant. It leads to a crashed helicopter, a lab under the school, a siege, and finally a trip to Unit 5's cooling tower. Then the end titles. The design is in `docs/campaign.md`.
- **Stalkers** who fall aren't dead: Vera gets them up by day. Anyone still down at the next dusk dies. If Vera is down, get her up yourself with a medkit.
- **Radiation:** hot spots, artifacts in your backpack, and the plant. X takes anti-rad (or vodka). Kuzmich sells a radiation suit once you know where you're going.
- **Weight:** above 30 kg you slow down, above 50 kg you can't run or jump, 60 kg is the limit. Leave things in the stash, the locker in the bunker.

The only time display is the clock: 24 in-game hours take 16 real minutes.

**Run it from VS Code:** press **F5** (or **Ctrl+Shift+B**). The first start prepares models and textures, which takes about a minute. `Play.cmd` does the same thing outside VS Code.

**The opening film:** a new game starts with a film of about two and a half minutes, played by the game itself (`intro.gd`). It shows the newbie walking in from the highway at dawn, a dog pack on the east lane, the outpost's guns at the east gate, and Belov's welcome. Then comes the title. Hold **Space**, **Enter** or **Esc** to skip it. You can turn it off with "Opening film" in the settings.
- Every line in it is a recorded game line.
- The camera is a physical one: each shot has a real focal length, aperture and focus distance, so the depth of field is what that lens would give.
- To film it for a check: `--intro=<folder>` with `--fixed-fps 20`. Add `--intro-from=<shot>` and `--intro-to=<shot>` to film only part of it.

**Saving:** the game saves when you pause, at dawn, and when you quit. It doesn't save during an emission.

**Graphics settings** (main menu or pause menu): Low, Medium, High, Ultra. High is the default.

## Language
The game is in **Russian** by default; **English** can be chosen under Settings, Language, at any time.

- **Text:** the code and data are written in English. `game/data/i18n/ru.json` maps every English text to Russian, and `loc.gd` (autoload `Loc`) loads it into Godot's TranslationServer. Visible strings are marked with `tr()`; spoken lines are translated whole just before they are voiced and shown (`Loc.line`). The rules are in `dev/i18n/RULES.md`, and the names and terms in `dev/i18n/GLOSSARY.md`.
- **New or changed text:** run `python dev/i18n/extract.py`. It writes what is still untranslated to `dev/i18n/todo/`. Put the translations in `dev/i18n/done/*.json` (`{"English": "Russian"}`), then run `python dev/i18n/extract.py merge` and `python dev/i18n/extract.py check`.
- **Voices:** every recorded line has a Russian recording too. A recording is found by a hash of the text it speaks, so both languages sit side by side in `game/assets/vo/`. The stalkers' Russian voices (`voice/refs/ru/`) are their English voices, cloned into Russian by Qwen3-TTS (`voice/design_voices_ru.py`). Record new lines with `voice/bake_vo.py record --lang=ru` and `pick --lang=ru`, and the film with `voice/film_vo.py` and `voice/film_marks.py`, each with `--lang=ru`.
- **Improvised lines:** when the game is in Russian, the LLM answers in Russian, and live voices use Chatterbox Multilingual.
- **Fonts:** fonts without Cyrillic get a fallback for it (Oswald, PT Mono).
- `--lang=en` or `--lang=ru` on the command line overrides the setting (for tests).

## Controls
WASD move · Shift sprint · Space jump · LMB shoot · R reload · F flashlight · H medkit · G throw a bolt · X anti-rad ·
E talk / search / trade · Tab PDA · V voices on/off · T (hold) fast-forward time · Esc pause

## Improvised speech
The stalkers' lines are written on the fly by a local LLM:

- **Model:** Qwen3-4B-Instruct, run by llama.cpp from `llm/`.
- **Startup:** the game starts the server itself and stops it on exit. It needs about 3 GB of VRAM and takes a few seconds to load.
- **Fallback:** until the model is ready, or if it's missing, the stalkers use written lines.

How it works:

1. Everything you do goes into an event log: crates you search and what was in them, kills, trades, deaths, emissions, the nightly summary, and what you asked people.
2. Each request sends the stalker's persona, the current situation and the last 12 events, so they comment on what actually happened.
3. They speak up by themselves when:
   - you kill a mutant near them;
   - you come back from a looting trip;
   - you're badly hurt;
   - you're outside while an emission is coming;
   - night falls, at dawn, and after an emission.
4. Press **E** on a stalker to talk. Their opening line is improvised: it reacts to what you've been doing. Then you pick from 4–6 options with the mouse or keys **1–9**. Your lines and their answers are scripted and pre-recorded in `game/data/dialogue.json`. Some options do things: Kuzmich's **Let's trade** opens the shop, and Vera's **Can you patch me up?** heals you. Options you've already asked are dimmed.

## Voices
Every line is spoken, by one of two systems:

- **Scripted lines are pre-recorded with VoxCPM2.** This covers your options, the stalkers' answers, the fallback greetings and the emission announcements. You have a voice too.
  - The campaign's lines come from the game itself: run `voice/bake_vo.py list` first (it writes `voice/lines.json`).
  - To record: run `voice/bake_vo.py record` in the VoxCPM venv, then `voice/bake_vo.py pick` in the Qwen venv.
  - The recorder makes two takes of each line by cloning the speaker's reference clip. Whisper then keeps the take that matches the script best.
  - The chosen takes are saved to `game/assets/vo/` and play straight from disk.
  - To change a line, edit `dialogue.json` and run both steps again. Only new lines are recorded.
- **Improvised lines are spoken live by Chatterbox Turbo** (`voice/voice_server.py`). It clones the same reference clips, so each stalker keeps the same voice:

- **Environment:** it uses LastBastion's existing Chatterbox install (`voice/voice.json`).
- **Startup:** the game starts it and stops it on exit. It takes about 20 s to load and about 2.9 GB of VRAM.
- **Voices:** each stalker has their own voice, cloned from a reference clip in `voice/refs/`. The clips were made with Qwen3-TTS VoiceDesign (`voice/design_voices.py`). To change a voice, replace the clip.
- **Speed:** a line is split into sentences. The first sentence plays about 1.5–2 s after the line is written, and the rest are generated while it plays.
- **Subtitles:** a subtitle appears when its audio starts.
- **Sound tags:** the LLM may add tags such as [sigh] or [chuckle], which Chatterbox performs.
- **Radio:** radio calls go through a band-pass "radio" filter with a squelch.
- **Cache:** generated lines are kept in `voice/cache/`, so repeated and pre-generated lines (such as the emission alarm) play instantly.
- **Fallback:** if the voice server is missing, too slow (over 9 s) or out of memory, the line is shown as a subtitle only.

Video memory on an 8 GB card, measured at 1600 x 900:

| What | VRAM |
|---|---|
| Desktop | 1.3 GB |
| Game (High) | 1.5 GB |
| LLM | 3.1 GB |
| **Total** | **5.9 GB** |
| Live voices, if turned on | 2.9 GB |

Live voices don't fit next to everything else, so they are **off by default**: improvised lines appear as text, and recorded lines are still spoken. Turn them on under Settings, Improvised speech.

The five stalkers:
- Major Belov, the commander
- Kuzmich, the trader
- Grisha "Lantern"
- Vera, the medic
- Tolik "Mute"

## Why Godot 4
It's the engine with the best graphics that can still be built **entirely from code and text files**. Scenes, scripts and materials are plain text, and the whole map is generated by a script.

This project uses its Forward+ renderer:
- SDFGI real-time global illumination
- volumetric fog
- soft shadows
- SSAO
- TAA

Unreal 5 has better graphics, but its maps and Blueprints are binary files made in the editor, which I can't author directly.

## Layout
```
engine/   Godot 4.7.2 (portable)
llm/      llama.cpp server + models/qwen3-4b-instruct-q4km.gguf
voice/    Chatterbox Turbo voice server, reference voices, line cache
game/     the Godot project
  scripts/main.gd     clock, sky, nights, emissions, remarks, dialogue, trading
  scripts/world.gd    the map: buildings, streets, props, plants + navmesh bake
  scripts/ground.gd   uneven ground: one height function for mesh, collision and props
  scripts/kit.gd      loads Sketchfab models and draws them in batches
  scripts/menu.gd     main menu, pause, settings;  scripts/settings.gd  graphics presets
  shaders/            ground, and the weathering on every model
dev/models/           which Sketchfab models are used, and scripts to fetch and shrink them
  scripts/player.gd   first-person controller and rifle
  scripts/npc.gd      stalkers (day / guard post / bunker behaviour)
  scripts/monster.gd  mutants (dog, husk, brute)
  scripts/brain.gd    local LLM client;  scripts/talk.gd  prompts
  scripts/voice.gd    voice client: sentence streaming, 3D / radio playback
  scripts/hud.gd      clock, subtitles, dialogue and trade panels
```

## Sound and music
- `game/scripts/sfx.gd` plays everything except speech; `weather.gd` runs the weather and works out where you are; `mood.gd` grades the picture for it.
- `dev/audio/build.py` cuts the sounds from the recordings in `tools/audio` (not in git).
- `dev/music/fetch.py` downloads the soundtrack (credits in `CREDITS.md`). The game plays `game/assets/music/<mood>_<n>.ogg`; delete a file to drop a piece.
- `--soundtest=<folder>` (headless) records each situation; `python dev/audio/levels.py <folder>` shows how loud each one is.

## Testing switches
These go after `--` on the Godot command line:
- `--no-llm`: use written lines only.
- `--no-voice`: subtitles only.
- `--voicetest`: speak a few test lines and print the timings.
- `--no-autostart`: don't launch llama-server.
- `--selftest`: run the automated gameplay check. It also checks that every script loads: a script that doesn't parse breaks only the part that uses it, without stopping the game.
- `--featuretest=<Name>`: one system's own test (Jobs, Story, Stash, Defences, Radio, Anomalies, Waves, Titles, Sites).
- `--trip --featuretest=World`: walk the trip to the plant and play both endings.
- `--perftest`: frame times by day and in an attack, with one suspect after another switched off (run it with `dev/hidden.py` and nothing else running).
- `--sneakshots=<folder>`: pictures of crouching and of how guards notice you.
- `--nightsim [--day=<n>] [--logs=<folder>]`: play through a night, twice as fast.
- `--battle=<folder> [--only=gun|fx|wave|bunker|report]`: pictures of the weapons, effects and bunker.
- `--shots=<folder> --views=<file>`: save screenshots from fixed cameras, with GPU timings (see `dev/views`).
- `--menushots=<folder>`: save screenshots of the menus and check saving.
- `--graphics=<0-3>`: graphics preset.

## Saves and translations
- The save is written to `save.json.new` and then renamed; the save before it stays as `save.json.bak` and is used if the main one can't be read.
- Tests always use the default difficulty, field of view and keys, whatever the player's settings say.
- `game/data/i18n/ru.json` holds the Russian texts, and `ru_events.json` the patterns for lines of the events log. `python dev/i18n/extract.py check` finds missing texts and bad placeholders; texts it can't see go in `dev/i18n/extra.txt`.

## Known problem
Godot 4.7.2 sometimes crashes on start while it compiles shaders for the first time (heap corruption, 0xC0000374); it happens even in an almost empty scene. `play.ps1` starts it again when that happens.
