# TODO

Worked through on the home PC on 15 December 2026 (see the report page for that day). Done: all the reports from the archive marked fixed; the two tower porch reports closed; the boiler house stairs and the camp at work checked on the GPU; the seven new work clips added and used in the camp; the four new voice lines recorded; the self-test and the Story, Jobs, Stash, Defences, Radio, Anomalies, Waves and Titles feature tests pass.

What is left needs your eyes in play. Hidden city captures take about two minutes per frame and often miss the spot, so these are easier to check while playing.

## Still open

1. **Report 2026-12-14_06-42-10 ("a hole in the building")**, at the entrance of the tower near (52, 76). Lit captures at 11:00 and 16:00 show no hole, but the camera doesn't face the entrance squarely. Walk up to it, then run `python dev/logs.py --fix 2026-12-14_06-42-10 "..."`.
2. **Knife, reverse-grip downward stab** (`KNIFE["hammer"]` in `viewmodel.gd`): in some frames the blade hides behind the fist, and in one the thumb sticks up. The other knife moves and the bolt throw look right.
3. **Mosin**: its bolt handle shows large and close at the bottom right, in the normal and in the lowered pose. It's the model's own handle, seen from very close. Say if it bothers you, and the rifle can sit further from the eye.
4. **Camp jobs never seen in a capture**: push-ups and crouching by the tents (hidden by the grass), chopping at the firewood (4.6, 24.9), and the crate spot, which moved 0.35 m back. Watch them in a day at the camp. `sitting-writing` is baked but unused: it needs a seat at the radio table.
5. **Play-only checks**: eating (H) and vodka (X), the H/X pickers and right click in the backpack, an old save (the pistol moves to place 3), Q and the wheel; clicking on the PDA (side quests, map buttons, zoom and drag, sliders); the PDA at a narrow window and by the campfire; head bob on and off; how dog hits feel; a stalker laying the rifle down and picking it up.
6. **Not captured yet in the full city**: the acid pool at (-98, 89) seen from above (no square blocks), the balconies of Blocks 14, 16 and 18 at dusk, the trolleybus wires at x 72..100, leaf drifts in rain, cloud shadows, rain splashes and puddle rings, the flashlight at night in mist, and footprints on wet asphalt.
7. **Navigation**: the three routes that fail in the 103-room test (Tower 2 living room and two Block 3 kitchens), and Tolik arriving late during an emission.
8. **Dev tools**: in a views file, an emission view leaks its red tint into the next view; `camp_menu.tscn` writes no picture with `--campshot=`; the old minimap triangulation, skin and null-material errors still show in the self-test.
9. **The trip to the plant** mission ("End it") has never been run.
10. **Suits (16 Dec)**: look down after changing suits in the backpack: your legs should be the suit you wear (not seen in a capture on Ubuntu). Also check how the exoskeleton (70 %) and the early leather jacket (10 %) feel against dogs and husks.
11. **The opening film (16 Dec)**: start a new game and watch it once with sound. All its lines are recorded now, and every shot was polished on Windows renders (see the report page "the opening film, voiced and polished"). Still to judge by ear: the music levels (the drone, the riff when you turn on the dogs, the theme from the gate on), whether the newbie's shouts sound panicked enough, Belov's long speech against the music, the slow-motion leap and the title hit. By eye: the High look with real depth of field, and holding Space/Enter/Esc to skip. Open choices from the review: the blood reads as black pellets in the slow-motion kill, the newbie wears the bandit balaclava, and the gate shot has the stalkers standing in the open. It plays once per new game; turn it off under Settings, "Opening film".

## Outlands overhaul (18 Dec): check on the PC

Everything below was written on the Ubuntu laptop **without a single render** (the full map needs ~19 GB there), so none of it has been seen yet. For before/after shots, `373f58c` is the last commit before the overhaul. Every view is a line for a `dev/views/*.json` file (`python dev/shoot.py <file> <folder>`). When something is wrong, say which numbered item and what you saw.

### A. Ground cover and weather (`world.gd` _grass and the `_site_*` helpers, `weather.gd`, `main.gd` _update_sky, `mood.gd`)
1. **The bog round the church** (6:00 and 19:00, from (-118, 1.7, 214) and (-150, 1.7, 252), looking at the church): sedge, tussocks and rushes, **no ferns** within ~50 m of the church; reeds and cattails ring the water; large dark moss stains on the ground. Wrong if ferns still carpet it, or plants stand in the water.
2. **Bog mist** (same views, High or Ultra): a low white mist over the bog at dawn and dusk, thin at noon. Wrong if the ground at your feet greys out (Godot's height fog doesn't fade with distance) or if it's visible on Low/Medium (volumes are meant only for High and Ultra; the distance fog still thickens a little on all settings).
3. **Weeds round ruins** (14:00 from (-162, 1.7, 199) to the church walls; 10:00 from (-181, 1.7, -180) to the camp barrack; 15:00 from (-100, 1.7, 160) in Dubrovka): dense tall weeds within ~6 m of walls. "Nettle" is a dark tinted lettuce-like plant, "burdock" a scaled-up plantain, "willowherb" pink-purple tinted plume stalks. **The willowherb colour is a guess**: say if it reads brown or fake.
4. **Camp alleys** (13:00 from (-156, 1.7, -163) looking south): tall grass along the asphalt and young birches 2.6–4.2 m back from it; the alleys themselves clear.
5. **Rail bed** (12:00 from (201, 1.7, -120) looking south): nothing grows within ±4.6 m of the line's middle (x = 205); sparse dry grass and weeds beyond.
6. **Each place's own air** (walk in from 100 m away; it should fade in over ~50 m, not switch): dust haze round the wreck (17:00 from (198, 1.7, 10)), a greyer, less colourful sky and grading at the camp, a cold damp haze at the pump house (6:00 from (62, 1.7, -95)). Wrong if a place looks badly washed out, or the change pops.
7. Performance: the self-test log line `[world] grass:` should be ~229–235 k (was 233,648), and a new line `[world] outland places: ...` gives the plant and pool counts.

