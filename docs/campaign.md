# Zone Outpost: the campaign (design and build spec)

This is the spec for the big update: a story that ends at the power plant, anomalies and
artifacts, radiation, jobs, varied nights with a boss, defences you buy, weight and a stash,
named places, and audio and visual polish. Every system lives in its own script; `main.gd`
only creates them and passes on events.

## How the systems talk

- **Feature nodes.** `main.gd` creates every script listed in `main.FEATURES` (if the file
  exists) as a child node after the HUD exists, sets `f.main = main` and stores it in
  `main.features[f.name]`. A feature node may define any of these and `main.gd` calls them:
  - `func ready_world() -> void`: the world, player, NPCs and HUD all exist.
  - `func save_state() -> Dictionary` / `func load_state(d: Dictionary) -> void`: stored
    under `save["features"][name]`.
  - `func topics(npc) -> Array`: extra dialogue options for this stalker, each
    `{"id", "ask", "action": "f:<FeatureName>:<arg>"}`, appended after the scripted ones (before "bye").
  - `func on_option(npc, t: Dictionary) -> String`: the stalker's reply to such an option.
  - `func selftest() -> void` (async): run by `--featuretest=<FeatureName>`; print lines that
    start with `[test]`; `main.gd` quits when it returns.
- **Game signals** (`game.gd`, emitted by `main.gd` or the system named):
  `dusk`, `dawn`, `emission_started`, `emission_ended`,
  `killed(m: Node3D, by_player: bool)` (monster.gd), `stalker_down(npc)` (npc.gd),
  `gained(id: String, n: int)` (Items.give).
- **Places** (`Game.places`): name -> `{"pos": Vector3, "label": String, "r": float}`. The
  world fills it (world.gd) and the anomaly fields add theirs. Jobs, story and the minimap
  use it.
- **Items** (`items.gd`): new kinds `art` (artifacts, `art:<id>`), `def` (defences,
  `def:<id>`), `quest` (`q:<id>`, never sold), and `anti-rad`. `Items.weight(id)` and
  `Items.carried()` give kilograms.

## Who owns which file (agents never edit someone else's file)

| Stream | Owns |
|---|---|
| Main session | `main.gd`, `game.gd`, `items.gd`, `docs/campaign.md`, `README.md` |
| A: anomalies, artifacts, radiation | `anomalies.gd`, `anomaly.gd`, `bolt.gd`, `player.gd`, `hud.gd` |
| B: jobs, story, ending | `jobs.gd`, `story.gd`, `titles.gd`, `talk.gd`, `minimap.gd`, `data/dialogue.json`, `data/story.json` |
| D: nights, boss, stalkers | `waves.gd`, `monster.gd`, `beast.gd`, `person.gd`, `npc.gd`, `motion.gd`, `dev/anim/*` |
| E: defences, weight, stash | `defences.gd`, `turret.gd`, `stash.gd`, `bag.gd`, `crate.gd` |
| F: audio | `sfx.gd`, `voice.gd`, `data/radio.json`, `dev/audio/*`, new files in `assets/sfx` |
| G: visuals | `fx.gd`, `mood.gd`, `weather.gd`, `ground.gd`, `viewmodel.gd`, new shaders in `assets/shaders` |
| H: map | `world.gd`, `interiors.gd`, `kit.gd`, `trees.gd` |
| C: the expedition | `expedition.gd` (later) |

If you need a change in a file you don't own, write it as a "hook request" in your report:
file, function, the exact lines. The main session applies it.

## The story: "The call from Unit 5"

A year ago Vera's brother, the lab assistant Sasha Orlov, led a group into the plant to find
what drives the mutants. Their helicopter went down. Since then every night the mutants have
come from the south-east, from the plant, and nobody knows why.

1. **Arrival (day 1).** No story job yet: report to Belov ("I'm new here..."), learn the camp,
   hold the first night. **At the first dawn** Belov: the radio is dead and the outpost is deaf. Job: bring an
   `old radio` and 2 `scrap copper` to Grisha, who fixes it (the nearest crates outside the camp
   are given them). `story.chapter` 0 -> 1.
