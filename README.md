<p align="center">
  <img src="docs/media/title.jpg" alt="Zone Outpost" width="100%">
</p>

<h3 align="center">Hold the fence. Live till morning.</h3>

<p align="center">
  A first-person survival shooter set in an abandoned Soviet microdistrict inside the Chernobyl Exclusion Zone.<br>
  By day you scavenge, trade and take jobs. By night you hold a stalker outpost against whatever comes out of the forest.
</p>

<p align="center">
  <b>Windows</b> · <b>Godot 4.7</b> · <b>Russian / English</b> · <b>fully voiced</b> · <b>stalkers who talk back</b>
</p>

---

## The pitch

Five stalkers have turned an ordinary courtyard into a fortress. There are wrecked cars and toppled concrete slabs across the gaps, floodlights bolted to the lamp posts, a trader in the yard kiosk and a bunker in the old heating substation. Their radio has been dead for a week.

You come in from the highway at dawn with a dog pack on your heels, and they let you stay.

What follows is a loop that gets tighter every day. Go out into the district and the forest beyond it, bring back what you find, spend it on guns, suits and defences, and be inside the fence by nine in the evening. Then fix the radio, and follow the voice on the other end all the way to the reactor.

<p align="center">
  <img src="docs/media/campfire.jpg" width="49%"> <img src="docs/media/vera.jpg" width="49%">
</p>

## Features

### 🌗 Day and night
- **Days are for the Zone.** Search flats, cellars and abandoned camps for supplies. Take jobs from the stalkers, hunt artifacts in the anomaly fields, and sell everything to Kuzmich.
- **Nights are for the fence.** From 21:00 to 05:30 mutants come out of the forest and down the highway. Some nights are worse than others: a dog pack, a horde along the road, brutes in the fog. And from the fifth night on, something that hunts unseen.
- **Kills don't pay.** Cut up the bodies and sell the parts.
- **Emissions.** When the siren goes, you have about fifty seconds to get under a roof. Afterwards, new artifacts have grown in the anomaly fields.

### 🗺️ A place worth exploring
- **A whole microdistrict:** sixteen blocks of flats, a school, a kindergarten, a boiler house, garages and a bus depot. Every ground floor can be entered. Stairwells lead up to furnished apartments, and every cupboard and crate can be searched.
- **The outlands** past the city: an abandoned **pioneer camp** overrun by snorks, a **derailed freight train** with an army wagon, a **church on the bog** in the village of Dubrovka with a graveyard that doesn't stay quiet, and a **pump house** over a hundred-metre flooded collector where smugglers kept a den.
- **The horizon is real.** The plant and its cooling towers stand in the south-east, Pripyat's high-rises and the Ferris wheel in the north, and the Duga radar is a silhouette to the west.

<p align="center">
  <img src="docs/media/church.jpg" width="32.5%"> <img src="docs/media/collector.jpg" width="32.5%"> <img src="docs/media/village.jpg" width="32.5%">
</p>
<p align="center">
  <img src="docs/media/stairwell.jpg" width="32.5%"> <img src="docs/media/dorm.jpg" width="32.5%"> <img src="docs/media/barricade.jpg" width="32.5%">
</p>

### 🗣️ Stalkers who talk back
- **Five people with their own voices:** Major Belov the commander, Kuzmich the trader, Vera the medic, Grisha "Lantern" and Tolik "Mute".
- **They remember what you did.** A local language model writes their remarks from what actually happened: the crate you emptied, the dog you dropped by the fence, the emission you got caught in. They notice when you come back hurt.
- **Everything is spoken,** in English or Russian: every scripted line, plus improvised speech if your graphics card has room for it.
- **Fallen stalkers aren't dead.** Vera gets them up by day, but anyone still down at the next dusk is gone. If Vera falls, it's on you.

<p align="center">
  <img src="docs/media/chat.jpg" width="49%"> <img src="docs/media/pda.jpg" width="49%">
</p>

### 🔫 Gear
- **Sixteen firearms,** from the Makarov and a sawn-off to the Mosin, the AS Val and the SVD, plus a knife that never runs out.
- **Ten wearable suits,** from a leather jacket to the SEVA and an exoskeleton. Each protects against bullets, claws and radiation differently, and you see your own body wearing it.
- **Artifacts** you take out of the anomalies with your own hand, and throw bolts to find the way through.
- **An artifact belt:** wear up to three artifacts. One slowly heals you, one takes the edge off anomalies, one makes you harder to notice, one lets you carry more.
- **Radiation, weight and a stash:** hot spots, a backpack that slows you down past 30 kg, and a locker in the bunker for everything you can't carry.
- **Defences** to buy for the outpost: guns on the barricades, and steel plates for the bunker door.

