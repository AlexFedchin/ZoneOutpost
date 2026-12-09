# Zone Outpost: project rules

## Git
- After every change, commit and push to `main` without asking. The remote is `origin`.
- The GitHub repo is public: never commit secrets or private information.
- Keep large downloads and generated files out of git (see `.gitignore`).

## Reporting to the user
- Use Claude artifacts as the primary way to communicate changes, especially visual ones.
- Start every artifact title with the game's title: `Zone Outpost: ...`.
- Give every page the same style, the game's own: build it with `dev/pages/kit.css` and `dev/pages/kit.js`.
- Show visual changes as images with a before/after slider. Capture the "before" images before making the change.
- Every image must open full screen. The kit does this for every `figure.shot` and `figure.compare`.

## Models and textures
- Take all models from Sketchfab. Model something yourself only if you genuinely can't find it.
- The user calls the token `SKETCHFAB_KEY`; the variable actually set on this machine is `SKETCHFAB_TOKEN`. Never print or commit it.
- Use real PBR textures from ambientCG for most things you make yourself.
- Credit what you add in `CREDITS.md`.

## Testing
- Run every game test so that the user can't see or hear anything: no window, no sound.
- Logic tests: run Godot with `--headless`, with `-- --no-llm --no-voice --no-autostart --selftest` after it.
- Screenshots: `python dev/hidden.py --shots=<absolute folder>`. Headless Godot can't render images, so this runs the game on a hidden Windows desktop with audio off.
- Never launch `Play.cmd` or the game normally to test.

## Adding models
1. Add a name and Sketchfab uid to `dev/models/models.txt`.
2. `python dev/models/fetch.py`, then `python dev/models/process.py`, then `play.ps1 -ImportOnly`. Sketchfab allows about 15 downloads every few minutes.
3. Check it: `python dev/hidden.py engine:res://dev/sheet.tscn --out=<folder> --only=<name>`.
4. Place it with `put()` in `world.gd`, then run `python dev/models/credits.py`.

See `REPOS.md` for the plugins and tools, and `docs/godot-reference/` for Godot 4.5-4.7 API changes.