2. **The signal (evening after the radio is fixed, from 20:00, within 40 m of the radio).** The radio plays a looped,
   broken message: Sasha's voice, "...Orlov... Unit Five... the heart is calling them...
   don't come...". Vera knows the voice. Jobs open:
   - Vera: find the helicopter crash in the western forest (`heli`) and bring back whatever is
     there: Sasha's notebook (`q:notebook`), on the dead pilot.
   - Tolik: "Learn the bolts": throw bolts into 3 different anomalies (tutorial). Reward: 300.
3. **The notebook (chapter 2).** Vera takes a day: the lab job comes at the next day's dawn. It points to Sasha's basement lab under the school (`lab`),
   guarded by a husk lair and an electro anomaly in the corridor. In the lab: his notes
   (`q:notes`): the Heart, an artifact in the unfinished cooling tower of Unit 5, calls the
   mutants; a dampener can kill it. Grisha can build one from 3 artifacts (any kinds) and
   2 `mutant gland`. Kuzmich now sells the radiation suit (`up:suit`).
4. **The dampener (chapter 3).** Hand Grisha the parts -> `q:dampener`. The next night is
   the siege (the Heart feels it): fog, brutes, a horde and the bloodsucker. At dawn, if
   the outpost stands, Belov: "Go. End it." Option with Belov: "I'm ready to go to the plant."
5. **The expedition (chapter 4, `expedition.gd`).** A separate map: from the forest edge
   along the power-line corridor and the boggy clearings to the unfinished cooling tower,
   about 450 m. Anomaly fields, radiation, mutants, a bloodsucker inside the tower. Inside:
   the Heart (a huge `art_cyan`, pulsing) and Sasha's body with his PDA (last message).
   The choice:
   - **Use the dampener** (E): the Heart dies. Ending "quiet".
   - **Take the Heart** (hold E 3 s): a fortune, but the call goes with you. Ending "greed".
6. **End titles** (`titles.gd`): black screen, the epilogue for the ending, one line for each
   of the five stalkers (alive or dead), the numbers (days, kills, artifacts, jobs), then the
   credits from `CREDITS.md`, then the main menu. The save is kept at the dawn before the trip.

**Missions.** Every step of the story is a mission (`story.gd missions()`, on the trip
`expedition.gd missions()`): `{"id", "title", "steps", "step", "pos", "who"}`, worked out from the
flags and the story's jobs, never from a one-off notice. They are always shown: a small orange list
with a rhombus per mission in the top left corner (`minimap.gd`), filled rhombuses on the minimap and
the PDA map, a rhombus by the name of a stalker a mission wants you to talk to (`hud.gd`), and the
PDA's MISSIONS tab with the story so far (`journal` in `data/story.json`). Ordinary jobs stay on the
TASKS tab; the tracked one shows as a hollow rhombus.

Chapter gates are in `Game.story` (a Dictionary owned by `story.gd`); `story.chapter` is
an int 0..5.

## A: anomalies, artifacts, radiation

- **Kinds** (`anomaly.gd`, an `Area3D` with `kind`):
  - `burner`: radius 1.6 m. Faint heat haze always; a 3 m jet of fire for 1.2 s when
    something enters (the player, a mutant, an NPC, a bolt); 35 damage; rearms in 3 s.
  - `vortex`: radius 4 m. Pulls bodies toward the centre (player: 3 m/s pull), dust and
    leaves swirl; at the centre (0.8 m) it snaps: 60 damage, throws the body; rearms in 5 s.
  - `electro`: radius 2.5 m. Idle blue sparks every 2 to 5 s; a discharge with a bright
    flash and a light for 0.3 s when something enters; 30 damage; rearms in 2.5 s.
  - `acid`: radius 3 m. A green, bubbling puddle with a low green mist; 12 damage a second
    inside, and the player coughs.
