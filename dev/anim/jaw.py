"""Give a model without one a jaw bone, so that its mouth opens (the dog barks).

    python dev/anim/jaw.py mutdog        # game/assets/m/mutdog.glb, in place

Run it after dev/models/process.py (which calls it for the models in JAWS).
The jaw is a new joint under the head, at the hinge. The vertices of the
given mesh below the mouth line and ahead of the hinge follow it; near the
hinge and near the lips the weight fades, so the cheeks stretch, not tear.
Coordinates are the mesh's own (y up, the head towards +z).
"""
import json, pathlib, struct, sys
import numpy as np
ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
# model: head joint, mesh index, hinge (y, z), mouth line y (lips at the hinge, at the nose), blend widths (z, y)
# "teeth": the mesh of the (upper) teeth: a smaller copy, mirrored about the mouth line, follows the jaw,
# so that an open mouth shows fangs above and below (this dog's mouth was made shut).
JAWS = {"mutdog": {"head": "Bone025", "mesh": 0, "hinge": (2.255, 1.2), "mouth": (2.225, 2.215), "fade": (0.1, 0.025), "front": 1.75,
                   "teeth": 3, "lower": (2.21, 0.8)}}

def add_jaw(name):
    spec = JAWS[name]; path = ROOT / f"game/assets/m/{name}.glb"
    d = path.read_bytes(); jl = struct.unpack("<I", d[12:16])[0]
    g = json.loads(d[20:20 + jl]); bl = struct.unpack("<I", d[20 + jl:24 + jl])[0]; blob = bytearray(d[28 + jl:28 + jl + bl])
    nodes = g["nodes"]
    if any(n.get("name") == "Jaw" for n in nodes):
        print(name, "has a jaw already"); return
    par = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    def local(n):
        if "matrix" in n: return np.array(n["matrix"]).reshape(4, 4).T
        x, y, z, w = n.get("rotation", [0, 0, 0, 1]); m = np.eye(4)
        m[:3, :3] = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]) * np.array(n.get("scale", [1, 1, 1]))
        m[:3, 3] = n.get("translation", [0, 0, 0]); return m
    def glob(i): return (glob(par[i]) if i in par else np.eye(4)) @ local(nodes[i])
    def acc(a):
        a = g["accessors"][a]; v = g["bufferViews"][a["bufferView"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        sz = np.dtype(t).itemsize * k; st = v.get("byteStride", sz); o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        r = np.frombuffer(b"".join(bytes(blob[o + i * st:o + i * st + sz]) for i in range(a["count"])), t).reshape(-1, k).astype(float)
        if a.get("normalized"): r /= np.iinfo(t).max
        return r
    def add(arr, typ, comp, target=None):
        while len(blob) % 4: blob.append(0)
        v = {"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes}
        if target: v["target"] = target
        blob.extend(arr.tobytes()); g["bufferViews"].append(v)
        g["accessors"].append({"bufferView": len(g["bufferViews"]) - 1, "componentType": comp, "count": len(arr), "type": typ})
        return len(g["accessors"]) - 1
    head = next(i for i, n in enumerate(nodes) if n.get("name", "").split("_")[0] == spec["head"])
    mesh_node = next(i for i, n in enumerate(nodes) if "skin" in n)
    sk = g["skins"][nodes[mesh_node]["skin"]]
    M = glob(mesh_node)
    hy, hz = spec["hinge"]
    Gh = glob(head)
    G = Gh.copy(); G[:3, 3] = (M @ np.array([0.0, hy, hz, 1.0]))[:3]      # turned as the head, at the hinge
    jaw = len(nodes)
    nodes.append({"name": "Jaw", **{k: v for k, v in zip(("translation", "rotation", "scale"), trs(np.linalg.inv(Gh) @ G))}})
    nodes[head].setdefault("children", []).append(jaw)
    ibm = acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    ibm = np.concatenate([ibm, (np.linalg.inv(np.linalg.inv(M) @ G))[None]])
    sk["joints"].append(jaw); k = len(sk["joints"]) - 1
    sk["inverseBindMatrices"] = add(ibm.transpose(0, 2, 1).astype("<f4").reshape(-1, 16), "MAT4", 5126)
    meshes = [g["meshes"][nodes[i]["mesh"]] for i, n in enumerate(nodes) if "skin" in n and "mesh" in n]
    fz, fy = spec["fade"]; m0, m1 = spec["mouth"]
    moved = 0
    for mi, mesh in enumerate(meshes):
        if mi != spec["mesh"]:
            continue
        for pr in mesh["primitives"]:
            V = acc(pr["attributes"]["POSITION"]); J = acc(pr["attributes"]["JOINTS_0"]); W = acc(pr["attributes"]["WEIGHTS_0"])
            line = m0 + (m1 - m0) * np.clip((V[:, 2] - hz) / max(1e-6, spec["front"] - hz), 0, 1)
            w = np.clip((V[:, 2] - (hz - fz)) / fz, 0, 1) * np.clip((line - V[:, 1]) / fy + 0.5, 0, 1)
            w = w * w * (3 - 2 * w)
            J4 = np.c_[J, np.full(len(J), k)]; W4 = np.c_[W * (1 - w)[:, None], w]
            top = np.argsort(-W4, 1)[:, :4]
            Jn = np.take_along_axis(J4, top, 1); Wn = np.take_along_axis(W4, top, 1); Wn /= np.maximum(Wn.sum(1, keepdims=True), 1e-9)
            pr["attributes"]["JOINTS_0"] = add(Jn.astype("<u2"), "VEC4", 5123, 34962)
            pr["attributes"]["WEIGHTS_0"] = add(Wn.astype("<f4"), "VEC4", 5126, 34962)
            moved += int((w > 0.5).sum())
    if "teeth" in spec:
        my, sc = spec["lower"]          # mirror line, and size
        for pr in list(meshes[spec["teeth"]]["primitives"]):
            V = acc(pr["attributes"]["POSITION"]); c = V.mean(0)
            L = V.copy(); L[:, 1] = 2 * my - L[:, 1]          # mirrored
            L = (L - [c[0], my, c[2]]) * sc + [c[0], my, c[2]]; L[:, 2] -= 0.03      # smaller, set a little back
            new = {"attributes": {}, "material": pr.get("material")}
            new["attributes"]["POSITION"] = add(L.astype("<f4"), "VEC3", 5126, 34962)
            g["accessors"][-1]["min"] = L.min(0).tolist(); g["accessors"][-1]["max"] = L.max(0).tolist()
            if "NORMAL" in pr["attributes"]:
                N = acc(pr["attributes"]["NORMAL"]); N[:, 1] *= -1
                new["attributes"]["NORMAL"] = add(N.astype("<f4"), "VEC3", 5126, 34962)
            if "TEXCOORD_0" in pr["attributes"]:
                new["attributes"]["TEXCOORD_0"] = add(acc(pr["attributes"]["TEXCOORD_0"]).astype("<f4"), "VEC2", 5126, 34962)
            new["attributes"]["JOINTS_0"] = add(np.tile([k, 0, 0, 0], (len(L), 1)).astype("<u2"), "VEC4", 5123, 34962)
            new["attributes"]["WEIGHTS_0"] = add(np.tile([1.0, 0, 0, 0], (len(L), 1)).astype("<f4"), "VEC4", 5126, 34962)
            I = acc(pr["indices"]).astype(int).reshape(-1, 3)[:, ::-1]        # mirrored: the other way round
            new["indices"] = add(I.ravel().astype("<u4"), "SCALAR", 5125, 34963)
            meshes[spec["teeth"]]["primitives"].append(new)
    while len(blob) % 4: blob.append(0)
    g["buffers"] = [{"byteLength": len(blob)}]
    js = json.dumps(g, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    print(name, "jaw added,", moved, "vertices follow it")

def trs(L):
    sc = np.linalg.norm(L[:3, :3], axis=0); m = L[:3, :3] / sc
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1) * 2; q = [(m[2,1]-m[1,2])/s, (m[0,2]-m[2,0])/s, (m[1,0]-m[0,1])/s, s/4]
    else:
        i = int(np.argmax(np.diag(m))); a, b = (i+1) % 3, (i+2) % 3
        s = np.sqrt(1 + m[i,i] - m[a,a] - m[b,b]) * 2; q = [0.0] * 4
        q[i] = s/4; q[a] = (m[a,i]+m[i,a])/s; q[b] = (m[b,i]+m[i,b])/s; q[3] = (m[b,a]-m[a,b])/s
    return L[:3, 3].tolist(), [float(x) for x in q], sc.tolist()

if __name__ == "__main__":
    for n in sys.argv[1:] or list(JAWS):
        add_jaw(n)
