"""Shrink the raw Sketchfab models into game/assets/m (run after fetch.py).

Needs, once:  cd tools/gltf && npm i @gltf-transform/cli@4
"""
import pathlib, subprocess, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SRC, OUT = ROOT / "tools/sketchfab", ROOT / "game/assets/m"
CLI = ROOT / "tools/gltf/node_modules/@gltf-transform/cli/bin/cli.js"
# share of triangles to keep, and the error allowed (relative to the model's size)
SIMPLIFY = {"claw": (0.012, 0.02), "ferris_src": (0.12, 0.01), "energetik": (0.25, 0.004),
            "vaz2104": (0.4, 0.003), "brutal": (0.4, 0.002),
            "viktor": (0.5, 0.001), "gray": (0.4, 0.001), "lukyanych": (0.5, 0.001), "vera": (0.5, 0.001), "insurgent": (0.5, 0.001), "mutdog": (0.3, 0.0008),
            "boy_rocket": (0.04, 0.004), "gondola": (0.5, 0.002), "tank_wagon": (0.6, 0.002), "merc_hood": (0.5, 0.001),
            "water_pump": (0.3, 0.002), "brick_shed": (0.4, 0.002)}
# facades are seen from close by: keep their textures sharper
TEX = {"roots": 512, "crow_flight": 512, "yard_dish": 512, "panel12": 2048, "fpsak": 2048, "fppm": 2048, "pm": 2048,
       **dict.fromkeys("panelapt panelka brick9 oldbrick factory khrush2 tower16 camp_office brick_shed".split(), 2048)}
# several objects in one file: keep them as separate nodes
PACKS = set("""wall_fittings crow_flight lightpoles treepack tallgrass birches zhiguli grasspack undergrowth fence_old vegpack garages debris
panel12 pallets barrels barrels2 streetlights sandbags cratesbarrels tires drygrass foliage ivy trash barrier sticks panelpair stacks playground
viktor gray lukyanych vera ozk insurgent fpsak fppm pm bunkerdoor conifers forestpack journal clipboard lantern campfire utensils cans bottles newspapers paper trashbags
g_aksu g_akm g_val g_lr g_smg g_toz g_obrez g_pump g_saiga g_mosin g_svd g_nagant g_tt g_aps g_knife a_boxes p_hand
shoppack furnpack gymprops desklamps tools posters posters2 fireshield potbelly gasstove boiler workbench bath nodrink globe hermdoor
gondola grave_props rusty_pipes seva merc_hood shram mutdog degtyarov sttrader csky stsuit ecolog snork stzombie tushkano lesnik bandit zarya mercst""".split())
# Character Creator people come with a thousand face shapes nobody plays: drop them (most of the file)
NOMORPH = {"vera"}

def strip_morphs(dst):
    import json, struct
    b = dst.read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    rest = b[20 + n + 8:]
    j.pop("animations", None)          # its one clip only moves the face
    for m in j["meshes"]:
        m.pop("weights", None)
        m.get("extras", {}).pop("targetNames", None)
        for pr in m["primitives"]:
            pr.pop("targets", None)
    s = json.dumps(j, separators=(",", ":")).encode()
    s += b" " * ((4 - len(s) % 4) % 4)
    mid = pathlib.Path(tempfile.gettempdir()) / (dst.stem + "_nomorph.glb")
    mid.write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(s) + 8 + len(rest)) + struct.pack("<II", len(s), 0x4E4F534A) + s
                    + struct.pack("<II", len(rest), 0x004E4942) + rest)
    subprocess.run(["node", str(CLI), "prune", str(mid), str(dst)], capture_output=True, check=True)

only = sys.argv[1:]
OUT.mkdir(parents=True, exist_ok=True)
for src in sorted(SRC.glob("*.glb")):
    n = src.stem
    dst = OUT / (n + ".glb")
    if (only and n not in only) or (not only and dst.exists() and dst.stat().st_mtime > src.stat().st_mtime):
        continue
    a = ["node", str(CLI), "optimize", str(src), str(dst), "--compress", "false", "--texture-compress", "webp",
         "--texture-size", str(TEX.get(n, 1024)), "--instance", "false", "--palette", "false"]
    if b"KHR_materials_pbrSpecularGlossiness" in src.read_bytes()[:4_000_000]:     # old-style materials: convert them
        mid = pathlib.Path(tempfile.gettempdir()) / (n + "_mr.glb")
        subprocess.run(["node", str(CLI), "metalrough", str(src), str(mid)], capture_output=True, check=True)
        a[3] = str(mid)
    if n in PACKS:
        a += ["--join", "false", "--flatten", "false"]
    if n in SIMPLIFY:
        r, e = SIMPLIFY[n]
        a += ["--simplify", "true", "--simplify-ratio", str(r), "--simplify-error", str(e), "--simplify-lock-border", "false"]
    else:
        a += ["--simplify", "false"]
    r = subprocess.run(a, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode == 0 and n in NOMORPH:
        strip_morphs(dst)
    print(n, "ok" if r.returncode == 0 else "FAILED " + (r.stdout + r.stderr)[-300:],
          round(src.stat().st_size / 1e6, 1), "->", round(dst.stat().st_size / 1e6, 1) if dst.exists() else "-", flush=True)