- **Fields** (`anomalies.gd`): 6 fields in the district, 3 to 6 anomalies each, in open
  spots away from the camp (more than 40 m from `Game.camp`) and off the main streets. Each
  field registers a place `field_<n>` with a label ("the burnt playground" and so on).
- **Artifacts.** After every emission each field grows 1 artifact if it has fewer than 2,
  placed near or inside one of its anomalies. Glowing, bobbing slightly; E picks it up.
  Kinds: `art:thorns` "Thorn knot", `art:cyan` "Cold moon", `art:brain` "Grey matter",
  `art:crystal` "Ember glass" (prices and radiation in `items.gd`).
- **Detector.** Always on. It beeps faster as you get closer to an anomaly (under 8 m) and
  clicks when an artifact is within 15 m; the HUD shows a small amber reading.
- **Bolts.** G throws a bolt (unlimited); a small physics body that arcs and bounces,
  triggers anomalies it touches, and is gone after 30 s.
- **Radiation.** `Game.rad` is the dose, 0 to 100. Sources: hot spots (`Game.places` with
  `"rad": rate per second`), carried artifacts (per game minute, `Items.ARTS`), and the
  expedition. Geiger clicks follow the dose rate. Over 50, -0.5 health a second; over 80,
  -2 a second. The HUD shows the dose in the same amber style. X: take `anti-rad` (-60 dose),
  else `vodka` (-15). Vera's heal clears it. The suit (`up:suit`) cuts what you take by 70 %.
- **Hot spots in the district**: the bus depot truck, a container on the boiler house roof,
  the dead trees in the south-west forest; registered by world.gd (H) as places with `rad`.

## B: jobs, story, ending

