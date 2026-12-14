# TODO (things that could not be done on the laptop)

1. Mark the reports from the 12–14 Dec archive as fixed. They were read from a zip, so `logs/reports/` on the laptop doesn't have them. On the home PC:
   ```
   python dev/logs.py --fix 2026-12-14_06-44-18 2026-12-14_06-45-25 2026-12-14_13-49-04 2026-12-14_13-50-44 2026-12-14_13-51-13 2026-12-14_14-05-07 2026-12-14_14-13-00 2026-12-14_06-36-44 2026-12-14_06-38-52 2026-12-14_06-52-21 2026-12-14_13-59-28 2026-12-14_14-03-07 2026-12-14_14-04-14 2026-12-14_14-01-46 2026-12-14_14-02-19 2026-12-14_13-58-32 2026-12-14_06-41-09 2026-12-14_06-55-53 "Fixed in commits ac49966 and 05452c4 (see the report page)"
   ```
2. Look at the new things in the city with `python dev/hidden.py --shots=<folder>`. The laptop renders without a GPU, so a full city takes many minutes per frame. To check: the holographic dialog during a real conversation, the camp's main-menu PDA in the stalker's hands, the new rust on cars (none on the windows), the boiler house steel stairs, and the radio table under its tarp.
3. Reports 2026-12-12_19-34-26, 2026-12-12_19-34-42 ("some bug": a porch with flat, untextured walls) and 2026-12-14_06-42-10 ("a hole in the building") are all at the entrances of the two 12-floor towers (`_tower` in `world.gd`, model `tower16`). The recessed entrance now has a masonry surround. Front, side and threshold captures on the isolated lot show the gap closed. Verify both towers in the full city before closing these reports. Cameras for all the reported spots are ready: `python dev/hidden.py --views=<absolute path to dev/views/reports_1214.json> --shots=<absolute folder>`. After verification, mark the three reports with `dev/logs.py --fix`.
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
