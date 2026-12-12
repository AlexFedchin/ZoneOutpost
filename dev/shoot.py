"""Take the shots of a dev/views file in several runs (a run is cut off after 10 minutes), and make the sheet.

    python dev/shoot.py <views.json> <folder> [names,or,prefixes*] [game arguments, such as --trip]
"""
import json, os, pathlib, subprocess, sys, tempfile
HERE = pathlib.Path(__file__).resolve().parent
views, out = json.load(open(sys.argv[1], encoding="utf8")), pathlib.Path(sys.argv[2]).resolve()
rest = sys.argv[3:]
args = [a for a in rest if a.startswith("-") or a.startswith("engine:")]
want = [w for a in rest if a not in args for w in a.split(",")]
if want:
    views = [v for v in views if any(v["name"] == w or w.endswith("*") and v["name"].startswith(w[:-1]) for w in want)]
out.mkdir(parents=True, exist_ok=True)
for i in range(0, len(views), 24):
    f = pathlib.Path(tempfile.gettempdir()) / f"views_{os.getpid()}_{i}.json"
    f.write_text(json.dumps(views[i:i + 24]), "utf8")
    subprocess.run([sys.executable, str(HERE / "hidden.py"), f"--views={f}", f"--shots={out}", *args])
    log = pathlib.Path(os.environ.get("ZO_LOG") or HERE / "hidden.log").read_text("utf8", "replace")
    bad = [l for l in log.splitlines() if "SCRIPT ERROR" in l]
    print(*bad[:5], sep="\n")
missing = [v["name"] for v in views if not (out / (v["name"] + ".jpg")).exists() and "titles" not in v]
print("missing:", missing)
subprocess.run([sys.executable, str(HERE / "contact.py"), str(out)])
