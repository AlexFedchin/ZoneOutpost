"""Turn the best take of every track (tools/music) into game/assets/music/<name>.ogg.

    python dev/music/master.py            even loudness, trimmed silence, soft ends
    python dev/music/master.py day1=42    use the take made with seed 42 (default: PICK, then 11)
"""
import pathlib, subprocess, sys
ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC, OUT = ROOT / "tools/music", ROOT / "game/assets/music"
PICK = {}
PICK.update(a.split("=") for a in sys.argv[1:])
OUT.mkdir(parents=True, exist_ok=True)
for n in sorted({p.stem.rsplit("_", 1)[0] for p in SRC.glob("*.wav")}):
    src = SRC / f"{n}_{PICK.get(n, 11)}.wav"
    af = ("silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,"
          "afade=t=in:d=5,areverse,afade=t=in:d=0.4,loudnorm=I=-18:TP=-1.5:LRA=11")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(src), "-af", af, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", str(OUT / (n + ".ogg"))], check=True)
    print(n, src.name, (OUT / (n + ".ogg")).stat().st_size // 1024, "KB")
