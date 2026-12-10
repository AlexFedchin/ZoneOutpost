"""Give the static zombie dog a skeleton: game/assets/m/zombiedog.glb -> dog.glb

    python dev/anim/rig_dog.py

The joints were placed by eye on a side view of the model (dev/rest.gd shows it).
Each vertex follows the nearest bones, smoothed over the surface.
"""
import json, pathlib, struct
import numpy as np
ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
SRC, OUT = ROOT / "game/assets/m/zombiedog.glb", ROOT / "game/assets/m/dog.glb"
Z = lambda px: -1.488 + (800 - px) * .00796      # from the pixels of that side view
Y = lambda py: .974 + (450 - py) * .00796
# joint: parent, x, side view px, py, where its bone ends (px, py; default: the next joint)
J = {"hips": ("", 0, 900, 290, (790, 285)), "spine": ("hips", 0, 790, 285, None), "chest": ("spine", 0, 665, 275, (570, 320)),
     "neck": ("chest", 0, 570, 325, None), "head": ("neck", 0, 515, 350, (425, 390)),
     "tail1": ("hips", 0, 925, 262, None), "tail2": ("tail1", 0, 1010, 310, None), "tail3": ("tail2", 0, 1075, 395, (1188, 497))}
for s, k in (("L", 1), ("R", -1)):
    J |= {"arm"+s: ("chest", k*.55, 625, 335, None), "fore"+s: ("arm"+s, k*.68, 622, 455, None), "hand"+s: ("fore"+s, k*.8, 614, 600, None), "paw"+s: ("hand"+s, k*.8, 608, 665, (600, 695)),
          "thigh"+s: ("hips", k*.45, 885, 335, None), "shin"+s: ("thigh"+s, k*.6, 890, 500, None), "hock"+s: ("shin"+s, k*.69, 995, 535, None), "foot"+s: ("hock"+s, k*.69, 1005, 665, (990, 695))}
NEXT = {"spine": "chest", "neck": "head", "tail1": "tail2", "tail2": "tail3"}
for s in "LR":
    NEXT |= {a+s: b+s for a, b in (("arm", "fore"), ("fore", "hand"), ("hand", "paw"), ("thigh", "shin"), ("shin", "hock"), ("hock", "foot"))}
names = list(J)
pos = {n: np.array([J[n][1], Y(J[n][3]), Z(J[n][2])]) for n in names}
end = {n: pos[NEXT[n]] if n in NEXT else np.array([J[n][1], Y(J[n][4][1]), Z(J[n][4][0])]) for n in names}

d = SRC.read_bytes(); jl = struct.unpack("<I", d[12:16])[0]
g = json.loads(d[20:20+jl]); bl = struct.unpack("<I", d[20+jl:24+jl])[0]; blob = bytearray(d[28+jl:28+jl+bl])
# the only mesh, and its place in the scene
def mat(n):
    if "matrix" in n: return np.array(n["matrix"]).reshape(4, 4).T
    m = np.eye(4); x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    m[:3,:3] = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]) * np.array(n.get("scale", [1, 1, 1]))
    m[:3,3] = n.get("translation", [0, 0, 0]); return m
def walk(i, m):
    m = m @ mat(g["nodes"][i])
    if "mesh" in g["nodes"][i]: yield i, m
    for c in g["nodes"][i].get("children", []): yield from walk(c, m)
(mi, M), = [r for i in g["scenes"][0]["nodes"] for r in walk(i, np.eye(4))]
def read(a):
    a = g["accessors"][a]; v = g["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1", 5122: "<i2", 5120: "i1"}[a["componentType"]]
    sz = np.dtype(t).itemsize * n; st = v.get("byteStride", sz); o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    r = np.frombuffer(b"".join(bytes(blob[o+k*st:o+k*st+sz]) for k in range(a["count"])), t).reshape(-1, n).astype(float)
    if a.get("normalized"): r = np.maximum(r / np.iinfo(t).max, -1)
    return r
