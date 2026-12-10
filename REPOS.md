# Repos and tools

What each repo in `ReposToHelp.txt` is for in this project (checked 2026-12-09).

| Repo | Status | Used for |
|---|---|---|
| [Terrain3D](https://github.com/TokisanGames/Terrain3D) 1.1.0 (MIT) | Plugin in `game/addons/terrain_3d` | Replacing the flat ground with real terrain |
| [Effekseer](https://github.com/effekseer/Effekseer), via [EffekseerForGodot4](https://github.com/effekseer/EffekseerForGodot4) 1.80.7 (MIT) | Plugin in `game/addons/effekseer` | Emission, muzzle flash, blood and anomaly effects |
| [ACE-Step 1.5](https://github.com/ACE-Music/ACE-Step-1.5) (MIT) | `tools/ACE-Step-1.5`, outside the game | Generating music offline, saved as OGG |
| [Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) 1.3.0 (MIT) | Godot notes only, in `docs/godot-reference` | Looking up Godot 4.5-4.7 API changes |
| [JoltPhysics](https://github.com/jrouwe/JoltPhysics) | Built into Godot, already on | All physics |
| [Recast Navigation](https://github.com/recastnavigation/recastnavigation) | Built into Godot, already used | Navmesh that NPCs and mutants walk on |
| [Mesh2Motion](https://github.com/Mesh2Motion/mesh2motion-app) (code MIT, animations CC0) | Clips in `game/assets/anim`, baked by `dev/anim` | Animations of everyone in the game |
| [ozz-animation](https://github.com/guillaumeblanc/ozz-animation) | Not installed | C++ only; `motion.gd` does this job |

## Notes

- **Plugins:** only the Windows x64 binaries are included. Exporting to another platform needs the full packages.
- **Plugins need `game/.godot`**, which lists the extensions to load. If that folder is deleted, open the project in the editor once.
- **Terrain3D:** the navmesh is baked from static colliders (`world.gd`, `bake_async`), and buildings, NPCs and spawns all assume y = 0. Start with terrain outside the playable area.
- **Effekseer:** effects are authored in the separate Effekseer editor, which isn't installed.
- **Game Studios:** its 49 agents, hooks and `settings.json` are left out: they add a lot of process and replace project settings.
- **ACE-Step:** don't run it beside the game; the game, LLM and voices already fill the 8 GB card.
- **ACE-Step install:** Avast re-signs HTTPS, so run `uv sync --frozen --system-certs`. For Python downloads, set `SSL_CERT_FILE` and `REQUESTS_CA_BUNDLE` to `tools/ACE-Step-1.5/.venv/ca-bundle.pem`.