<p align="center">
  <img src="docs/media/artifact.jpg" width="49%"> <img src="docs/media/leap.jpg" width="49%">
</p>
<p align="center">
  <img src="docs/media/suits.jpg" width="98%">
</p>

### 🥷 Your way of doing it
- **Stealth:** crouch and stay out of a guard's sight. It grows suspicious before it attacks, a knife from behind is deadly, and a loud gun is heard much further than a quiet one.
- **Ranks,** from Rookie to Legend, earned by surviving nights, kills and jobs. Kuzmich gives better prices to stalkers with a name.
- **Three difficulties,** which you can change at any time.

### 🎬 Atmosphere
- **An opening film** of about two and a half minutes, played live by the engine with real lenses and depth of field. You can skip it.
- **Real-time global illumination, volumetric fog and soft shadows,** with drifting cloud shadows and a warm, worn-out autumn palette.
- **A dark, guitar-and-bass soundtrack** that follows the mood, real field recordings and an outdoor reverb.
- **A story** that starts with a broken radio and ends at the cooling tower of Unit 5.

<p align="center">
  <img src="docs/media/plant.jpg" width="49%"> <img src="docs/media/pack.jpg" width="49%">
</p>

---

## Playing

**Install:** download every file of the [latest release](https://github.com/AlexFedchin/ZoneOutpost/releases/latest) (`ZoneOutpost-…-Setup.exe` and its `.bin` pieces) into one folder and run the `Setup.exe`. It installs for your user only, without an admin prompt. Choose **Without the AI** to skip the 2.4 GB language model.

**From the source:** double-click `Play.cmd`. The first start prepares models and textures, which takes about a minute. To build the installer yourself: `powershell -File dev/release/build.ps1 -Version 1.0.0`.

**Language:** Russian by default. Switch to English under **Settings → Language** at any time.

**Settings:** graphics from Low to Ultra (High is the default), field of view, a frame-rate cap, difficulty, subtitle size and separate volumes, from the main menu or the pause menu. Every key can be changed there too.

**Saving** is automatic: when you pause, at dawn and when you quit. The game never saves during an emission.

### Controls

| Key | Action | Key | Action |
|---|---|---|---|
| **W A S D** | Move | **E** | Talk / search / trade |
| **Shift** | Sprint | **Tab** | PDA (story, missions, map, log) |
| **Ctrl** | Crouch (hold, or toggle in the settings) | **H** | Medkit |
| **Left mouse** | Shoot | **X** | Anti-rad (or vodka) |
| **R** | Reload | **G** | Throw a bolt |
| **F** | Flashlight | **V** | Voices on / off |
| **T** (hold) | Fast-forward time | **Esc** | Pause |
| **1 – 9** | Dialogue choices | **F8** | Report a problem |
| **Space** | Jump | | |

### First-day tips
- Talk to everyone in the yard. Their jobs pay better than random looting.
- Watch the clock: a full day lasts 16 real minutes, and night starts at 21:00.
- The first emission comes on day 1 at 12:30. Know where the nearest doorway is.
- Above 50 kg you can't run. Leave things in the bunker's stash before a long trip.
- A dead mutant is worth nothing whole. Cut it up with your knife and sell the parts.

### What you need
- Windows 10 or 11.
- A graphics card with **8 GB of video memory** is recommended. The game itself needs about 1.5 GB. Improvised speech (the local language model) needs about 3 GB more. Live improvised voices are off by default, because they need another 3 GB.
- Without the language model, the stalkers use written lines. Everything else works the same.

---

## Credits

Zone Outpost is a non-commercial fan project, inspired by the Zone and the games set in it.

Models come from Sketchfab, sounds and music from Freesound and the Sonniss archives, textures from ambientCG and animations from Mesh2Motion. Every author and licence is listed in [CREDITS.md](CREDITS.md).

**For developers:** how the game is built, tested, voiced and translated is in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md). The engine, model and tool downloads are in [REPOS.md](REPOS.md).
