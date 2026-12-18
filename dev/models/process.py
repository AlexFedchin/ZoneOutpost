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

# skeletons whose rest pose is not the pose the mesh was bound in (the dog's is a crouch):
# put every joint where the inverse bind matrices say it was, and drop the clips
BINDREST = {"mutdog"}

def bind_rest(dst):
    import json, struct
    import numpy as np
    b = dst.read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    rest = b[20 + n:]
    blob = rest[8:8 + struct.unpack("<I", rest[:4])[0]]
    nodes = j["nodes"]; par = {c: i for i, nd in enumerate(nodes) for c in nd.get("children", [])}
    def local(nd):
        if "matrix" in nd:
            return np.array(nd["matrix"]).reshape(4, 4).T
        x, y, z, w = nd.get("rotation", [0, 0, 0, 1]); m = np.eye(4)
        m[:3, :3] = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]) * np.array(nd.get("scale", [1, 1, 1]))
        m[:3, 3] = nd.get("translation", [0, 0, 0]); return m
    def glob(i):
        return (glob(par[i]) if i in par else np.eye(4)) @ local(nodes[i])
    def quat(m):
        t = np.trace(m)
        if t > 0:
            s = np.sqrt(t + 1) * 2; return [(m[2,1]-m[1,2])/s, (m[0,2]-m[2,0])/s, (m[1,0]-m[0,1])/s, s/4]
        i = int(np.argmax(np.diag(m))); k, l = (i+1) % 3, (i+2) % 3
        s = np.sqrt(1 + m[i,i] - m[k,k] - m[l,l]) * 2; q = [0.0] * 4
        q[i] = s/4; q[k] = (m[k,i]+m[i,k])/s; q[l] = (m[l,i]+m[i,l])/s; q[3] = (m[l,k]-m[k,l])/s; return q
    for si, sk in enumerate(j["skins"]):
        mesh = next(i for i, nd in enumerate(nodes) if nd.get("skin") == si)
        a = j["accessors"][sk["inverseBindMatrices"]]; v = j["bufferViews"][a["bufferView"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        ibm = np.frombuffer(blob[o:o + a["count"] * 64], "<f4").reshape(-1, 4, 4).transpose(0, 2, 1)
        want = {jt: glob(mesh) @ np.linalg.inv(m) for jt, m in zip(sk["joints"], ibm)}
        done = {}
        def new_glob(i):
            return want[i] if i in want else ((new_glob(par[i]) if i in par else np.eye(4)) @ local(nodes[i]))
        for jt in sk["joints"]:
            L = np.linalg.inv(new_glob(par[jt]) if jt in par else np.eye(4)) @ want[jt]
            sc = np.linalg.norm(L[:3, :3], axis=0); R = L[:3, :3] / sc
            nd = nodes[jt]; nd.pop("matrix", None)
            done[jt] = {"translation": L[:3, 3].tolist(), "rotation": [float(x) for x in quat(R)], "scale": sc.tolist()}
        for jt, trs in done.items():
            nodes[jt].update(trs)
    j.pop("animations", None)
    s = json.dumps(j, separators=(",", ":")).encode()
    s += b" " * ((4 - len(s) % 4) % 4)
    dst.write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(s) + len(rest)) + struct.pack("<II", len(s), 0x4E4F534A) + s + rest)

if __name__ == "__main__" and sys.argv[1:2] == ["--bindrest"]:
    for n in sys.argv[2:]:
        bind_rest(OUT / (n + ".glb")); print(n, "rest = bind pose")
    sys.exit()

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
    if r.returncode == 0 and n in BINDREST:
        bind_rest(dst)
    sys.path.insert(0, str(ROOT / "dev/anim"))
    import jaw
    if r.returncode == 0 and n in jaw.JAWS:
        jaw.add_jaw(n)
    print(n, "ok" if r.returncode == 0 else "FAILED " + (r.stdout + r.stderr)[-300:],
          round(src.stat().st_size / 1e6, 1), "->", round(dst.stat().st_size / 1e6, 1) if dst.exists() else "-", flush=True)