Views: `dev/views/outlands_air.json`.

### B. New sounds (`game/assets/sfx`, credited)
1. **pioneer_song** (the camp loudspeaker at night): a children's choir singing the Cossack lullaby (Lermontov's words), French then Russian; the agent kept the second half, which should be the Russian part, but couldn't listen to confirm. It's made worn (loudspeaker band, wow, crackle, echo). If it sounds wrong or French, the CC0 alternative is Freesound 350355, a brass band playing a medley of Russian songs, which is a one-line swap in `dev/audio/build.py`.
2. **bittern** holds three booms (that's how the bird calls); say if one is better.
3. By ear in play: crows near the church and the wreck, frogs on the bog, wind in the wires, pigeons when you first enter the church, the electric hum in the drowned collector, big drips in the tunnel. None should be louder than the nearby ambience.
4. The swing creak was dropped on purpose (no metal creaks in the game).

### C. Pump house and collector (`outlands.gd` _pump_set, _collector, _pump_dress, the `_coll_*` helpers)
Assumes the ground over the collector is at y ≈ 0 (floor -5, eye level underground -3.3).
1. **Pumps** (14:00, torch; from (63.0, -3.3, -128.4) to (59.6, -3.9, -122.8)): matt dark green-grey pumps flaking to rust, an oil ring under each, a flanged pipe down into the floor, red valve wheels, gauges facing the aisle, a warm caged wall lamp at y -1.6, a cable tray at x 61.6. Wrong if the pumps are still pink, white or shiny, a pipe runs through the pump body or a wall, or a gauge faces the wall. **The agent guessed** which end of the model is motor and which pump.
2. **Upstairs pump** (13:00 from (61.8, 1.7, -116) to (60, 0.6, -124.8)): the same paint and fittings; no pipe poking through the west wall (x 58.5).
3. **Stair well** (12:00 from (63.4, -3.3, -127.8) looking up the stairs): a cool beam of daylight down the stairs, a flickering green-white pendant about 3.6 m up. Wrong if it's dark at noon, or light leaks through the floor elsewhere.
4. **Tunnel** (14:00, torch; from (63.5, -3.3, -130.5) looking north): pools of lamp light with dark gaps, vertical wet streaks, white salt crust at the wall tops, glossy puddles, graffiti (`К ЛЮКУ →`). Wrong if the streaks run horizontally (the decal axis is swapped in `_coll_wall`), stains are on the ceiling or floor, or the light is flat. The old `КРОТ ←` now reads `КРОТ →` (it pointed away from the den).
5. **Vents** at z -152, -176, -226 (12:00 and 23:00): a glowing slatted grille in the ceiling with a faint beam and a puddle under it; dim at night. Above ground, the concrete vent stacks now stand over them at x 62.1.
6. **Sleeping niche** (from (62.6, -3.3, -140.5) to (66.5, -4.0, -146)): a new opening in the east wall, a mattress, sleeping bag, tins and a candle stub, the sign `ГОСТИНИЦА У КРОТА`. Wrong if the wall is closed, things float, or it rains inside.
7. **Drowned stretch** (from (63.5, -3.3, -174.5) to (63.6, -4.5, -188.5)): dark water with random blue flashes and sparks skating over it, a hanging cable sparking at z -182, a body mostly under water, the electric hum. Wrong if there are no sparks, or the body sits above the water or under the floor. **Face down is a guess.**
8. **Krot's den** (from (60.6, -3.3, -163.5) looking west): his lantern flickering, candles on the table and the crate, a stove glowing at (55.4, -158.75). Wrong if candles float or the stove faces the wall.
9. **Hatch from outside** (11:00 from (63.5, 1.7, -252.5) to (63.5, 0.2, -243.5)): a 0.9 m concrete collar with a lip, a half roof with an air pipe, one steel leaf lying on the ground and the other upright with `НЕ ЗАКРЫВАТЬ!`, stencils, leaves on the steps. Wrong if a leaf cuts deep into the ground or there's a gap under the collar.
10. **Hatch from below** (from (63.5, 1.7, -248.3) looking down the steps): staples on the east wall, leaves lying on the treads. **Walk up and out: no head bump** under the roof.
11. **Smugglers' yard** (15:00 from (61, 1.7, -108) to (67, 0.6, -111)): a burn barrel with cigarette ends, a tarp over crates, the board `НЕ ВХОДИТЬ — КРОТ` by the door. Wrong if the tarp floats or is buried, or the board is inside the wall.
12. **Torn fence** (from (58, 1.7, -141) looking north): the panel at x 55.8–61.2 lies flat, outward, the panels either side sag, and a dirt path runs through the gap. **Walk through it.**
13. Performance underground: there are 6 shadowed lights and a 0.05 s timer that runs only while you're near the collector. Watch the frame rate in the tunnel.
Views: `dev/views/outlands_collector.json`.
