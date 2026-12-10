"""Download Mesh2Motion's animations (CC0) into tools/anim (not in git), then run bake.py.

    python dev/anim/fetch.py
"""
import pathlib, subprocess, sys, urllib.request, zipfile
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
for k in ("human", "fox"):
    subprocess.run(["node", str(HERE / "dump.mjs"), str(OUT / k), str(OUT / (k + ".json"))], check=True)
subprocess.run([sys.executable, str(HERE / "bake.py")], check=True)
