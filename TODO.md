# TODO

Worked through on the home PC on 15 December 2026 (see the report page for that day). Done: all the reports from the archive marked fixed; the two tower porch reports closed; the boiler house stairs and the camp at work checked on the GPU; the seven new work clips added and used in the camp; the four new voice lines recorded; the self-test and the Story, Jobs, Stash, Defences, Radio, Anomalies, Waves and Titles feature tests pass.

What is left needs your eyes in play. Hidden city captures take about two minutes per frame and often miss the spot, so these are easier to check while playing.

## The big round (26 Dec): needs your eyes in play

1. **Release 1.0.0 has no ending**: the trip to the plant didn't load in it. A new release is needed. `dev/release/build.ps1` is missing from this PC because Avast deletes it: add an exception, then `git checkout dev/release/build.ps1`.
2. **Stealth**: whether guards notice you at a fair distance (crouched behind: never; walking behind: about 4 m; crouched in front: about 12 m; walking in front: about 20 m), and whether the knife from behind feels right.
3. **Belt, ranks, difficulty**: whether the artifacts' effects and the discount (up to 16 %) are too strong, and how Easy and Hard feel.
4. **Dogs** now come at you from the sides.

## Still open

1. **Report 2026-12-14_06-42-10 ("a hole in the building")**, at the entrance of the tower near (52, 76). Lit captures at 11:00 and 16:00 show no hole, but the camera doesn't face the entrance squarely. Walk up to it, then run `python dev/logs.py --fix 2026-12-14_06-42-10 "..."`.
2. **Knife, reverse-grip downward stab** (`KNIFE["hammer"]` in `viewmodel.gd`): in some frames the blade hides behind the fist, and in one the thumb sticks up. The other knife moves and the bolt throw look right.
3. **Mosin**: its bolt handle shows large and close at the bottom right, in the normal and in the lowered pose. It's the model's own handle, seen from very close. Say if it bothers you, and the rifle can sit further from the eye.
4. **Camp jobs never seen in a capture**: push-ups and crouching by the tents (hidden by the grass), chopping at the firewood (4.6, 24.9), and the crate spot, which moved 0.35 m back. Watch them in a day at the camp. `sitting-writing` is baked but unused: it needs a seat at the radio table.
5. **Play-only checks**: eating (H) and vodka (X), the H/X pickers and right click in the backpack, an old save (the pistol moves to place 3), Q and the wheel; clicking on the PDA (side quests, map buttons, zoom and drag, sliders); the PDA at a narrow window and by the campfire; head bob on and off; how dog hits feel; a stalker laying the rifle down and picking it up.
6. **Not captured yet in the full city**: the acid pool at (-98, 89) seen from above (no square blocks), the balconies of Blocks 14, 16 and 18 at dusk, the trolleybus wires at x 72..100, leaf drifts in rain, cloud shadows, rain splashes and puddle rings, the flashlight at night in mist, and footprints on wet asphalt.
7. **Navigation**: the three routes that fail in the 103-room test (Tower 2 living room and two Block 3 kitchens), and Tolik arriving late during an emission.
8. **Dev tools**: in a views file, an emission view leaks its red tint into the next view; `camp_menu.tscn` writes no picture with `--campshot=`; the old minimap triangulation, skin and null-material errors still show in the self-test.
9. **The trip to the plant** ("End it") now loads and passes its test with both endings (26 Dec). Play it once yourself: the pace of the way, the mutants, the choice at the Heart.
10. **Suits (16 Dec)**: look down after changing suits in the backpack: your legs should be the suit you wear (not seen in a capture on Ubuntu). Also check how the exoskeleton (70 %) and the early leather jacket (10 %) feel against dogs and husks.
11. **The opening film (16 Dec)**: start a new game and watch it once with sound. All its lines are recorded now, and every shot was polished on Windows renders (see the report page "the opening film, voiced and polished"). Still to judge by ear: the music levels (the drone, the riff when you turn on the dogs, the theme from the gate on), whether the newbie's shouts sound panicked enough, Belov's long speech against the music, the slow-motion leap and the title hit. By eye: the High look with real depth of field, and holding Space/Enter/Esc to skip. Open choices from the review: the blood reads as black pellets in the slow-motion kill, the newbie wears the bandit balaclava, and the gate shot has the stalkers standing in the open. It plays once per new game; turn it off under Settings, "Opening film".

## Outlands overhaul (18 Dec): checked on the PC

All 53 views in `dev/views/outlands_*.json` were rendered on the PC (the self-test passes: grass 231 k, 8 bog pools). Fixed (see the report page "outlands checked on the PC"): the cattail pack's comb of bare stalks that stood in the bog like fence stakes, plants on the boardwalks, the scan's slivers over the church roof's hole (now broken brick), the vent shafts that showed as white sheets in the tunnel, the pumps floating 0.5 m over their plinths, grass inside the hatch, the lime acid pool, the camp asphalt's green cushion look, weeds brighter than everything else, the mosaic (it sank into the canteen's wall; it now stands on a wall of its own), and the loudspeaker song (cut to its Russian verse; the old cut began in French). Four views stood in the wrong place (inside the gondola, under the ground at the crossing, behind a hut) and were moved.

Looked right: mist at dawn, each place's air, the rail bank and halt, the crash, the hot gondola (wheels on the rails, signs, the dead soldier), the army wagon, the cross and its towels, the gate, the graves, the fallen tree, the church door, the office tower with its clock, the swings, the plywood pioneer, the stage, the dormitories and canteen inside, the collector's tunnel lighting, the hatch and the smugglers' yard.

Still needs you in play (stills can't show it):
1. **By ear**: the bittern's three booms (say if one is better), crows at the church and the wreck, frogs, wind in the wires, pigeons in the nave, the hum and drips in the collector, the loudspeaker (song at night, static by day). None should be louder than the ambience nearby.
2. **Walking**: through the torn fence by the pump house, up and out of the hatch (no head bump), across the level crossing (no step), up the army wagon's ramp, gravel footsteps on the bank, the camp alleys and doors (new trunks and lamp colliders), round the new mosaic wall.
3. **Moving things**: that crows fly forwards (church and wreck), the vortex shimmering only in the fountain's bowl, the towels stirring, Krot's lantern flickering, the sparks over the drowned stretch.
4. **Settings**: no bog mist on Low/Medium; the frame rate in the collector's tunnel.
5. **Models**: park and road lamp, piano and rat are now Sketchfab models (streetlamp, piano, rat). Still box-built, say which should get real models: bugle and drum, hatch lid, coal heap, coupler, telegraph pole, gas mask, pigeon, lilac, and real willowherb, burdock, nettle, sedge and birch sapling. Defences (hedgehog, wire coil), benches and the playground (slide, carousel, swings) already use models.
