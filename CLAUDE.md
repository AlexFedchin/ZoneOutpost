# Zone Outpost: project rules

## Git
- After every change, commit and push to `main` without asking. The remote is `origin`.
- The GitHub repo is private, and the game is only for the user's own entertainment. Still never commit secrets.
- Keep large downloads and generated files out of git (see `.gitignore`).

## Reporting to the user
- Use Claude artifacts as the primary way to communicate changes, especially visual ones.
- Start every artifact title with the game's title: `Zone Outpost: ...`.
- Give every page the same style, the game's own: build it with `dev/pages/kit.css` and `dev/pages/kit.js`.
- Show visual changes as images with a before/after slider. Capture the "before" images before making the change.
- Every image must open full screen. The kit does this for every `figure.shot` and `figure.compare`.

## Delegation (saves tokens)
The main session plans, decides, debugs, reviews and commits. Use the agents in `.claude/agents/` without asking:
- `scout` (Haiku): questions that need more than about 300 lines of reading.
- `tester` (Sonnet): checks that need several runs or more than about six images.
- `model-scout` (Sonnet): every Sketchfab search.
- `builder` (Sonnet): large or repetitive edits that can be fully specified, and report pages.

Rules:
- Do it yourself if it takes one or two small tool calls, or if explaining it is as long as doing it.
- Never repeat an agent's work to check it. Review `git diff`, or the one image or line that matters.
- Give each agent the goal, the files and how to tell it's done. Ask a running agent follow-ups with SendMessage instead of starting a new one.
- Save time: run independent agents in parallel in the background. Never run two that edit the same files.
- If an agent fails twice, do it yourself.
- Subagents never commit or push; this overrides the Git section.
- Look at several screenshots as one sheet (`python dev/contact.py <folder>`), and open full size only where detail matters.
- When a task is done and the next one is unrelated, suggest `/clear`: a long session re-reads everything on every call.

## Models and textures
- Take all models from Sketchfab. Model something yourself only if you genuinely can't find it.
- Listings that look ripped from a game (such as S.T.A.L.K.E.R.) are fine: don't reject them for that. Good source: https://sketchfab.com/3dmodelsst/models
- The user calls the token `SKETCHFAB_KEY`; the variable actually set on this machine is `SKETCHFAB_TOKEN`. Never print or commit it.
- Use real PBR textures from ambientCG for most things you make yourself.
- Credit what you add in `CREDITS.md`.

## Sounds and music
- Freesound API key: the variable `FREESOUND_KEY`. Never print or commit it. Use only the API; don't scrape the site.
  - Windows: a user variable. If the shell doesn't have it: `powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('FREESOUND_KEY','User')"`.
  - Ubuntu: exported in `~/.profile`, which is read only at login. If the shell doesn't have it: `source ~/.profile`, or restart VS Code.
- More recordings: the user's SFX library in `F:/Музыка/SFX` (Sonniss zips). Don't synthesize a sound unless no real one exists.
- The user disliked the AI-generated music: use real music found online, dark and moody (guitar riffs, heavy bass, S.T.A.L.K.E.R. mood).

## Testing
- Run every game test so that the user can't see or hear anything: no window, no sound.
- Logic tests: run Godot with `--headless`, with `-- --no-llm --no-voice --no-autostart --selftest` after it.
- Screenshots: `python dev/hidden.py --shots=<absolute folder>`. Headless Godot can't render images, so this runs the game on a hidden Windows desktop with audio off.
- Never launch `Play.cmd` or the game normally to test.
- Effects (anomalies, bullet hits, the radiation screen) on their own: the scene `res://dev/fxlab.tscn` with `-- --out=<folder> [--only=burner,electro,acid,vortex,impact,rad]`. On Ubuntu, run the Linux Godot in `engine/` under `xvfb-run` with `--audio-driver Dummy`. It takes about a minute, even without a GPU.

## The player's logs
- The game records every session in `logs/`, and F8 in the game saves a report (screenshot, state, the user's words) in `logs/reports/`. When the user mentions a report, a problem in the game or the difficulty, run `python dev/logs.py` first.
- `dev/logs.py` lists only open reports. As soon as a report is fixed, always mark it: `python dev/logs.py --fix <folder>... "what was done"` (writes `fixed.txt`; `--all` lists the fixed ones too).

## Animations
- Clips come from Mesh2Motion (CC0): 250 for people, 20 for four-legged animals. No account or manual download needed.
- To use another clip: add its name to `dev/anim/clips.txt`, run `python dev/anim/fetch.py` (downloads once, then bakes into `game/assets/anim/`), and play it with `motion.idle()`, `go()` or `act()` (`motion.gd`). Names are in `tools/anim/human` and `tools/anim/fox`.
- Clips from other animals are written `source:clip` (wolf, infernal, hound). To add a source, map its bones in `OTHERS` in `dev/anim/bake.py`.
- The snork can also play human clips, as `man:<clip>` (it rears up).
- People, husks and brutes are `Person`; dogs, snorks and tushkanos are `Beast`. A new model needs only its bone names in `RIGS`/`KINDS`.
- Look at clips on our models: `python dev/hidden.py engine:res://dev/anim.tscn --out=<folder> --do=bandit:rifle-idle,dog:run`.
- Film the mutants and stalkers in action: `python dev/anim/film.py <folder>`.

## Adding models
1. Add a name and Sketchfab uid to `dev/models/models.txt`.
2. `python dev/models/fetch.py`, then `python dev/models/process.py`, then `play.ps1 -ImportOnly`. Sketchfab allows about 15 downloads every few minutes.
3. Check it: `python dev/hidden.py engine:res://dev/sheet.tscn --out=<folder> --only=<name>`.
4. Place it with `put()` in `world.gd`, then run `python dev/models/credits.py`.

See `REPOS.md` for the plugins and tools, and `docs/godot-reference/` for Godot 4.5-4.7 API changes.
