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
# Clips from other animals, "source:clip" in clips.txt. Their skeletons differ, so each joint is
# a bone, plus the two bones that show which way it points. They face +Z and are y up, too.
def animal(d):
    return {k.replace("%", s): [x.replace("%", "lLrR"["LR".index(s) * 2 + 1]) for x in v.split("|")] for k, v in d.items() for s in ("LR" if "%" in k else "L")}
OTHERS = {     # rest: the clip whose first frame counts as standing still
    "wolf": {"rest": "Idle", "bones": animal({"hips": "Back|Back|Torso2", "spine": "Torso2|Torso2|Torso3", "chest": "Torso3", "neck": "Neck1|Neck1|Head", "head": "Head",
        "tail1": "Tail2|Tail2|Tail4", "tail2": "Tail4|Tail4|Tail6", "tail3": "Tail6|Tail6|Tail8", "arm%": "FrontUpperLeg.%|FrontUpperLeg.%|FrontLowerLeg.%", "fore%": "FrontLowerLeg.%|FrontLowerLeg.%|FF.%", "hand%": "FrontLowerLeg.%|FrontLowerLeg.%|FF.%", "paw%": "FF.%",
        "thigh%": "BackLeg.%|BackLeg.%|BackUpperLeg.%", "shin%": "BackUpperLeg.%|BackUpperLeg.%|BackLowerLeg.%", "hock%": "BackLowerLeg.%|BackLowerLeg.%|FFB.%", "foot%": "FFB.%"})},
    "infernal": {"rest": "idle", "bones": animal({"hips": "CATRigHub003_03|CATRigHub003_03|CATRigSpine2_09", "spine": "CATRigSpine2_09|CATRigSpine2_09|CATRigHub004_010", "chest": "CATRigHub004_010", "neck": "CATRigSpine1 1_021|CATRigSpine1 1_021|CATRigHub005_023", "head": "CATRigHub005_023"})},
    "hound": {"rest": "hhound_idle1", "bones": animal({"hips": "Joint 00_1|Joint 00_1|Joint 10_11", "spine": "Joint 10_11|Joint 10_11|Joint 12_13", "chest": "Joint 12_13", "neck": "Joint 17_18|Joint 17_18|Joint 18_19", "head": "Joint 18_19",
        "tail1": "Joint 24_25|Joint 24_25|Joint 25_26", "tail2": "Joint 25_26|Joint 25_26|Joint 26_27", "tail3": "Joint 26_27"})},
}
# Mixamo clips (converted by fetch.py, one GLB each: "mx_<name>"), for our human joints. No idle clip: the bind pose is the rest.
def mixamo(d):
    return {k.replace("%", s): [x.replace("%", {"L": "Left", "R": "Right"}[s]) for x in v.split("|")] for k, v in d.items() for s in ("LR" if "%" in k else "L")}
OTHERS["mx"] = {"rest": None, "single": True, "bones": mixamo({"hips": "mixamorig:Hips|mixamorig:Hips|mixamorig:Spine", "spine": "mixamorig:Spine|mixamorig:Spine|mixamorig:Spine2", "chest": "mixamorig:Spine2",
    "neck": "mixamorig:Neck|mixamorig:Neck|mixamorig:Head", "head": "mixamorig:Head",
    "arm%": "mixamorig:%Arm|mixamorig:%Arm|mixamorig:%ForeArm", "fore%": "mixamorig:%ForeArm|mixamorig:%ForeArm|mixamorig:%Hand", "hand%": "mixamorig:%Hand|mixamorig:%ForeArm|mixamorig:%Hand",
    "thigh%": "mixamorig:%UpLeg|mixamorig:%UpLeg|mixamorig:%Leg", "shin%": "mixamorig:%Leg|mixamorig:%Leg|mixamorig:%Foot", "foot%": "mixamorig:%Foot|mixamorig:%Foot|mixamorig:%ToeBase", "toe%": "mixamorig:%ToeBase"})}
def limb(src, s, **k):
    for j, v in k.items():
        OTHERS[src]["bones"][j + s] = v.split("|")
for s, c, n in (("L", "L", (12, 13, 14, 15, 24, 25, 26, 27)), ("R", "R", (17, 18, 19, 20, 28, 29, 30, 31))):
    a, f, h, w, t, k_, o, g = [f"_{x:03d}" for x in n]
    a, f, h, w = f"CATRig{c}Arm1{a}", f"CATRig{c}Arm2{f}", f"CATRig{c}ArmPalm{h}", f"CATRig{c}ArmDigit11{w}"
    t, k_, o, g = f"CATRig{c}Leg1{t}", f"CATRig{c}Leg2{k_}", f"CATRig{c}LegAnkle{o}", f"CATRig{c}LegDigit11{g}"
    limb("infernal", s, arm=f"{a}|{a}|{f}", fore=f"{f}|{f}|{h}", hand=f"{h}|{h}|{w}", paw=w, thigh=f"{t}|{t}|{k_}", shin=f"{k_}|{k_}|{o}", hock=f"{o}|{o}|{g}", foot=g)
for s, n in (("L", (14, 15, 16, 1, 2, 3, 4)), ("R", (21, 22, 23, 5, 6, 7, 8))):
    a, f, h, t, k_, o, g = [f"Joint {x:02d}_{x+1}" for x in n]
    limb("hound", s, arm=f"{a}|{a}|{f}", fore=f"{f}|{f}|{h}", hand=f"{f}|{f}|{h}", paw=h, thigh=f"{t}|{t}|{k_}", shin=f"{k_}|{k_}|{o}", hock=f"{o}|{o}|{g}", foot=g)
