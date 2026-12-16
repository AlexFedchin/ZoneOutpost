"""Download Mesh2Motion's animations (CC0) into tools/anim (not in git), then run bake.py.

    python dev/anim/fetch.py
"""
import json, os, pathlib, subprocess, sys, urllib.request, zipfile
HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parent.parent / "tools/anim"
URL = "https://codeload.github.com/Mesh2Motion/mesh2motion-app/zip/refs/heads/main"
OUT.mkdir(parents=True, exist_ok=True)
z = OUT / "m2m.zip"
if not z.exists() or "--again" in sys.argv:
    urllib.request.urlretrieve(URL, z)
with zipfile.ZipFile(z) as f:
    for n in f.namelist():
        p = n.split("/", 1)[1]
        if any(p.startswith(f"static/assets/{k}/animations/") for k in ("human", "fox")) and n.endswith(".glb"):
            t = OUT / p.split("/")[2] / pathlib.Path(p).name
            t.parent.mkdir(exist_ok=True)
            t.write_bytes(f.read(n))
# other animals, for their attacks, flinches and deaths (see OTHERS in bake.py)
SRC = OUT / "src"; SRC.mkdir(exist_ok=True)
def get(url, **h):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", **h})).read()
if not (SRC / "wolf.glb").exists():
    (SRC / "wolf.glb").write_bytes(get("https://static.poly.pizza/f1d12388-e39b-4157-b32a-646a1d089fc4.glb"))
for n, uid in (("hound", "9ba667a2ee204895a8d7108b183d992e"), ("infernal", "ac1e409e177246d69045b1b7dbd8acb2")):
    if not (SRC / f"{n}.glb").exists():
        info = json.loads(get(f"https://api.sketchfab.com/v3/models/{uid}/download", Authorization="Token " + os.environ["SKETCHFAB_TOKEN"]))
        (SRC / f"{n}.glb").write_bytes(get(info["glb"]["url"]))
# Mixamo clips (tools/anim/mixamo/<name>.fbx, from the user) to src/mx_<name>.glb with fbx2gltf (npm, in tools/gltf)
FBX2 = HERE.parent.parent / "tools/gltf/node_modules/fbx2gltf/bin/Windows_NT/FBX2glTF.exe"
for f in sorted((OUT / "mixamo").glob("*.fbx")):
    if not (SRC / f"mx_{f.stem}.glb").exists():
        if not FBX2.exists():
            subprocess.run("npm install fbx2gltf", cwd=FBX2.parents[4], shell=True, check=True)
        subprocess.run([str(FBX2), "--binary", "--input", str(f), "--output", str(SRC / f"mx_{f.stem}")], check=True)
for k in ("human", "fox", "src"):
    subprocess.run(["node", str(HERE / "dump.mjs"), str(OUT / k), str(OUT / (k + ".json"))], check=True)
subprocess.run([sys.executable, str(HERE / "bake.py")], check=True)
