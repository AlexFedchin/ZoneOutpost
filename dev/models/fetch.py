"""Download the Sketchfab models listed in models.txt into tools/sketchfab (not in git).

    python dev/models/fetch.py [name ...]     (only those, if given)

Needs SKETCHFAB_TOKEN. Skips what is already there. Only CC0 / CC BY models are
accepted. Writes info.json (author, licence, link) next to this file.
"""
import json, os, pathlib, sys, time, urllib.error, urllib.request

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parent.parent / "tools" / "sketchfab"
API = "https://api.sketchfab.com/v3/models/"
OK = ("CC Attribution", "CC0 Public Domain")

def get(url, auth=False):
    h = {"User-Agent": "Mozilla/5.0"}
    if auth:
        h["Authorization"] = "Token " + os.environ["SKETCHFAB_TOKEN"]
    return urllib.request.urlopen(urllib.request.Request(url, headers=h), timeout=180).read()

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    infof = HERE / "info.json"
    info = json.loads(infof.read_text("utf-8")) if infof.exists() else {}
    for line in (HERE / "models.txt").read_text("utf-8").splitlines():
        line = line.split("#")[0].strip()
        if not line:
            continue
        name, uid = line.split()[:2]
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        dst = OUT / (name + ".glb")
        if dst.exists() and name in info and info[name]["uid"] == uid:
            continue
        try:
            m = json.loads(get(API + uid, True))
            lic = (m.get("license") or {}).get("label", "?")
            if lic not in OK:
                print("SKIP", name, "licence:", lic); continue
            d = json.loads(get(API + uid + "/download", True))
            if "glb" not in d:
                print("SKIP", name, "no glb:", list(d)); continue
            data = get(d["glb"]["url"])
            dst.write_bytes(data)
            info[name] = {"uid": uid, "title": m["name"], "author": m["user"]["displayName"], "licence": lic,
                          "url": m["viewerUrl"], "faces": m.get("faceCount")}
            infof.write_text(json.dumps(info, indent=1, ensure_ascii=False), "utf-8")
            print("ok", name, round(len(data) / 1e6, 1), "MB", m.get("faceCount"))
            time.sleep(0.5)
        except urllib.error.HTTPError as e:
            print("FAIL", name, e.code, e.read()[:120])
            if e.code == 429:
                sys.exit("rate limited: run again later")
        except Exception as e:
            print("FAIL", name, repr(e)[:150])

main()
