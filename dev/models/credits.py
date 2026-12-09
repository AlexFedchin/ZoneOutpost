"""Rewrites the model table in CREDITS.md from info.json (only models the game uses)."""
import json, pathlib, re
H = pathlib.Path(__file__).resolve().parent
R = H.parent.parent
info = json.loads((H / "info.json").read_text("utf-8"))
used = {p.stem for p in (R / "game/assets/m").glob("*.glb")}
code = "".join(p.read_text("utf-8") for p in (R / "game/scripts").glob("*.gd"))
rows = [(v["title"].strip(), v) for k, v in info.items() if k in used and '"%s"' % k in code]
rows.sort(key=lambda r: r[0].lower())
t = (R / "CREDITS.md").read_text("utf-8").replace("\r\n", "\n")
new = ["| Asset | Author | Licence | Link |", "|---|---|---|---|",
       "| Stalker (Mercenary) | KpecT18 | CC Attribution | https://sketchfab.com/3d-models/stalker-mercenary-4d1c5aa051aa4914b973596e576577af |",
       "| AK-74 | madridista_9248 | CC Attribution | https://sketchfab.com/3d-models/ak-74-44c6581b852a4a03a0cd509be06f0dd8 |"]
for n, v in rows:
    new.append("| %s | %s | %s | %s |" % (n.replace("|", "/"), v["author"].replace("|", "/"), v["licence"], v["url"]))
t = re.sub(r"(## 3D models \(Sketchfab\)\n\n).*?(?=\n## )", lambda m: m.group(1) + "\n".join(new) + "\n\nMost models were simplified or had their textures reduced, and are weathered by a shader. The first-person arms and AK-74M combine work by creationwasteland (rifle), DJMaesen (arms) and ccransh (animation).\n", t, flags=re.S)
t = re.sub(r"(## Textures\n\n).*?(?=\n## )", lambda m: m.group(1) + ", ".join(sorted({p.name.split("_")[0] for p in (R / "game/assets/tex").glob("*_Color.jpg")})) + ": [ambientCG](https://ambientcg.com) (CC0).\n", t, flags=re.S)
(R / "CREDITS.md").write_text(t, "utf-8", newline="\n")
print(len(rows) + 2, "models credited")
