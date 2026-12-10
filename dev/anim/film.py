"""Film the scenes of dev/stage.gd (hidden, silent) as videos.

    python dev/anim/film.py <folder> [take ...]
"""
import pathlib, subprocess, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
TAKES = "m_husk m_brute m_snork m_dog m_tushkano guard fight dies walk turn camp".split()
out = pathlib.Path(sys.argv[1]).resolve(); out.mkdir(parents=True, exist_ok=True)
for t in sys.argv[2:] or TAKES:
    avi = out / (t + ".avi")
    a = [sys.executable, str(ROOT / "dev/hidden.py"), f"engine:--write-movie", f"engine:{avi}", "engine:--fixed-fps", "engine:30", "engine:--resolution", "engine:960x540"]
    a += ["engine:res://camp.tscn", "engine:--quit-after", "engine:300"] if t == "camp" else ["engine:res://dev/stage.tscn", f"--take={t}"]
    r = subprocess.run(a, capture_output=True, text=True)
    log = (ROOT / "dev/hidden.log").read_text("utf8", "replace")
    bad = [l for l in log.splitlines() if "SCRIPT ERROR" in l]
    if avi.exists():
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", "0.4", "-i", str(avi), "-an", "-vf", "scale=960:540", "-pix_fmt", "yuv420p", "-c:v", "libx264", "-crf", "22", "-movflags", "+faststart", str(out / (t + ".mp4"))])
        avi.unlink()
    print(t, r.stdout.strip()[:60], bad[:2], flush=True)
