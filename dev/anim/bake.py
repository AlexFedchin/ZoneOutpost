"""Turn the downloaded clips into what the game plays: game/assets/anim/<set>.bin.

    python dev/anim/bake.py            # bakes the clips listed in clips.txt

Every joint is stored as a turn away from the rest pose, in the game's own
space (y up, facing -Z), so a clip fits any model whatever its bones are
called. Format: u32 header length, JSON header, int16 frames.
A frame is [x y z w] per joint (relative to its parent joint) and the hips'
shift x y z in hip heights, scaled by 1/4.
"""
import json, math, pathlib, struct
import numpy as np
HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
FPS = 30
# our joint: (source bone, parent joint)
def both(d):
    return {k.replace("%", s): (b.replace("%", s.lower()), p.replace("%", s)) for k, (b, p) in d.items() for s in ("LR" if "%" in k else "L")}
SETS = {
    "human": both({"hips": ("pelvis", ""), "spine": ("spine_01", "hips"), "chest": ("spine_03", "spine"), "neck": ("neck_01", "chest"), "head": ("head", "neck"),
        "arm%": ("upperarm_%", "chest"), "fore%": ("lowerarm_%", "arm%"), "hand%": ("hand_%", "fore%"),
        "thigh%": ("thigh_%", "hips"), "shin%": ("calf_%", "thigh%"), "foot%": ("foot_%", "shin%"), "toe%": ("ball_%", "foot%")}),
    "fox": both({"hips": ("hips", ""), "spine": ("spine_2", "hips"), "chest": ("spine_4", "spine"), "neck": ("spine_5", "chest"), "head": ("head", "neck"), "jaw": ("mouth", "head"),
        "tail1": ("tail_1", "hips"), "tail2": ("tail_2", "tail1"), "tail3": ("tail_3", "tail2"),
        "arm%": ("front_leg_upper_%", "chest"), "fore%": ("front_leg_lower_%", "arm%"), "hand%": ("front_leg_ankle_%", "fore%"), "paw%": ("front_leg_foot_%", "hand%"),
        "thigh%": ("back_leg_upper_%", "hips"), "shin%": ("back_leg_lower_%", "thigh%"), "hock%": ("back_leg_ankle_%", "shin%"), "foot%": ("back_leg_foot_%", "hock%")}),
}
FLIP = np.diag([-1.0, 1.0, -1.0])     # the source faces +Z

def qmat(q):
    x, y, z, w = np.asarray(q) / np.linalg.norm(q)
    return np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])

def mquat(m):
    t = np.trace(m)
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return np.array([(m[2,1]-m[1,2])/s, (m[0,2]-m[2,0])/s, (m[1,0]-m[0,1])/s, s/4])
    i = int(np.argmax(np.diag(m))); j, k = (i+1) % 3, (i+2) % 3
    s = math.sqrt(1 + m[i,i] - m[j,j] - m[k,k]) * 2
    q = np.zeros(4); q[i] = s/4; q[j] = (m[j,i]+m[i,j])/s; q[k] = (m[k,i]+m[i,k])/s; q[3] = (m[k,j]-m[j,k])/s
    return q

def sample(ch, t):
    T, V = ch["t"], ch["v"]
    if ch["i"] == "CUBICSPLINE":
        V = V[1::3]
    if ch["i"] == "STEP" or len(T) == 1:
        return np.array(V[max(0, int(np.searchsorted(T, t + 1e-6)) - 1)])
    i = min(max(int(np.searchsorted(T, t)), 1), len(T) - 1)
    u = min(max((t - T[i-1]) / max(1e-6, T[i] - T[i-1]), 0), 1)
    a, b = np.array(V[i-1]), np.array(V[i])
    if len(a) == 4 and a @ b < 0:
        b = -b
    return a + (b - a) * u

def globals_at(nodes, pose):
    G = [None] * len(nodes)
    def g(i):
        if G[i] is None:
            t, r, s = pose[i]
            m = np.eye(4); m[:3,:3] = qmat(r) * np.asarray(s); m[:3,3] = t
            G[i] = m if nodes[i]["parent"] < 0 else g(nodes[i]["parent"]) @ m
        return G[i]
    return [g(i) for i in range(len(nodes))]

def rot(m):
    u, _, v = np.linalg.svd(m[:3,:3])
    return u @ v