- **Jobs** (`jobs.gd`): a job is
  `{"id", "giver", "kind", "title", "text", "need", "place", "reward": {"money": n, "items": {}}, "story": bool, "state"}`.
  Kinds: `fetch` (bring items), `goto` (reach a place and pick up a quest item spawned
  there), `hunt` (kill the N mutants that wait at a lair, spawned when you come within
  60 m), `measure` (stand in an anomaly field for 5 s), `bolts` (Tolik's tutorial).
- Each morning, Belov, Vera, Kuzmich, Grisha and Tolik (if alive) each have up to one
  ordinary job, made from templates and the places that exist; story jobs come on top.
- In conversation: "Got any work?" offers it (and it becomes active); "About the job..."
  hands it in when it's done. Rewards are paid at once. `Game.notify` shows "New task: ...".
- **Minimap**: markers for active jobs' places, and the expedition's way.
- **Talk**: the improvised lines can mention the current chapter and jobs
  (`talk.gd` system prompt gets a short "story so far").
- **New lines** go into `data/dialogue.json`; they have no recording yet, so they show as
  subtitles (and are spoken live if voices are on). List them in your report so they can
  be recorded on Windows later.

## D: nights, the boss, stalkers who fall

- **Special nights**: `Game.night_kind`, chosen at dusk: night 1 is ordinary; later, 35 %
  are special. `pack`: only dogs, from one side, 1.3x the budget. `horde`: husks and
  tushkanos down the highway from the north and the south, 1.5x. `fog`: forced thick mist
  (`Game.mist_override`), 3 brutes and husks. `siege` (the story's): everything, 1.8x,
  and the bloodsucker. Belov says which at dusk.
- **The bloodsucker** (`assets/m/bloodsucker.glb`, a bip01 rig like the stalkers): hp 900,
  speed 5.5, dmg 28. It fades nearly invisible (a shimmer) while it stalks and shows itself
  to strike; drains health when it grabs. From night 5, a 10 % chance on any night, plus the
  siege and the expedition. Parts: `bloodsucker tentacle` (400).
- **Stalkers fall, they don't die**: at 0 hp a stalker goes down (lies there, groans), and
  `Game.stalker_down` is emitted. By day (05:30-21:00), if Vera is up she walks to each fallen
  stalker, kneels for 8 s and gets them up at 40 % health. If nobody has got them up by the
  next dusk, they die for good. If Vera is down, the player can get her up with a medkit (E).
- **Eyes**: mutants' eyes catch the torchlight (a small emissive glint that shows when lit).
- **Hint**: a few seconds before a group comes, a distant call from its side: emit
  `Waves.coming(dir: Vector3)` for the audio.

## E: defences, weight, stash

- Bought from Kuzmich as `def:` items; built at once at fixed spots by the gates
  (POSTS in world.gd; north gate around (0, -18), east gate around (38, 0)):
  - `def:wire`, barbed wire and hedgehogs across the gate gaps: mutants are 55 % slower
    inside it and take 4 damage a second. 450.
  - `def:mg`, a DShK on its tripod at the north gate. E to man it (view locked to the gun,
    LMB fires, it overheats after 4 s); Tolik mans it at night when you don't. 1800.
  - `def:flares`, 6 tripwire flares on the approaches; a mutant that trips one lights it
    (red light, 25 s, hiss). Used up; buy again to rearm. 300.
  - `def:lights`, a generator: the floodlights are brighter and stay on all night, plus a
    searchlight that sweeps the north approach. 700.
- **Weight**: 30 kg is comfortable; above it you slow down, down to 60 % speed at 45 kg; over
  50 kg no sprinting or jumping; you can't pick anything up that would take you over 60 kg.
  The bag shows kg.
- **Stash**: a metal locker in the bunker by the shop. E opens the bag in stash mode (your
  things | the stash), moving anything both ways. Artifacts in the stash don't irradiate you.

## F: audio

- **Music follows the fight**: the fight layer's volume follows a threat value (mutants alive
  within 60 m, how close the nearest is, your health), fading in over 2 s and out over 8 s.
- **Distant calls** from the side the next group comes from (`Waves.coming`).
- **Radio chatter**: the stalkers at their posts call out real events over the radio:
  contacts with their side, "brute!", "reloading", "man down!" when one falls, "flare up,
  north!", with squelch. Lines in `data/radio.json`, played as subtitles plus live voice when
  on, or a recording if one exists in `assets/vo/`.
- New sounds: anomaly sounds (fire whoosh, electric crackle, vortex hum, acid bubbling),
  bolt clinks, flare hiss, DShK fire, the Heart's pulse. Real recordings only.

## G: visuals

- **Emission**: the sky turns red and pulses, lightning shows silhouettes, a strong wave of
  light passes over the ground as it hits.
- **Night readability**: the muzzle flash lights the surroundings for a frame; tracers on
  some rounds (yours and the stalkers'); flares and searchlights cast real light.
- **Puddles**: wet roads get reflective puddles (screen-space reflections only where wet).
- Anomaly shaders (heat haze, distortion) are A's; G may provide a shared distortion shader.

## H: the map

- **Named places**, registered in `Game.places`:
  - `heli`: helicopter crash in the western forest by the dirt track, burnt trees, two
    burner anomaly spots left free for A, the dead pilot (`dead_stalker` model) and a spot
    for the notebook pickup.
  - `lab`: the school basement: a stair down from the school's ground floor to a corridor and
    two rooms (specimen jars, glassware, cabinet, a desk with Sasha's notes spot), dark.
  - `roof`: a ladder up to the boiler house roof; a crate with an SVD; a radioactive
    container (`rad` 1.5).
  - `depot`: bus depot; a leaking truck (`rad` 2.0).
  - `garages`: the garage rows; a dog den (a lair spot for hunts).
  - `deadwood`: dead trees in the south-west forest (`rad` 0.8).
- **The camp grows**: each new day adds a few props (a laundry line, ammo crates, sandbags,
  trophies), up to day 7.
- **Boarded windows**: each barricade upgrade boards up more ground-floor windows round the yard.
- **The radio table** gets `radio_set` (when it is downloaded) or the existing radio.

## Testing

- Logic: `engine/Godot_v4.7.2-stable_linux.x86_64 --headless --path game --audio-driver Dummy -- --no-llm --no-voice --no-autostart --featuretest=<FeatureName>`
  (about 1.5 minutes; `--selftest` runs the old full test).
- Never launch the game with a window.
