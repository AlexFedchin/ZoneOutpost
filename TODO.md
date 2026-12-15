# TODO (things that could not be done on the laptop)

1. Mark the reports from the archive `open_reports_2026-12-15.zip` as fixed. They were read from the zip, so `logs/reports/` on the laptop doesn't have them. (The command written here before had 14 Dec dates on the 13 Dec reports, so it missed them.) On the home PC:
   ```
   python dev/logs.py --fix 2026-12-13_13-49-04 2026-12-13_13-50-44 2026-12-13_13-51-13 2026-12-13_13-58-32 2026-12-13_13-59-28 2026-12-13_14-01-46 2026-12-13_14-02-19 2026-12-13_14-03-07 2026-12-13_14-04-14 2026-12-13_14-05-07 2026-12-13_14-13-00 2026-12-14_06-36-44 2026-12-14_06-38-52 2026-12-14_06-41-09 2026-12-14_06-55-53 "Fixed in commits ac49966, 05452c4 and d062270 (report page for 14 Dec)"
   python dev/logs.py --fix 2026-12-14_06-52-21 2026-12-14_18-09-08 2026-12-14_18-09-46 2026-12-14_18-16-51 2026-12-14_18-18-23 2026-12-14_18-19-07 2026-12-14_18-19-48 2026-12-14_18-20-20 2026-12-14_18-21-05 2026-12-14_18-22-33 2026-12-14_18-23-29 2026-12-14_18-23-41 2026-12-14_18-23-53 2026-12-14_18-26-46 2026-12-14_18-27-22 2026-12-14_18-27-40 "Fixed in commits ebf4e53, 889d579 and 45552e9 (report page for 15 Dec)"
   ```
