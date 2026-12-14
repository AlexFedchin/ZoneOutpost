"""Search and fetch from Freesound through its API (needs FREESOUND_KEY).

    python dev/audio/freesound.py search "dark guitar" [min s] [max s]
    python dev/audio/freesound.py get <id> ...       -> tools/audio/fsd/<id>.wav and dev/audio/freesound.json
    python dev/audio/freesound.py put <id> <name>    -> game/assets/sfx/<name>.ogg as it is (the preview: no ffmpeg needed)
"""
import json, os, pathlib, subprocess, sys, urllib.parse, urllib.request
sys.stdout.reconfigure(encoding="utf8", errors="replace")
ROOT = pathlib.Path(__file__).resolve().parents[2]
def call(path, **q):
    r = urllib.request.Request("https://freesound.org/apiv2/" + path + "?" + urllib.parse.urlencode(q), headers={"Authorization": "Token " + os.environ["FREESOUND_KEY"]})
    return json.load(urllib.request.urlopen(r, timeout=60))
LIC = lambda l: "0" if "zero" in l else "NC" if "/by-nc" in l else "S" if "sampling" in l else "BY"
def search(q, lo=0, hi=3600, n=12):
    d = call("search/text/", query=q, filter=f"duration:[{lo} TO {hi}]", sort="score", page_size=n, fields="id,name,username,license,duration,avg_rating,num_ratings,num_downloads,description,tags")
    print("##", q, d["count"])
    for s in d["results"]:
        print(f" {s['id']} {LIC(s['license']):2} {s['duration']:5.1f}s *{s['avg_rating']:.1f}/{s['num_ratings']} dl{s.get('num_downloads',0)} {s['username'][:14]}: {s['name'][:46]} | {' '.join(s['description'].split())[:70]}")
def _credit(i, s):
    f = ROOT / "dev/audio/freesound.json"; j = json.loads(f.read_text("utf8")) if f.exists() else {}
    j[str(i)] = {"name": s["name"], "author": s["username"], "licence": {"0": "CC0", "BY": "CC BY", "NC": "CC BY-NC", "S": "Sampling+"}[LIC(s["license"])], "url": s["url"]}
    f.write_text(json.dumps(j, indent=1, ensure_ascii=False), "utf8", newline="\n")
def put(i, name):
    s = call(f"sounds/{i}/", fields="id,name,username,license,previews,url,duration")
    out = ROOT / "game/assets/sfx" / f"{name}.ogg"
    out.write_bytes(urllib.request.urlopen(s["previews"]["preview-hq-ogg"], timeout=120).read())
    _credit(i, s)
    print("put", i, "->", out.name, s["name"], s["duration"])
def get(i):
    s = call(f"sounds/{i}/", fields="id,name,username,license,previews,url,duration")
    out = ROOT / "tools/audio/fsd" / f"{i}.wav"
    tmp = out.with_suffix(".ogg"); tmp.write_bytes(urllib.request.urlopen(s["previews"]["preview-hq-ogg"], timeout=120).read())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(tmp), str(out)], check=True); tmp.unlink()
    f = ROOT / "dev/audio/freesound.json"; j = json.loads(f.read_text("utf8")) if f.exists() else {}
    j[str(i)] = {"name": s["name"], "author": s["username"], "licence": {"0": "CC0", "BY": "CC BY", "NC": "CC BY-NC", "S": "Sampling+"}[LIC(s["license"])], "url": s["url"]}
    f.write_text(json.dumps(j, indent=1, ensure_ascii=False), "utf8", newline="\n")
    print("got", i, s["name"], s["duration"])
if __name__ == "__main__":
    if sys.argv[1] == "search": search(sys.argv[2], *map(int, sys.argv[3:5]))
    elif sys.argv[1] == "put": put(sys.argv[2], sys.argv[3])
    else: [get(i) for i in sys.argv[2:]]
