"""Download the soundtrack and prepare it for the game (game/assets/music/<mood>_<n>.ogg).

    python dev/music/fetch.py            needs FREESOUND_KEY and ffmpeg
A mood is menu, camp, day, night, fight or emission. Delete an .ogg to drop a piece; add a line to add one.
"""
import json, os, pathlib, subprocess, sys, urllib.parse, urllib.request
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "audio"))
import freesound as fs
ROOT = pathlib.Path(__file__).resolve().parents[2]
RAW, OUT = ROOT / "tools/music/found", ROOT / "game/assets/music"
KARA = "a:Ariu_Kara/"
#  mood, number, source (f: Freesound id, a: archive.org item/file prefix), start s, length s
T = [
 ("menu", 1, "f:718498", 0, 0), ("menu", 2, "f:875527", 0, 0), ("menu", 3, "f:668788", 0, 0),
 ("camp", 1, "f:734590", 0, 0), ("camp", 2, "f:656016", 0, 0), ("camp", 3, "f:324865", 0, 0), ("camp", 4, "f:686210", 0, 0),
 ("day", 1, KARA + "01", 0, 300), ("day", 2, "f:417156", 0, 0), ("day", 3, KARA + "05", 0, 300), ("day", 4, "f:418093", 0, 0),
 ("day", 5, "f:682814", 0, 0), ("day", 6, KARA + "07", 0, 0), ("day", 7, "f:684130", 0, 0),
 ("night", 1, KARA + "02", 0, 300), ("night", 2, "f:343755", 0, 0), ("night", 3, KARA + "08", 0, 0), ("night", 4, KARA + "09", 0, 0), ("night", 5, "f:777335", 0, 0), ("night", 6, "f:511434", 0, 0),
 ("fight", 1, "f:571626", 0, 0), ("fight", 2, "f:474654", 0, 0), ("fight", 3, "f:416447", 0, 0),
 ("emission", 1, KARA + "04", 0, 240), ("emission", 2, KARA + "10", 0, 0),
]
def source(s):
    k, v = s.split(":", 1)
    if k == "f":
        p = RAW / f"{v}.ogg"
        m = fs.call(f"sounds/{v}/", fields="id,name,username,license,previews,url")
        if not p.exists(): p.write_bytes(urllib.request.urlopen(m["previews"]["preview-hq-ogg"], timeout=120).read())
        return p, (m["name"], m["username"], {"0": "CC0", "BY": "CC BY", "NC": "CC BY-NC", "S": "Sampling+"}[fs.LIC(m["license"])], m["url"])
    item, pre = v.split("/")
    d = json.load(urllib.request.urlopen("https://archive.org/metadata/" + item, timeout=60))
    f = next(x["name"] for x in d["files"] if x["name"].startswith(pre) and x["name"].endswith(".mp3"))
    p = RAW / f"{item}_{pre}.mp3"
    if not p.exists(): p.write_bytes(urllib.request.urlopen("https://archive.org/download/" + item + "/" + urllib.parse.quote(f), timeout=300).read())
    return p, (f[:-4], "Ariu Kara (Nenormalizm Records)", "CC BY-NC-SA 3.0", "https://archive.org/details/" + item)
def main():
    RAW.mkdir(parents=True, exist_ok=True); OUT.mkdir(parents=True, exist_ok=True)
    rows = []
    for mood, n, s, t0, dur in T:
        p, c = source(s)
        cut = (["-t", str(dur)] if dur else [])
        af = ("silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,"
              "afade=t=in:d=6,areverse,afade=t=in:d=0.6,loudnorm=I=-18:TP=-1.5:LRA=11")
        dst = OUT / f"{mood}_{n}.ogg"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(t0), *cut, "-i", str(p), "-map", "a:0", "-af", af, "-ar", "44100", "-ac", "2", "-c:a", "libvorbis", "-q:a", "3", str(dst)], check=True)
        rows.append((f"{mood}_{n}", *c)); print(dst.name, dst.stat().st_size // 1024, "KB", c[0], "|", c[1], flush=True)
    (ROOT / "dev/music/credits.json").write_text(json.dumps(rows, indent=1, ensure_ascii=False), "utf8", newline="\n")
if __name__ == "__main__":
    main()
