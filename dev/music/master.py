"""Turn the takes (tools/music/<name>_<seed>.wav) into game/assets/music/<name>.ogg and <name>b.ogg:
even loudness, trimmed silence, soft ends.    python dev/music/master.py
Delete an .ogg to drop that piece: sfx.gd plays whichever exist."""
import pathlib, subprocess
ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC, OUT = ROOT / "tools/music", ROOT / "game/assets/music"
OUT.mkdir(parents=True, exist_ok=True)
for src in sorted(SRC.glob("*.wav")):
    n, seed = src.stem.rsplit("_", 1)
    dst = OUT / (n + ("" if seed == "11" else "b") + ".ogg")
    if dst.exists():
        continue
    af = ("silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,"
          "afade=t=in:d=5,areverse,afade=t=in:d=0.4,loudnorm=I=-18:TP=-1.5:LRA=11")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(src), "-af", af, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", str(dst)], check=True)
    print(dst.name, dst.stat().st_size // 1024, "KB")
