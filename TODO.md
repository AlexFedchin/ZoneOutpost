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
11. **The opening film (16 Dec)**: start a new game and watch it once with sound. Checked on Ubuntu only in silent, low-quality frames. To judge by ear: the music levels (the drone, the riff when you turn on the dogs, the theme from the gate on), the radio voices, Belov's long speech against the music, the slow-motion leap and the title hit. To judge by eye: the High look with real depth of field, and holding Space/Enter/Esc to skip. It plays once per new game; turn it off under Settings, "Opening film".