2. Look at the new things in the city with `python dev/hidden.py --shots=<folder>`. The laptop renders without a GPU, so a full city takes many minutes per frame. To check: the holographic dialog during a real conversation, the camp's main-menu PDA in the stalker's hands, the new rust on cars (none on the windows), the boiler house steel stairs, and the radio table under its tarp.
3. Reports 2026-12-12_19-34-26, 2026-12-12_19-34-42 ("some bug": a porch with flat, untextured walls) and 2026-12-14_06-42-10 ("a hole in the building") are all at the entrances of the two 12-floor towers (`_tower` in `world.gd`, model `tower16`). The recessed entrance now has a masonry surround. Front, side and threshold captures on the isolated lot show the gap closed. Verify both towers in the full city before closing these reports. (15 Dec: the isolated lot, `res://dev/lots.tscn --only=tower2`, shows the entrance closed too.) Cameras for all the reported spots are ready: `python dev/hidden.py --views=<absolute path to dev/views/reports_1214.json> --shots=<absolute folder>`. After verification, mark the three reports with `dev/logs.py --fix`.
4. Check the two map fixes made blind on the laptop with the same cameras: the boiler house steel stairs (now real treads, report 06-41-09) and balconies that now collide (report 06-55-53, Block 10; all balconies and porches of the khrush2/panelka/panelapt/tower16 facades that stick out of the building's box, from 0.15 to 3 m up, now collide).
5. The camp at work (commit 458823c, `JOBS` in `npc.gd`) was checked only in the self-test and on the models one by one, never in the real camp. Watch a day in the camp with `python dev/hidden.py --shots=<folder>`, or in play. Check that:
   - people stand at the crates, gas bottles, gate barricades and radio table, face them, and don't stand inside the props;
   - the ones cleaning a rifle sit on the ground by the fire without sinking into it, and the rifle lies across the knees;
   - two people chatting face each other;
   - they leave their jobs at dusk and for an emission.
6. New work clips weren't added (hammering, pickup-table, crouch-idle, pushup, chop-wood, interact, sitting-writing are in `tools/anim/human`). `dev/anim/bake.py` needs numpy, which the laptop's Python lacks (and it has no venv/pip). On the home PC: add them to `dev/anim/clips.txt`, run `python dev/anim/fetch.py`, then use them in `CLIPS` (`person.gd`) and `JOBS` (`npc.gd`), e.g. hammering at the barricades, pickup-table at the crates, push-ups by the tents.
7. Knife (`_grip_turn` in `viewmodel.gd`): the knife now stays in the fist and the arm turns. Check in play, with your eyes, every move: forehand, backhand, downward cut, thrust, gut stab, and the downward stab in the reverse grip. In the downward stab the fist drops below the screen as it hits, so the blade is seen only on the way up; raise the strike's hand keys in `KNIFE["hammer"]` if that looks wrong. The bolt throw also goes through `_grip_turn`: check that it still looks right.
8. The gun lowered in the bunker (`RELAX` in `viewmodel.gd`) was tuned on the AK, SVD, PM and knife in `dev/hands.tscn` only. Check the other guns (shotguns, Mosin, Val, PPSh, the revolver), and that it lowers and comes up smoothly on the bunker stairs.
9. Things to try in play that only the self-test checked:
   - Eat a can of food (H, with food picked): you hear `eat.ogg` and get 25 health over 4 s.
   - Drink vodka (X, with vodka picked).
   - The H and X pickers and right click in the backpack.
   - A save from before this change: the pistol should move to place 3.
   - Q and the wheel going round three guns and the knife.

## Visual pass, 14 December 2026

### Full map and GPU checks

- The laptop used Mesa software rendering. Capture the six matched weather views and four detail views with `python dev/hidden.py --views=<absolute path to dev/views/outpost.json> --shots=<absolute folder>`. Compare Low and High against c1f9f85 with the same resolution and warmed shaders. Record frame times, draw calls and video memory, especially around the camp and apartment fittings.
- Check shadow contact, window beams, dust, rain reflections, anomaly ripples and frost, and legibility at night through the gameplay camera. Check the visual result of each effects switch separately. All eight combinations survived a headless save and reload test. Inspect backpack, barter and settings on the in-game PDA at small resolutions.
- Watch a day change, high wind and an emission. Check the birds, vegetation, curtains, laundry, signs, paper, breath, smoke and indoor dust in motion. Check remaining apartments and school text for clipping. Isolated captures covered the drawing in Block 2 and the phone and fallen chair in Block 4. Verify camp growth and the generator cable on uneven ground. Repeated growth through day seven passed a headless check.
- Investigate the three remaining navigation failures in the 103-room test (Tower 2 living room and two Block 3 kitchens). The baseline also failed these routes. All shelter and camp job destinations now pass. Check intermittent late arrivals by Tolik during the emission.
- Verify a clean asset import on the target machine. The isolated Linux import used texture path fallbacks. Terrain3D and Effekseer lack Linux binaries here. Investigate existing minimap triangulation, skeleton and shutdown material errors and the UI capture's ObjectDB leak warning.
- Check the new upper balconies, door leaves and murals at oblique angles in the city, including Block 16. Look for intersections between nearby scenery, sloped garage thresholds, tyre weeds and the leaning barricade sheets. Check foliage fade at distance.
- Rerun the complete silent headless self-test after the final prop adjustments. An earlier run reached the end. The later run reached the camp simulation before interruption. Capture a close view of garage gravel with the district scene’s --detail option on the GPU machine. The comparison page includes the wider garage view.
- Check weathered signs and paper in the full city at dusk, especially the shop prices, stairwell plates and school chalk. The isolated material checks used simplified walls and lighting to stay within the memory budget.

## Realism pass, 14 December 2026

The laptop renders with software Vulkan (llvmpipe), so these were checked only on a small test lot (`res://dev/realism.tscn`, see the report page). On the GPU machine, play or use `python dev/hidden.py --shots=<folder>`:

- **Cloud shadows** (`cloud_shadow.gdshader`, `Weather.make_clouds/place_clouds`): watch them drift on a clear and on a cloudy day. Check their size and speed, that they don't flicker or show a dither pattern at a distance, the cost per cascade, and that they disappear at dawn and dusk (sun below about 8°) and during an emission.
- **Rain splashes** (the rain's sub-emitter in `weather.gd`): the stills were too small to show them. Check that they appear on the ground and on roofs, not indoors, and the cost in a storm.
- **Raindrop rings in puddles** (`rain_rings` in `ground.gdshader`): check them in motion in rain, close to the camera.
- **Flashlight** (`Player.make_flashlight`, hot spot plus spill, energies 2.4 / 1.0, fog 2.5 / 0.8): the final values were never rendered. Check at night in mist and indoors that the hot spot stands out and the beam isn't too bright near the camera. If it doesn't work, try a `light_projector` texture.
- **Footprints** (`player.gd _footprint`, `fx.gd footprint`): check that they show on wet asphalt (tint 0.16, strength 0.65) and don't creep up grass blades.
- **Aiming blur** (`aim` in `lens.gdshader`) and **muzzle-flash shadows** on High and Ultra: check how they look and what they cost. No GPU capture of aiming was made.
- **Head bob, landing dip and breathing** (`player.gd _head`): the self-test checked them only in numbers (walking 2.2 cm, sprinting 3.3 cm, landing 2.4–5 cm). Play with them on and off (Settings → Head bob).
- **Balconies** (`_balconies` in `world.gd`): look at the dressed balconies of Blocks 6, 8, 10, 14, 16 and 18 and the Khrushchyovka in the full city. Check that nothing floats or clips, and check the wood cladding's colour at dusk.
- **Trolleybus wires** (`_trolley_wires`): walk the main street. Check the new poles against the curbs and lamp posts, the snapped spans at x -96..-58 and 72..100, and the wires at a distance (aliasing).
- **Leaves and wall feet** (`litter` in `ground.gdshader` and `ground.gd`): check the drifts along every block and under the yard birches in the full city, at dusk and in rain.

## Story mission tracking, 15 December 2026 (done on the laptop; to check on the home PC)

Every story step is now a mission (`missions()` in `story.gd`): always in the top left corner (orange, a rhombus per mission), on the minimap and the PDA map, and in the PDA's new MISSIONS tab with "the story so far". The self-tests (`--featuretest=Story`, `--featuretest=Jobs`) pass; the HUD and PDA were captured only in the stand-in scene `res://dev/missions.tscn`.

- **Record the new lines.** Belov's arrival briefing and Newbie's question ("I'm new here. What is this place?", `arrival_ask`/`arrival` in `data/story.json`) have no recording yet, so they are spoken live or shown as text. The money is now credits (K), so two of Kuzmich's lines changed and need recording again: "Ah, a pleasure! Here are your credits, my friend." (`story.json`, `done`) and "...Six hundred credits, no questions asked." (`dialogue.json`). On Windows: `python voice/bake_vo.py list`, then `record` and `pick` (VoxCPM2 and Whisper need the GPU machine).
- **Play the start of a new game** in the full city: day 1 has only the arrival mission (report to Belov, hold the first night); Belov's radio job comes at the first dawn. Check that the pace feels right and the corner list stays readable over the real minimap, in daylight and at night.
- **The radio job's crates.** Taking a story job that needs things from the flats (the radio job) now puts them into the nearest unsearched crates outside the camp, so the mission has a point on the map. Check in the real city that the marked crate is reachable and that it leads to a flat near the square.
- **The radio message** now plays only when you are within 40 m of the radio between 20:00 and dawn (`LISTEN_R` in `story.gd`). Check that standing at either gate during the first waves counts.
- **The trip to the plant** has its own mission ("End it", checkpoint by checkpoint, then the Heart and Sasha's PDA: `missions()` in `expedition.gd`). Not run: check it on the trip.

## The horizontal PDA, 15 December 2026

The PDA is now the horizontal model (`pda_h`, `PropUi.pda()`), with every page laid out for its 1280 x 734 screen, the carried weight and your credits in the two strips under the screen. On the laptop it was checked in `res://dev/missions.tscn` and one main-menu shot only.

- **Look at it on the GPU machine**: in play (Tab, M), at 16:9 and at a narrow window (the distance in `Hands._place("pda_up")` is worked out from the screen's aspect), and by the campfire (`board.transform` in `camp.gd`): it must not hide the stalkers and must be readable.
- **Clicking** on the PDA: the missions' side quests, the map's buttons, wheel zoom and dragging, the settings sliders. Only drawing was checked.


## Reports from the evening of 14 December, fixed on 15 December (to check on the home PC)

Fixed on the laptop and checked on single buildings in `res://dev/lots.tscn` (software rendering), not in the full city. See the report page for 15 Dec.

- **Acid pool "clear blocks"** (report 18-22-33): the pool's noise used a `sin()` hash, which loses precision on a real GPU far from the map's middle (the pool is at -98, 89), so the scum turned into squares. The acid, burner and lens shaders now use a hash without `sin()`. Software rendering can't reproduce the fault: look at the same pool on the GPU.
- **Radiation noise** (06-52-21, 18-22-33): it now starts at 0.05 rad/s and is strong at 1.5 rad/s (`mood.gd`), and the specks are sized for a 720-line screen. Check that it reads well at 2560 x 1080, and isn't too much at the city's usual 0.1–0.2 rad/s.
- **Dogs' hit box** (18-18-23): taller and longer (`monster.gd`). Check in a fight that the hits feel right, and that dogs still get under and over things on their way.
- **AS Val** (18-16-51): sights and grip re-measured in `dev/hands.tscn` (`--do=val:aim`). Check in play at your own FOV and screen shape.
- **Stalkers kneeling at work** lay the rifle on the ground by the right knee and pick it up when they stand (`LAID` in `person.gd`). Watch one go down and get up: the rifle moves on its own between the back and the ground.
- **Facade collision**: only the parts of a facade model outside the building's box collide now (`_outside_box` in `world.gd`). That fixed Tower 2's invisible walls. Walk along the porches and balconies of the khrush2, panelka, panelapt blocks and both towers: nothing should be walk-through that wasn't before.
- **Fake rooms** behind the window holes start above the ground floor now. Look at the ground floors of all the blocks from outside: where a facade has real ground-floor windows you now see the plain wall behind them.
- **Stairwell plates**: on the wall over the door for panelka blocks (Block 6, 14, 16, 18, the Khrushchyovka), on the vestibule's front for khrush2 and panelapt (as before), beside the door for the towers. Check every entrance.
- **The Palace of Culture is gone** (18-26-46: no collision, blurry, empty). The forest grows on its lot now. Look at the view east over the highway. If you'd rather have it back as a real place, it needs an interior, real collision (the model is 52 m long), sharper textures (`process.py` reduces it a lot), loot and a reason to go there.
