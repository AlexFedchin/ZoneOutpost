"""Nodes, bones, meshes (with bounds) and animations of a .glb:  python dev/gltfinfo.py file.glb"""
import json, struct, sys
sys.stdout.reconfigure(encoding="utf8")
d = open(sys.argv[1], "rb").read()
j = json.loads(d[20:20 + struct.unpack("<I", d[12:16])[0]])
bones = {b for s in j.get("skins", []) for b in s["joints"]}
for i, n in enumerate(j["nodes"]):
    m = j["meshes"][n["mesh"]] if "mesh" in n else None
    b = [(p.get("material"), [round(x, 2) for x in j["accessors"][p["attributes"]["POSITION"]]["min"]], [round(x, 2) for x in j["accessors"][p["attributes"]["POSITION"]]["max"]]) for p in m["primitives"]] if m else ""
    print(i, "bone" if i in bones else "", n.get("name"), "skin" if "skin" in n else "", b)
print("anims", [a.get("name") for a in j.get("animations", [])])
