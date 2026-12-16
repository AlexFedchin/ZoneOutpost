"""The opening film's tension layers, cut from the user's MotionPulse BlackBox library:

    python dev/audio/intro_score.py

game/assets/music/intro_bed.ogg    a heavy sub drone under the chase (two copies crossfaded, ~55 s)
game/assets/music/intro_throb.ogg  a steady pulse at the drums' tempo, cut on whole beats and repeated (~45 s)
game/assets/sfx/bb_riser_dark.ogg     into the leap
game/assets/music/intro_screech.ogg   under the dog on him, cut dead by Vera's shot (5 s rising to its peak)
game/assets/sfx/bb_drone_hit.ogg      the pack seen
game/assets/sfx/bb_boom.ogg           under the kill and the impact
"""
import pathlib, subprocess
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
BB = pathlib.Path("D:/Наше/Футажи/VideoCopilot - MotionPulse BlackBox & Shockwave/MotionPulse_BlackBox_24-Bit_Wav")
SR = 48000

def load(rel: str) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(BB / rel), "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()

def rms_db(x: np.ndarray) -> float:
    return 20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-9)

def level(x: np.ndarray, db: float) -> np.ndarray:
    x = x * 10 ** ((db - rms_db(x)) / 20)
    peak = np.abs(x).max()
    return x / peak * 0.97 if peak > 0.97 else x

def fade(x: np.ndarray, a: float, b: float) -> np.ndarray:
    x = x.copy()
    na, nb = int(a * SR), int(b * SR)
    if na:
        x[:na] *= np.linspace(0, 1, na)[:, None]
    if nb:
        x[-nb:] *= np.linspace(1, 0, nb)[:, None]
    return x

def xfade(a: np.ndarray, b: np.ndarray, sec: float) -> np.ndarray:
    n = int(sec * SR)
    k = np.sin(np.linspace(0, np.pi / 2, n))[:, None]
    return np.concatenate([a[:-n], a[-n:] * np.cos(np.linspace(0, np.pi / 2, n))[:, None] + b[:n] * k, b[n:]])

def period(x: np.ndarray, lo: float, hi: float) -> float:
    """The beat of a pulse, from the autocorrelation of its onsets, in seconds."""
    m = x.mean(1)
    hop = 48
    env = np.sqrt(np.convolve(m ** 2, np.ones(hop) / hop, "same")[::hop])
    on = np.maximum(np.diff(env), 0)
    ac = np.correlate(on, on, "full")[len(on) - 1:]
    a, b = int(lo * SR / hop), int(hi * SR / hop)
    k = a + int(np.argmax(ac[a:b]))
    # refine round the peak
    y0, y1, y2 = ac[k - 1], ac[k], ac[k + 1]
    k = k + 0.5 * (y0 - y2) / (y0 - 2 * y1 + y2)
    return k * hop / SR

def save(x: np.ndarray, out: pathlib.Path) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", str(out)],
                   input=x.astype(np.float32).tobytes(), check=True)
    print(out.relative_to(ROOT), f"{len(x) / SR:.1f}s", f"{rms_db(x):.1f} dB")

music, sfx = ROOT / "game/assets/music", ROOT / "game/assets/sfx"

bed = load("VELOCITY/Atmospheric/Bass_Atmospheric_Heavy_02.wav")
save(fade(level(xfade(bed, bed, 4.0), -15.0), 3.0, 3.0), music / "intro_bed.ogg")

throb = load("SIGNAL/Pulses/Pulses_06.wav")
p = period(throb, 0.45, 0.8)
beats = int((len(throb) / SR - 0.5) / p)
one = throb[: int(round(beats * p * SR))]
loop = one
for _ in range(2):
    loop = xfade(loop, one, 0.02)
save(fade(level(loop, -16.0), 0.0, 2.0), music / "intro_throb.ogg")
print(f"  throb beat {p:.4f} s ({60 / p:.1f} bpm), {beats} beats a copy")

dark = load("TRAILER/0026_dark riser short 2.wav")
save(fade(level(dark, -14.0), 0.0, 0.3), sfx / "bb_riser_dark.ogg")

scr = load("TRAILER/0026_screeching riser 1.wav")
env = np.convolve(np.abs(scr.mean(1)), np.ones(SR // 4) / (SR // 4), "same")
top = int(np.argmax(env))          # cut at its loudest, so the shot lands on the peak
save(fade(level(scr[max(0, top - 5 * SR):top], -16.0), 1.5, 0.0), music / "intro_screech.ogg")

save(fade(level(load("VELOCITY/Drones/Drones_Heavy_04.wav"), -12.0), 0.05, 2.5), sfx / "bb_drone_hit.ogg")
save(fade(level(load("TRAILER/Boom 004.wav"), -10.0), 0.0, 0.5), sfx / "bb_boom.ogg")