def bake(kind):
    src = json.loads((ROOT / f"tools/anim/{kind}.json").read_text("utf8"))
    J = SETS[kind]; names = list(J); idx = {n: i for i, n in enumerate(names)}
    any_ = src["rest-pose"]
    bind = {b: np.linalg.inv(np.array(m).reshape(4, 4).T) for b, m in any_["ibm"].items()}
    rest = {n: FLIP @ bind[J[n][0]][:3,3] for n in names}
    low = min(v[1] for v in rest.values())
    height = rest["hips"][1]
    want = {}
    for line in (HERE / "clips.txt").read_text("utf8").splitlines():
        w = line.split("#")[0].split()
        if w and w[0] == kind:
            want[w[1]] = w[2:]
    clips, frames, at = {}, [], 0
    for c, flags in want.items():
        s = src[c]; nodes = s["nodes"]; nid = {n["name"]: i for i, n in enumerate(nodes)}; an = s["anims"][0]
        dur = max(max(ch["t"]) for ch in an["ch"]); n = max(2, round(dur * FPS) + 1)
        F = np.zeros((n, len(names) * 4 + 3)); P = []
        for f in range(n):
            t = dur * f / (n - 1)
            pose = [[nd["t"], nd["r"], nd["s"]] for nd in nodes]
            for ch in an["ch"]:
                k = {"translation": 0, "rotation": 1, "scale": 2}.get(ch["p"])
                if k is not None:
                    pose[ch["n"]][k] = sample(ch, t)
            G = globals_at(nodes, pose)
            # a bone renamed or given a helper in this file still moves from its own rest
            D = {m: FLIP @ rot(G[nid[J[m][0]]]) @ rot(bind[J[m][0]]).T @ FLIP for m in names}
            P.append({m: FLIP @ G[nid[J[m][0]]][:3,3] for m in names})
            for m in names:
                p = J[m][1]
                q = mquat(D[p].T @ D[m] if p else D[m])
                i = idx[m] * 4
                if f and F[f-1, i:i+4] @ q < 0:
                    q = -q
                F[f, i:i+4] = q
            F[f, -3:] = (P[-1]["hips"] - rest["hips"]) / height
        info = {"n": n, "dur": dur, "loop": "loop" in flags or "loco" in flags}
        if "still" in flags:                 # keep it on the spot
            F[:, -3] -= F[:, -3].mean(); F[:, -1] -= F[:, -1].mean()
        if "loco" in flags:                  # start with the left leg furthest forward; speed from the planted foot
            feet = ["footL", "footR"] + (["handL", "handR"] if kind == "fox" else [])
            z = np.array([p["footL"][2] - p["hips"][2] for p in P[:-1]])
            k = int(np.argmin(z)); F[:-1] = np.roll(F[:-1], -k, 0); F[-1] = F[0]
            v = []
            for ft in feet:
                y = np.array([p[ft][1] for p in P]); zz = np.array([p[ft][2] for p in P])
                dz = np.diff(zz) * (n - 1) / dur
                v += [d for d, a in zip(dz, (y[1:] + y[:-1]) / 2) if a < y.min() + 0.18 * (y.max() - y.min()) + 1e-4]
            info["speed"] = round(float(np.median(v)) / height, 3)
        for fl in flags:
            if "=" in fl:
                k, val = fl.split("="); info[k] = float(val)
        info["at"] = at; at += n; clips[c] = info; frames.append(F)
        print(kind, c, n, {k: v for k, v in info.items() if k in ("speed", "loop")})
    A = np.concatenate(frames)
    A[:, -3:] /= 4
    head = json.dumps({"joints": names, "parents": [idx.get(J[n][1], -1) for n in names], "fps": FPS,
                       "rest": [(rest[n] / height).round(4).tolist() for n in names], "clips": clips}).encode()
    head += b" " * (-len(head) % 4)
    out = ROOT / f"game/assets/anim/{kind}.bin"; out.parent.mkdir(exist_ok=True)
    out.write_bytes(struct.pack("<I", len(head)) + head + (np.clip(A, -1, 1) * 32767).round().astype("<i2").tobytes())
    print(out.name, out.stat().st_size, "low", low, "hips", height)

for k in SETS:
    bake(k)