def add(arr, typ, comp, target=None, **kw):
    while len(blob) % 4: blob.append(0)
    v = {"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes}
    if target: v["target"] = target
    blob.extend(arr.tobytes()); g["bufferViews"].append(v)
    g["accessors"].append({"bufferView": len(g["bufferViews"])-1, "componentType": comp, "count": len(arr), "type": typ, **kw})
    return len(g["accessors"])-1
for pr in g["meshes"][g["nodes"][mi]["mesh"]]["primitives"]:
    V = (np.c_[read(pr["attributes"]["POSITION"]), np.ones(g["accessors"][pr["attributes"]["POSITION"]]["count"])] @ M.T)[:,:3]
    dist = np.zeros((len(V), len(names)))
    for k, n in enumerate(names):
        a, b = pos[n], end[n]; u = np.clip(((V - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        dist[:, k] = np.linalg.norm(V - (a + u[:, None] * (b - a)), axis=1)
        # a leg's bones are thin: the trunk wins inside the trunk
        if n[:-1] in ("arm", "thigh"): dist[:, k] += .12
        if n in ("spine", "chest", "hips"): dist[:, k] = np.maximum(dist[:, k] - .45, .02)
        if n in ("neck", "head"): dist[:, k] = np.maximum(dist[:, k] - .3, .02)
        if n[-1] in "LR": dist[V[:,0] * (1 if n[-1] == "L" else -1) < -.02, k] = 9
    low = V[:,1] < Y(470)                                # below the belly there is only leg (and tail)
    for k, n in enumerate(names):
        if n in ("hips", "spine", "chest", "neck", "head"): dist[low & (n not in ("neck", "head")), k] += 5
    W = 1 / np.maximum(dist, .03) ** 5; W /= W.sum(1, keepdims=True)
    # smooth over the surface (vertices at one place count as one)
    key, inv = np.unique(V.round(3), axis=0, return_inverse=True); inv = inv.ravel()
    w = np.zeros((len(key), len(names))); cnt = np.zeros(len(key)); np.add.at(w, inv, W); np.add.at(cnt, inv, 1); w /= cnt[:, None]
    T = inv[read(pr["indices"]).astype(int).ravel()].reshape(-1, 3)
    E = np.unique(np.sort(np.r_[T[:, [0,1]], T[:, [1,2]], T[:, [0,2]]], 1), axis=0); E = E[E[:,0] != E[:,1]]
    for _ in range(5):
        s = np.zeros_like(w); c = np.zeros(len(key))
        for a, b in ((0, 1), (1, 0)): np.add.at(s, E[:,a], w[E[:,b]]); np.add.at(c, E[:,a], 1)
        w = np.where(c[:,None] > 0, .5 * w + .5 * s / np.maximum(c, 1)[:,None], w)
    W = w[inv]; top = np.argsort(-W, 1)[:, :4]; ww = np.take_along_axis(W, top, 1); ww /= ww.sum(1, keepdims=True)
    pr["attributes"]["JOINTS_0"] = add(top.astype("<u2"), "VEC4", 5123, 34962)
    pr["attributes"]["WEIGHTS_0"] = add(ww.astype("<f4"), "VEC4", 5126, 34962)
    # the mesh in the scene's own space, so that the skeleton needs no transform
    p = V.astype("<f4"); pr["attributes"]["POSITION"] = add(p, "VEC3", 5126, 34962, min=p.min(0).tolist(), max=p.max(0).tolist())
    f = read(pr["indices"]).astype(int).reshape(-1, 3)       # the model has no normals
    fn = np.cross(V[f[:,1]] - V[f[:,0]], V[f[:,2]] - V[f[:,0]])
    nk = np.zeros((len(key), 3))
    for c in range(3): np.add.at(nk, inv[f[:,c]], fn)
    nr = nk[inv]; nr /= np.maximum(np.linalg.norm(nr, axis=1, keepdims=True), 1e-9)
    pr["attributes"]["NORMAL"] = add(nr.astype("<f4"), "VEC3", 5126, 34962)
    pr["attributes"].pop("TANGENT", None)
mesh = g["nodes"][mi]["mesh"]
nodes = [{"name": n, "translation": (pos[n] - (pos[J[n][0]] if J[n][0] else 0)).tolist()} for n in names]
for i, n in enumerate(names):
    ch = [k for k, m in enumerate(names) if J[m][0] == n]
    if ch: nodes[i]["children"] = ch
ibm = np.array([np.vstack([np.c_[np.eye(3), -pos[n]], [0, 0, 0, 1]]).T.ravel() for n in names]).astype("<f4")
g["skins"] = [{"joints": list(range(len(names))), "inverseBindMatrices": add(ibm, "MAT4", 5126), "skeleton": 0}]
g["nodes"] = nodes + [{"name": "dog", "mesh": mesh, "skin": 0}]
g["scenes"] = [{"nodes": [0, len(nodes)]}]; g["scene"] = 0; g.pop("animations", None)
while len(blob) % 4: blob.append(0)
g["buffers"] = [{"byteLength": len(blob)}]
js = json.dumps(g).encode(); js += b" " * (-len(js) % 4)
OUT.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
print(OUT, OUT.stat().st_size, {n: p.round(2).tolist() for n, p in pos.items()})