# the same directions in our own skeleton
POINTS = {"hips": ("hips", "spine"), "spine": ("spine", "chest"), "neck": ("neck", "head"), "tail1": ("tail1", "tail2"), "tail2": ("tail2", "tail3"), "tail3": ("tail2", "tail3"),
    **{a + s: (a + s, b + s) for s in "LR" for a, b in (("arm", "fore"), ("fore", "hand"), ("hand", "paw"), ("thigh", "shin"), ("shin", "hock"), ("hock", "foot"))}}

HUMAN_POINTS = {"hips": ("hips", "spine"), "spine": ("spine", "chest"), "neck": ("neck", "head"),
    **{a + s: (a + s, b + s) for s in "LR" for a, b in (("arm", "fore"), ("fore", "hand"), ("thigh", "shin"), ("shin", "foot"), ("foot", "toe"))}, **{"hand" + s: ("fore" + s, "hand" + s) for s in "LR"}}

def between(a, b):          # the shortest turn from a to b
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)

def posed(s, an, t):
    pose = [[nd["t"], nd["r"], nd["s"]] for nd in s["nodes"]]
    for ch in (an["ch"] if an else []):
        k = {"translation": 0, "rotation": 1, "scale": 2}.get(ch["p"])
        if k is not None:
            pose[ch["n"]][k] = sample(ch, t)
    return globals_at(s["nodes"], pose)

def other(s, spec, name, names, rest, points=POINTS):
    """Every frame of another animal's clip: turns and places of our joints."""
    nid = {n["name"]: i for i, n in enumerate(s["nodes"])}
    clip = lambda c: next(a for a in s["anims"] if a["name"] == c)
    G0 = posed(s, clip(spec["rest"]) if spec["rest"] else None, 0); B = spec["bones"]
    an = s["anims"][0] if spec.get("single") else clip(name)
    at = lambda G, b: FLIP @ G[nid[b]][:3,3]
    R0 = {j: FLIP @ rot(G0[nid[v[0]]]) for j, v in B.items()}
    fix = {}
    for j, v in B.items():
        fix[j] = np.eye(3)
        if len(v) == 3 and j in points:
            a, b = points[j]
            fix[j] = between(rest[b] - rest[a], at(G0, v[2]) - at(G0, v[1]))
    dur = max(max(ch["t"]) for ch in an["ch"]); n = max(2, round(dur * FPS) + 1)
    out = []; h0 = at(G0, B["hips"][0])
    for f in range(n):
        G = posed(s, an, dur * f / (n - 1)); D = {}
        for j in names:
            D[j] = FLIP @ rot(G[nid[B[j][0]]]) @ R0[j].T @ fix[j] if j in B else None
            if j in ("chest", "head"):       # no direction of its own: keep the next one's alignment
                k = "spine" if j == "chest" else "neck"
                D[j] = D[j] @ fix[k]
        P = {k: at(G, B[k][0]) / h0[1] for k in ("footL", "footR", "hips") if k in B}     # in hip heights
        out.append((D, (at(G, B["hips"][0]) - h0) / h0[1], P))
    return dur, out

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

def loco(F, P, n, dur, feet, height):
    """Start with the left leg furthest forward; speed from the planted foot, in hip heights per second."""
    z = np.array([p["footL"][2] - p["hips"][2] for p in P[:-1]])
    k = int(np.argmin(z)); F[:-1] = np.roll(F[:-1], -k, 0); F[-1] = F[0]
    v = []
    for ft in feet:
        y = np.array([p[ft][1] for p in P]); zz = np.array([p[ft][2] for p in P])
        dz = np.diff(zz) * (n - 1) / dur
        v += [d for d, a in zip(dz, (y[1:] + y[:-1]) / 2) if a < y.min() + 0.18 * (y.max() - y.min()) + 1e-4]
    return F, round(float(np.median(v)) / height, 3)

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
    more = ROOT / "tools/anim/src.json"
    more = json.loads(more.read_text("utf8")) if any(":" in c for c in want) else {}
    for c, flags in want.items():
        if ":" in c:
            w, name = c.split(":", 1)
            dur, fr = other(more["mx_" + name] if w == "mx" else more[w], OTHERS[w], name, names, rest, HUMAN_POINTS if w == "mx" else POINTS)
            n = len(fr); F = np.zeros((n, len(names) * 4 + 3))
            for f, (D, hip, _) in enumerate(fr):
                for m in names:
                    p = J[m][1]
                    if D[m] is None:
                        D[m] = D[p]
                    q = mquat(D[p].T @ D[m] if p else D[m]); i = idx[m] * 4
                    F[f, i:i+4] = -q if f and F[f-1, i:i+4] @ q < 0 else q
                F[f, -3:] = hip
            if "home" in flags:              # end where it began
                F[:, -3:] -= np.linspace(0, 1, n)[:, None] * (F[-1, -3:] - F[0, -3:])
            info = {"n": n, "dur": dur, "loop": "loop" in flags or "loco" in flags, "at": at}
            if "loco" in flags:
                F, info["speed"] = loco(F, [p for _, _, p in fr], n, dur, ["footL", "footR"], 1.0)
            at += n; clips[c] = info; frames.append(F); print(kind, c, n)
            continue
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
        if "loco" in flags:
            F, info["speed"] = loco(F, P, n, dur, ["footL", "footR"] + (["handL", "handR"] if kind == "fox" else []), height)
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
