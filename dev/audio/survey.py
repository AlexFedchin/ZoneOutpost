"""Length, level and number of separate hits in every raw recording (tools/audio)."""
import pathlib, subprocess, sys
import numpy as np
ROOT = pathlib.Path(__file__).resolve().parents[2]
def load(p, sr=48000, ch=1):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", str(p), "-f", "f32le", "-ac", str(ch), "-ar", str(sr), "-"], capture_output=True)
    return np.frombuffer(r.stdout, np.float32).reshape(-1, ch)
def onsets(x, sr=48000, gap=0.12, rise=12.0):
    n = int(sr * 0.005)
    m = np.abs(x).max(1)
    e = 20 * np.log10(np.array([m[i:i + n].max() for i in range(0, len(m) - n, n)]) + 1e-5)
    out, last = [], -9
    for i in range(1, len(e)):
        if e[i] > e.max() - 22 and e[i] - e[max(0, i - 12):i].min() > rise and (i - last) * 0.005 > gap:
            out.append(i * n); last = i
    return out
if __name__ == "__main__":
    for p in sorted((ROOT / "tools/audio").rglob("*.wav")):
        if sys.argv[1:] and sys.argv[1] not in str(p): continue
        x = load(p)
        if not len(x): print("EMPTY", p.name); continue
        o = onsets(x)
        db = lambda v: 20 * np.log10(v + 1e-6)
        print(f"{p.parent.name[:1]} {p.stem[:62]:62} {len(x)/48000:6.1f}s peak {db(np.abs(x).max()):5.1f} rms {db(np.sqrt((x**2).mean())):6.1f} hits {len(o):3} {[round(a/48000,2) for a in o[:9]]}")
