"""Rewrites the model table in CREDITS.md from info.json (only models the game uses)."""
import json, pathlib, re
H = pathlib.Path(__file__).resolve().parent
R = H.parent.parent
info = json.loads((H / "info.json").read_text("utf-8"))
used = {p.stem for p in (R / "game/assets/m").glob("*.glb")}
code = "".join(p.read_text("utf-8") for p in (R / "game/scripts").glob("*.gd"))
rows = [(v["title"].strip(), v) for k, v in info.items() if k in used and ('"%s"' % k in code or "/%s.glb" % k in code)]
rows.sort(key=lambda r: r[0].lower())
t = (R / "CREDITS.md").read_text("utf-8").replace("\r\n", "\n")
new = ["| Asset | Author | Licence | Link |", "|---|---|---|---|",
       "| Stalker (Mercenary) | KpecT18 | CC Attribution | https://sketchfab.com/3d-models/stalker-mercenary-4d1c5aa051aa4914b973596e576577af |"]
for n, v in rows:
    new.append("| %s | %s | %s | %s |" % (n.replace("|", "/"), v["author"].replace("|", "/"), v["licence"], v["url"]))
NOTE = "Most models were simplified or had their textures reduced, and are weathered by a shader. The first-person arms and AK-74M combine work by creationwasteland (rifle), DJMaesen (arms) and ccransh (animation). The pistol is animated by Cransh."
t = re.sub(r"(## 3D models \(Sketchfab\)\n\n).*?(?=\n## )", lambda m: m.group(1) + "\n".join(new) + "\n\n" + NOTE + "\n", t, flags=re.S)
t = re.sub(r"(## Textures\n\n).*?(?=\n## )", lambda m: m.group(1) + ", ".join(sorted({p.name.split("_")[0] for p in (R / "game/assets/tex").glob("*_Color.jpg")})) + ": [ambientCG](https://ambientcg.com) (CC0).\n", t, flags=re.S)
(R / "CREDITS.md").write_text(t, "utf-8", newline="\n")
print(len(rows) + 2, "models credited")

# the end titles scroll a plain-text copy (game/data/credits.txt): refresh its model list
txt = R / "game/data/credits.txt"
if txt.exists():
    lines = ["%s - %s - %s" % (c[1].strip(), c[2].strip(), c[3].strip()) for c in
             (r.split("|") for r in "\n".join(new).splitlines()[2:])]
    s = txt.read_text("utf-8")
    s = re.sub(r"(3D MODELS \(SKETCHFAB\)\n\n).*?(?=\n\n[A-Z0-9 ()&,.-]+\n)", lambda m: m.group(1) + "\n".join(lines) + "\n\n" + NOTE, s, flags=re.S)
    txt.write_text(s, "utf-8", newline="\n")

    # the sound part: every "## Sounds" section, paragraph and table row of CREDITS.md, as plain text
    def plain(x):
        x = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", x)
        return x.replace("`", "")
    m = re.search(r"## Sounds \(Freesound\)\n\n(.*?)(?=\n## )", t, flags=re.S)
    out, first = [], True
    for ln in m.group(1).split("\n"):
        if ln.startswith("###"):
            out.append(plain(ln.lstrip("# ")).upper())
            out.append("")
        elif ln.startswith("|"):
            c = [x.strip() for x in ln.strip().strip("|").split("|")]
            if c[0] in ("File", "Sound") or set(c[0]) <= {"-"}:
                continue
            out.append(" - ".join(c[:-1]))
        else:
            out.append(plain(ln))
    body = re.sub(r"\n{3,}", "\n\n", "\n".join(out)).strip("\n")
    s = txt.read_text("utf-8")
    s = re.sub(r"(SOUNDS \(FREESOUND\)\n\n).*?(?=\n\nMUSIC\n)", lambda m: m.group(1) + body, s, flags=re.S)
    txt.write_text(s, "utf-8", newline="\n")
