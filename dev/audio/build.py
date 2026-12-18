"""Cut the raw recordings in tools/audio into the game's sounds (game/assets/sfx/*.ogg).

    python dev/audio/build.py [name-filter]

Needs ffmpeg and numpy. Raw sources (not in git):
  s:<part of file name>  tools/audio/sonniss   Sonniss GDC 2026 bundle (the user's library)
  f:<id>                 tools/audio/fsd       Freesound recordings, from the FSD50K dataset
"""
import pathlib, subprocess, sys
import numpy as np
from survey import load
ROOT = pathlib.Path(__file__).resolve().parents[2]
RAW, OUT = ROOT / "tools/audio", ROOT / "game/assets/sfx"
SR = 48000
ONLY = sys.argv[1] if len(sys.argv) > 1 else ""
_cache = {}

def src(s, ch=1):
    k = (s, ch)
    if k not in _cache:
        kind, pat = s.split(":", 1)
        fs = [RAW / "fsd" / (pat + ".wav")] if kind == "f" else sorted((RAW / "sonniss").glob(f"*{pat}*"))
        if not fs or not fs[0].exists():
            raise SystemExit("no source for " + s)
        _cache[k] = load(fs[0], SR, ch)
    return _cache[k]

def db(v): return 10 ** (v / 20)
def fade(x, a, b):
    a, b = min(len(x), int(a * SR)), min(len(x), int(b * SR))
    x = x.copy()
    if a: x[:a] *= np.linspace(0, 1, a)[:, None]
    if b: x[-b:] *= (np.linspace(1, 0, b) ** 1.5)[:, None]
    return x
def peak(x, v=-2.0): return x * db(v) / max(1e-6, np.abs(x).max())
def speed(x, r):
    n = int(len(x) / r); i = np.linspace(0, len(x) - 1.001, n); j = i.astype(int); f = (i - j)[:, None]
    return x[j] * (1 - f) + x[j + 1] * f

def save(name, x, q=4, af=""):
    p = OUT / (name + ".ogg")
    a = ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]), "-i", "-"]
    if af: a += ["-af", af]
    subprocess.run(a + ["-ar", "44100", "-c:a", "libvorbis", "-q:a", str(q), str(p)], input=x.astype(np.float32).tobytes(), check=True)
    print(f"{name:24} {len(x)/SR:6.2f}s {p.stat().st_size//1024:5} KB")

def one(name, s, t0=0.0, dur=None, out=0.15, rate=1.0, v=-2.0, af="", ch=1, pre=""):
    """One cut. t0/dur in seconds. pre: an ffmpeg filter applied before the level is set (af: after)."""
    if ONLY not in name: return
    x = src(s, ch)[int(t0 * SR):]
    if dur: x = x[:int(dur * SR)]
    x = speed(x, rate) if rate != 1 else x
    if pre: x = filt(fade(x, 0.004, 0.02), pre)
    save(name, peak(fade(x, 0.004, out), v), af=af)

def filt(x, af):
    """An ffmpeg filter over a buffer (it may come back longer, e.g. with apad)."""
    r = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]), "-i", "-", "-af", af, "-f", "f32le", "-"], input=x.astype(np.float32).tobytes(), capture_output=True, check=True)
    return np.frombuffer(r.stdout, np.float32).reshape(-1, x.shape[1]).copy()

def hits(name, s, n, length=0.45, gap=0.3, t=(0, 1e9), skip=0, v=-2.0, af="", thresh=-20, pre=0.012):
    """n separate hits (steps, taps, calls) out of one recording: the ones of most typical loudness."""
    if ONLY not in name: return
    x = src(s)[int(t[0] * SR):int(min(t[1] * SR, 1e12))]
    w = int(SR * 0.004)
    e = np.abs(x[:len(x) // w * w, 0]).reshape(-1, w).max(1)
    d = 20 * np.log10(e + 1e-6)
    on, last = [], -1e9
    for i in range(len(d)):
        a = d[max(0, i - 15):i]
        if d[i] > d.max() + thresh and (len(a) == 0 or d[i] - a.min() > 9) and (i - last) * w > gap * SR:
            on.append(i * w); last = i
    cut = []
    for k, o in enumerate(on):
        end = min(o + int(length * SR), on[k + 1] - int(0.02 * SR) if k + 1 < len(on) else len(x))
        c = x[max(0, o - int(pre * SR)):end]
        if len(c) > 0.04 * SR: cut.append(c)
    cut = cut[skip:]
    med = np.median([np.abs(c).max() for c in cut])
    cut = sorted(cut, key=lambda c: abs(np.log(np.abs(c).max() / med)))[:n]
    if len(cut) < n: print("  !", name, "only", len(cut), "of", n)
    for k, c in enumerate(cut):
        save(f"{name}_{k+1}", peak(fade(c, 0.003, min(0.12, len(c) / SR * 0.5)), v), af=af)

def loop(name, s, t0, dur, rms=-24.0, xf=3.0, ch=2, q=3, af=""):
    """A seamless loop: the end is cross-faded (equal power) into the start."""
    if ONLY not in name: return
    x = src(s, ch)[int(t0 * SR):]
    if af:
        r = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-af", af, "-f", "f32le", "-"], input=x.astype(np.float32).tobytes(), capture_output=True)
        x = np.frombuffer(r.stdout, np.float32).reshape(-1, ch)
    n, f = int(dur * SR), int(xf * SR)
    n = min(n, len(x) - f)
    y = x[:n].copy()
    t = np.linspace(0, np.pi / 2, f)[:, None]
    y[:f] = x[:f] * np.sin(t) + x[n:n + f] * np.cos(t)
    y *= db(rms) / np.sqrt((y ** 2).mean())
    # soft ceiling, so that raising a quiet recording can't clip
    y = np.tanh(y / 0.9) * 0.9
    save(name, y, q)

def mix(name, parts, dur, v=-1.5, out=0.4, drive=1.0):
    """Layers: (source, t0, gain dB, speed, delay s[, seconds of the source to use])."""
    if ONLY not in name: return
    y = np.zeros((int(dur * SR), 1))
    for s, t0, g, r, at, *use in parts:
        x = src(s)[int(t0 * SR):int((t0 + (use[0] if use else dur * r + 0.1)) * SR)]
        x = speed(fade(x, 0, 0.04) if use else x, r)
        x = x / max(1e-6, np.abs(x).max()) * db(g)
        o = int(at * SR); m = min(len(x), len(y) - o)
        y[o:o + m] += x[:m]
    y = np.tanh(y * drive)
    save(name, peak(fade(y, 0.001, out), v), q=5)

def seam(y, dur, xf):
    """The first dur seconds of y, with the xf seconds after them cross-faded (equal power) into the start."""
    n, f = int(dur * SR), int(xf * SR)
    n = min(n, len(y) - f)
    out = y[:n].copy()
    t = np.linspace(0, np.pi / 2, f)[:, None]
    out[:f] = y[:f] * np.sin(t) + y[n:n + f] * np.cos(t)
    return out

def level(y, rms):
    y = y * db(rms) / np.sqrt((y ** 2).mean())
    return np.tanh(y / 0.9) * 0.9

def layers(name, parts, dur, rms=-26.0, xf=3.0, q=3):
    """A seamless mono loop of layers: (source, t0, gain dB, speed, at s[, seconds of the source[, filter]]).
    A layer given a length is one event (faded in and out); without one it runs the whole loop. Each layer's peak is set to its gain."""
    if ONLY not in name: return
    n = int((dur + xf) * SR)
    y = np.zeros((n, 1))
    for s, t0, g, r, at, *more in parts:
        use = more[0] if more else None
        x = src(s)[int(t0 * SR):int((t0 + (use or (dur + xf) * r + 0.1)) * SR)]
        if len(more) > 1 and more[1]: x = filt(x, more[1])
        x = speed(x, r) if r != 1 else x
        if use: x = fade(x, 0.01, min(0.3, use / 3))
        x = x / max(1e-6, np.abs(x).max()) * db(g)
        o = int(at * SR); m = min(len(x), n - o)
        y[o:o + m] += x[:m]
    save(name, level(seam(y, dur, xf), rms), q)

def scatter(name, s, dur, every=(1.5, 2.3), t=(0, 1e9), rate=(0.84, 0.96), calm=0.3, rms=-28.0, pre="", seed=7, q=3):
    """A seamless mono loop of separate hits from one recording laid out unevenly: a swing pushed by the wind,
    creaking at each turn, louder in a gust, slower and still between gusts. The hits wrap round the end, so there is no seam."""
    if ONLY not in name: return
    x = src(s)[int(t[0] * SR):int(min(t[1] * SR, 1e12))]
    if pre: x = filt(x, pre)
    w = int(SR * 0.01)
    e = 20 * np.log10(np.abs(x[:len(x) // w * w, 0]).reshape(-1, w).max(1) + 1e-6)
    on, last = [], -1e9
    for i in range(1, len(e)):
        a = e[max(0, i - 20):i]
        if e[i] > e.max() - 18 and e[i] - a.min() > 10 and (i - last) * w > 0.5 * SR:
            on.append(i * w); last = i
    cuts = [x[o - w:min(o + int(1.3 * SR), on[k + 1] - w if k + 1 < len(on) else len(x))] for k, o in enumerate(on) if o > w]
    cuts = [c for c in cuts if len(c) > 0.25 * SR]
    print(f"  {name}: {len(cuts)} hits to choose from")
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    y = np.zeros((n, 1))
    tt = np.arange(n) / SR
    gust = 0.5 + 0.3 * np.sin(2 * np.pi * 2 * tt / dur + 1.0) + 0.2 * np.sin(2 * np.pi * 5 * tt / dur + 2.0)      # whole cycles: it loops
    at = 0.0
    while at < dur:
        k = gust[int(at * SR)]
        if k > calm:
            c = speed(cuts[rng.integers(len(cuts))], rng.uniform(*rate))
            c = fade(c, 0.003, 0.15) * k ** 1.5 * db(rng.uniform(-4, 0))
            np.add.at(y, (int(at * SR) + np.arange(len(c))) % n, c)
        at += rng.uniform(*every) * (1.3 - 0.5 * k)
    save(name, level(y, rms), q)

def worn(name, s, t0, dur, noise, rate=0.94, lead=1.5, gap=2.5, rms=-23.0, drive=2.2, seed=3):
    """A song through a worn camp loudspeaker: slowed, with wow and flutter, overdriven, squeezed into a horn's
    narrow band, old record crackle under it, a few drop-outs of a bad contact and a slap of echo off the huts.
    It loops with a pause of crackle between the end and the start."""
    if ONLY not in name: return
    rng = np.random.default_rng(seed)
    x = fade(src(s)[int(t0 * SR):int((t0 + dur) * SR)], 0.05, 0.8)
    m = int(len(x) / rate); tt = np.arange(m) / SR
    wob = 1 + 0.006 * np.sin(2 * np.pi * 0.45 * tt) + 0.003 * np.sin(2 * np.pi * 0.13 * tt + 1) + 0.0015 * np.sin(2 * np.pi * 6.3 * tt)
    p = np.cumsum(rate * wob); p = p[p < len(x) - 2]
    j = p.astype(int); f = (p - j)[:, None]
    x = x[j] * (1 - f) + x[j + 1] * f
    for _ in range(3):                      # a loose contact: the sound sags for a moment
        a, l = rng.integers(len(x) // 10, len(x) * 9 // 10), int(rng.uniform(0.12, 0.4) * SR)
        x[a:a + l] *= (1 - 0.65 * np.sin(np.linspace(0, np.pi, l)) ** 0.5)[:, None]
    x = np.tanh(drive * x / np.abs(x).max()) / np.tanh(drive)
    n = int((lead + len(x) / SR + gap + 1.0) * SR)
    y = np.zeros((n, 1)); o = int(lead * SR); y[o:o + len(x)] = x
    c = src(noise)[int(5 * SR):]
    c = np.concatenate([c] * (n // len(c) + 1))[:n]
    y += c / np.sqrt((c ** 2).mean()) * np.sqrt((x ** 2).mean()) * db(-17)
    y = filt(y, "highpass=f=300,highpass=f=300,lowpass=f=3500,lowpass=f=3500,equalizer=f=1700:t=q:w=1.2:g=6,aecho=0.85:0.6:190|420:0.3|0.14")
    save(name, level(seam(y, n / SR - 1.0, 1.0), rms), q=4)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    # ---- rifle: layered from field recordings of real rifles
    R = ["f:432366", "f:410260", "f:410261", "f:410262", "f:399065"]
    mix("ak_1", [(R[0], 0.075, 0, 0.94, 0), (R[2], 0.09, -4, 0.97, 0)], 1.7, drive=1.2)
    mix("ak_2", [(R[0], 0.075, 0, 0.97, 0), (R[3], 0.07, -5, 0.92, 0)], 1.7, drive=1.2)
    mix("ak_3", [(R[0], 0.075, 0, 0.91, 0), (R[1], 0.0, -5, 1.0, 0)], 1.7, drive=1.2)
    mix("npc_shot_1", [(R[2], 0.09, 0, 0.94, 0), (R[0], 0.075, -6, 1.0, 0)], 2.2, drive=1.4)
    mix("npc_shot_2", [(R[3], 0.07, 0, 0.96, 0), (R[0], 0.075, -6, 0.95, 0)], 2.2, drive=1.4)
    one("shot_far_1", "f:387477", 0.22, 2.7, 1.0)
    one("shot_far_2", "f:431828", 1.42, 2.7, 1.0)
    one("dry_fire", "f:159704", 3.0, 0.5, 0.2)
    hits("ak_handle", "f:351778", 6, 0.6, 0.25)
    one("mag_out", "s:MECHLtch_Click_Deep", 0, 0.4)
    hits("mag_in", "s:OBJLug_Suitcase_Being_Locked", 3, 0.5, 0.35)
    hits("bolt", "f:333999", 3, 0.45, 0.35, t=(7, 22))
    for i, f in enumerate(["158993", "158997", "159003", "159004", "159007"]): one(f"casing_{i+1}", "f:" + f, 0.06, 1.2, 0.3, v=-6)
    for i, f in enumerate(["96635", "96630", "96636"]): one(f"ricochet_{i+1}", "f:" + f, 0, 1.4, 0.4)
    hits("imp_hard", "s:GOREMisc_Concrete", 1, 0.4, 0.2)
    hits("imp_dirt", "f:204026", 3, 0.4, 0.3)
    hits("imp_metal", "s:METLImpt_Metal_Bangs", 4, 0.7, 0.6, t=(0, 60))
    hits("imp_wood", "s:WOODImpt_Wooden_Hit", 3, 0.6, 0.6)
    one("imp_flesh_1", "f:423106", 0, 0.6); one("imp_flesh_2", "s:WOODImpt_Hit_Blood"); one("imp_flesh_3", "f:400174", 0.05, 0.5)
    # ---- footsteps
    hits("step_gravel", "f:398778", 8, 0.42, 0.28)
    hits("step_concrete", "f:72030", 8, 0.4, 0.4)
    hits("step_grass", "f:335176", 8, 0.36, 0.28)
    hits("step_wood", "f:405112", 5, 0.45, 0.5)
    hits("step_mud", "f:30934", 4, 0.5, 0.4)
    hits("step_metal", "f:39473", 6, 0.5, 0.4)
    one("land", "f:422751"); one("bodyfall_1", "f:346692", 0.4); one("bodyfall_2", "f:346694", 0.4)
    one("cloth_1", "s:ClothMovement24", 0.5, 1.2); one("cloth_2", "s:ClothMovement29", 0, 1.3); one("cloth_3", "s:SinglePats04")
    # ---- you
    hits("hurt", "f:218894", 4, 0.8, 1.0); hits("hurtb", "f:218895", 4, 0.8, 1.0)
    one("death", "f:396799", 0, 2.1, 0.3); one("breath", "s:HMNBrth_Panting", 0, 8.4, 0.3)
    one("medkit_rip", "s:OBJTape_VelcroRip29"); one("medkit_open", "s:Antique_Suitcase_Opening" if False else "s:OBJLug_Suitcase_Opening", 0.55, 1.1)
    one("medkit_pills", "f:181610", 0.1, 1.2, 0.3); one("medkit_tear", "f:174627", 1.6, 0.9, 0.3); one("bag_zip", "f:388479", 0.2, 1.3)
    one("syr_cap", "f:740045", 0.55, 0.35, 0.12); one("syr_gasp", "f:149111"); one("syr_sigh", "f:328656", 2.15, 0.62, 0.2); one("syr_press", "f:458424", 1.9, 0.37, 0.08, 0.7)
    hits("torch", "f:366897", 4, 0.25, 0.2)
    # ---- searching, trading, doors
    one("crate_open", "s:OBJLug_Suitcase_Opening", 0.6, 1.7, 0.3); one("crate_rummage", "s:OBJLug_Rumaging", 0.4, 3.2, 0.5)
    one("crate_empty", "s:OBJLug_Case_Closed06"); one("get_ammo", "f:383116", 1.25, 1.1, 0.3); one("get_item", "f:416286", 0.2, 1.4, 0.3)
    one("get_money", "s:Newspaper_Static", 0.1, 1.1, 0.3)
    one("coins_1", "f:400113"); one("coins_2", "f:400116"); one("upgrade", "f:386208" if False else "f:265311", 3.3, 1.6, 0.4)
    # ---- paper, pencil, PDA
    hits("pencil", "f:398271", 6, 0.3, 0.18); one("pencil_tick", "f:412155", 0.1, 0.45, 0.12)
    one("paper_up", "s:A4_Printing_Paper"); one("paper_down", "s:PAPRMisc_Antique_Books_Flicking", 0.15, 1.0, 0.3); hits("page", "f:426815", 4, 0.6, 0.4)
    one("stamp", "s:COMType_Typewriter_Space"); one("pda_on", "s:SBvr_Power_Button", 0.05, 0.7); one("pda_off", "s:SBvr_Power_Button", 0.36, 0.4)
    hits("pda_key", "s:SBvr_Mode_Select", 2, 0.25, 0.2); one("pda_tick", "s:UIClick_UI_Button_Analog", 0.05, 0.15, 0.05)
    one("pda_beep", "s:BEEPMed_Thermometer"); one("pda_deny", "s:Interface_Deny_Low"); one("ui_light", "s:MECHClik_USALight")
    # ---- mutants
    hits("husk_idle", "f:426229", 5, 1.5, 1.1); one("husk_idle_6", "f:377337", 0.0, 3.2, 0.6); one("husk_idle_7", "f:377337", 5.0, 3.4, 0.6)
    one("husk_attack_1", "s:CREAHmn_Violent"); one("husk_attack_2", "s:HMNBrth_Construction"); one("husk_attack_3", "s:VOXReac_Construction", 0, 1.3, 0.4)
    one("husk_pain_1", "s:CREAEthr_Ethereal"); one("husk_pain_2", "s:VOXReac_Construction", 1.0, 1.0, 0.3); one("husk_die", "s:VOXReac_Construction", 1.6, 3.2, 0.8)
    hits("dog_idle", "f:427871", 6, 1.4, 1.3); hits("dog_attack", "s:ANMLDog_Dog_Barks_Multiple", 4, 0.9, 1.0)
    one("dog_pain_1", "f:270590", 1.0, 0.8); one("dog_pain_2", "f:270590", 1.05, 0.75, rate=1.12); one("dog_die", "f:270590", 0.4, 1.4, 0.5, rate=0.8)
    one("brute_idle_1", "s:CREABeast_Creature_Werewolf", 0.1, 5.5, 1.0, rate=0.8); one("brute_idle_2", "f:416861", 0, 2.5, 0.5, rate=0.7); one("brute_idle_3", "f:416859", 0, 2.7, 0.5, rate=0.7)
    one("brute_attack_1", "s:CREAHmn_Designed_Orc", rate=0.85); one("brute_attack_2", "f:320345", 1.6, 3.0, 0.6, rate=0.9)
    one("brute_pain_1", "s:CREAMnstr_Designed_Sea", 0.05, 1.8, 0.6); one("brute_pain_2", "f:416862", rate=0.75); one("brute_die", "s:CREAMnstr_Designed_Sea", 0.05, 4.8, 1.0, rate=0.8)
    one("snork_idle_1", "s:CREAInsc", 0, 2.4, 0.4); one("snork_idle_2", "s:CREAAqua", 0.1, 2.2, 0.5); one("snork_idle_3", "f:396048", 0.2, 2.6, 0.5)
    one("snork_attack_1", "s:CREAEthr_Aztec_Death_Whistle_DryPitch12", 0.15, 1.2, 0.4); one("snork_attack_2", "s:ANMLRept_Raptor")
    one("snork_pain_1", "s:HMNBrth_Construction", rate=1.25); one("snork_die", "s:CREAEthr_Ethereal", rate=1.2)
    hits("rat_idle", "s:ICEFric_Dry_Ice_Squeak", 4, 0.5, 0.3); one("rat_die", "s:ICEFric_Dry_Ice_Squeak", 0.1, 0.9, rate=1.3)
    one("gore", "s:GORESplt"); hits("claw", "s:FGHTImpt_4_x_Punch", 3, 0.6, 0.8); one("barricade_1", "f:209772", 0.2, 1.5, 0.5)
    hits("barricade", "s:DSGNImpt_Metal_Hit_Thud", 1, 2.0, 2.0); one("eat", "f:216919", 1.1, 8.0, 0.6)
    # ---- distant life of the Zone
    for i, (s, a, d) in enumerate([("f:398734", 0.9, 3.1), ("f:110988", 0, 7.8), ("f:429185", 0, 7.5)]): one(f"owl_{i+1}", s, a, d, 0.5, v=-6)
    one("wolf_1", "f:398430", 0, 8, 1.0); one("wolf_2", "f:389291", 0, 1.7, 0.4)
    for i, (a, d) in enumerate([(0.3, 4.5), (6.0, 5.0), (14.0, 5.0)]): one(f"raven_{i+1}", "f:219599", a, d, 0.8)
    one("cuckoo", "f:240887", 0, 5.4, 0.4); one("woodpecker_1", "f:434196", 0.5, 4.2, 0.5); one("woodpecker_2", "f:394753")
    one("flies", "f:75189", 0.5, 12, 1.5); one("dogs_far", "f:420451", 0, 12.5, 2.0); one("bells_far", "s:25_Church_Bells_Far", 8, 30, 8.0)
    # ---- inside buildings
    hits("drip", "f:418009", 6, 0.6, 0.4); hits("knock", "s:METLImpt_Metal_Bangs", 5, 3.0, 2.0, t=(60, 180)); hits("thump", "s:WOODImpt_Wooden_Hit", 4, 3.5, 3.0)
    one("groan_1", "s:DSGNTonl_Metal_Scrape", 0.3, 6, 1.5); one("groan_2", "s:DSGNTonl_Designed_Metal_Bowed", 1.5, 10, 3.0); one("pipe_1", "f:31236", 7.2, 3.5, 0.8)
    # ---- anomalies, bolts, the detector
    mix("anom_fire_1", [("f:637533", 0.08, -2, 1.0, 0), ("f:490166", 1.0, 0, 0.9, 0.05), ("s:FIREWhsh", 0.0, -6, 0.8, 0)], 1.9, out=0.8)
    mix("anom_fire_2", [("f:637533", 0.08, -2, 0.85, 0), ("f:244229", 7.2, 0, 0.95, 0.04), ("f:490166", 6.0, -5, 0.8, 0.08)], 2.0, out=0.8)
    # a heavy discharge under a crackling zap (the user found the old Jacob's ladder too thin)
    mix("anom_electro_1", [("f:620804", 0.12, 0, 1.0, 0), ("f:531421", 0.6, -5, 1.0, 0.02, 1.2)], 1.6, out=0.5, drive=1.3)
    mix("anom_electro_2", [("f:620803", 0.0, 0, 1.0, 0), ("f:531421", 2.8, -6, 0.95, 0.03, 1.1)], 1.6, out=0.5, drive=1.3)
    mix("anom_electro_3", [("f:620804", 0.12, -1, 0.85, 0), ("f:531421", 3.0, -4, 1.05, 0.0, 1.0)], 1.7, out=0.5, drive=1.3)
    one("anom_vortex_1", "f:66089", 2.0, 3.4, 1.2, 0.6, -4); one("anom_vortex_2", "f:66089", 8.0, 3.2, 1.2, 0.5, -4)
    mix("anom_snap_1", [("s:EffectiveTrailer_Booms_Vol2_075", 0.0, 0, 1.0, 0), ("s:WINDDsgn_Wind_Rush", 0.0, -4, 0.7, 0)], 2.6, out=1.2)
    loop("anom_acid", "f:456806", 0.3, 8, -24, ch=1, xf=2)
    for i, (f, a) in enumerate([("196581", 0.1), ("196582", 0.08), ("196583", 0.1), ("196581", 2.4)]): one(f"bolt_hit_{i+1}", "f:" + f, a, 0.42, 0.15)
    loop("art_hum", "f:797583", 14, 10, -26, ch=1, xf=4)
    hits("geiger_tick", "f:870330", 5, 0.07, 0.05, v=-6, pre=0.004)
    loop("flare_hiss", "f:317834", 2.0, 8, -24, ch=1, xf=2)
    # ---- the DShK: a .50 from a training film, under our own rifles
    for i, (b, t0, use, r) in enumerate([("f:239138", 0.385, 0.7, 0.92), ("f:239138", 1.595, 1.0, 0.9), ("f:160355", 2.265, 0.9, 0.95)]):
        mix(f"dshk_{i+1}", [(b, t0, 0, r, 0, use), ("f:432366", 0.075, -4, 0.62, 0), ("f:410260", 0.0, -8, 0.6, 0)], 1.4, out=0.7, drive=1.5)
    # ---- the Heart
    mix("heart_pulse", [("f:588575", 0.2, 0, 0.6, 0, 0.3), ("f:877805", 0.28, -3, 0.6, 0, 0.3), ("f:588575", 0.9, -4, 0.55, 0.5, 0.25), ("f:877805", 0.86, -6, 0.55, 0.5, 0.28)], 1.9, out=0.6)
    # ---- the bloodsucker: wet breath, a throat full of it
    one("bloodsucker_idle_1", "f:195572", 0.3, 3.2, 0.5, 0.85); one("bloodsucker_idle_2", "f:844096", 0.6, 3.0, 0.6, 0.85); one("bloodsucker_idle_3", "f:840634", 0.4, 3.2, 0.6, 0.9)
    mix("bloodsucker_attack_1", [("f:464939", 0.0, 0, 0.9, 0), ("f:195572", 1.4, -6, 1.1, 0)], 2.3); mix("bloodsucker_attack_2", [("f:464941", 0.05, 0, 0.88, 0), ("f:195572", 0.4, -6, 1.1, 0)], 2.1)
    mix("bloodsucker_attack_3", [("f:464940", 0.5, 0, 0.9, 0), ("f:195572", 2.1, -6, 1.0, 0)], 2.0)
    one("bloodsucker_pain_1", "f:571974", 0.0, 1.2, 0.3); one("bloodsucker_pain_2", "f:571974", 1.3, 0.8, 0.25, 0.92); one("bloodsucker_pain_3", "f:464941", 0.1, 0.9, 0.3, 1.2)
    mix("bloodsucker_die", [("f:734841", 0.0, 0, 0.8, 0), ("f:464934", 0.2, -4, 0.8, 0), ("f:571974", 0.4, -6, 0.75, 0.1)], 4.6, out=1.2)
    hits("bloodsucker_drink", "f:80141", 3, 0.6, 0.3)
    # ---- loops
    loop("lp_wind", "s:ChimneyWind05", 50, 45, -26, af="lowpass=2600")           # inside
    loop("lp_wind_hard", "s:WINDTonl_Wind_Strong", 20, 60, -22)
    loop("lp_storm", "s:WINDDsgn_EXT_Eye", 30, 60, -19)
    loop("lp_rattle", "s:WINDInt_Wind_Strong_Metal", 2, 44, -24)
    loop("lp_rain", "s:RAINConc", 20, 50, -24, af="highpass=350")
    loop("lp_rain_hard", "f:380153", 0.5, 23, -21)
    loop("lp_rain_in", "s:RAINInt_Heavy", 0.5, 26, -24)
    loop("lp_rain_roof", "f:23087", 1, 23, -24)
    loop("lp_meadow", "s:AMBSwmp_Meadow", 10, 60, -27)
    loop("lp_birds", "f:427085", 0.2, 20, -26)
    loop("lp_crickets", "s:AMBSubn_Ambience_Forest_Crickets", 1, 46, -27)
    loop("lp_frogs", "f:414659", 0.3, 15, -28)
    loop("lp_hum", "s:Electricity_Hum", 5, 20, -26, ch=1, xf=1)
    loop("lp_fridge", "s:MACHAppl_Deep_Fridge", 30, 20, -26, ch=1, xf=1)
    loop("lp_fire", "s:FIRECrkl_Fire", 5, 60, -24, ch=1)
    loop("lp_radio", "s:COMStatic_Radio_Ham", 0.2, 18, -26, ch=1)
    loop("lp_room", "s:AMBRoom_Factory_Loop", 1, 50, -28, af="lowpass=700")
    loop("lp_dread", "s:AMBDsgn_Evil_Spell", 30, 60, -24)
    # ---- weather and emission events
    for i, (s, a, d) in enumerate([("f:350506", 0.9, 11), ("f:199943", 0.8, 14), ("f:21847", 1.0, 14), ("f:243778", 1.0, 14)]): one(f"thunder_{i+1}", s, a, d, 4.0, ch=2)
    for i, (s, a, d) in enumerate([("f:414064", 0.4, 15), ("f:434352", 1.6, 14), ("s:THUN_Interior", 0.9, 16), ("f:427417", 0.4, 15)]): one(f"thunder_far_{i+1}", s, a, d, 5.0, ch=2, af="lowpass=1400")
    one("em_hit", "s:EffectiveTrailer_Booms_Vol2_214", 0.1, 14, 5.0, ch=2); one("em_boom", "s:EffectiveTrailer_Booms_Vol2_011", 0.1, 12, 5.0, ch=2)
    one("em_braam", "s:DSGNBram____Cinematic_Horn_Braam_Epic_Cinematic_Dark_Instrument_Huge-67", 0.05, 12, 4.0, ch=2) if list((RAW/"sonniss").glob("*Braam*Huge-67*")) else one("em_braam", "s:DSGNBram", 0.05, 12, 4.0, ch=2)
    one("em_groan", "s:Transition_Braam_Slow", 0, 4.5, 1.0, ch=2); one("sting_night", "s:DSGNErie_NoiseBoxHit_10", 0.5, 14, 4.0, ch=2)
    one("sting_death", "s:DSGNBass_Bass_Drop_Downer_Slow_07", 0.1, 4.3, 1.0, ch=2); one("em_end", "s:DSGNBass_Rattling", 0.1, 5.4, 1.5, ch=2); one("whisper", "s:DSGNEthr_Jumpscare", 0.1, 2.8, 0.8, ch=2)

    # ---- better recordings, found with the Freesound key (dev/audio/freesound.py); these replace some of the above
    for i, f in enumerate(["855842", "855841", "855843"]): one(f"ak_{i+1}", "f:" + f, 0, None, 0.3, v=-1.5)
    one("npc_shot_1", "f:520934", 0.34, 2.4, 0.8); one("npc_shot_2", "f:520934", 0.34, 2.4, 0.8, rate=1.05)
    one("shot_far_3", "f:384689", 1.0, 2.6, 1.0); one("shot_far_4", "f:384689", 10.9, 3.2, 1.0)
    one("mag_out", "f:674742", 0.06, 0.6, 0.15); one("mag_in_1", "f:674742", 0.8, 0.75); one("mag_in_2", "f:712553", 1.6, 0.9); one("mag_in_3", "f:674742", 0.8, 0.75, rate=0.95)
    for i, t in enumerate([0.12, 2.12, 4.4]): one(f"bolt_{i+1}", "f:675008", t, 1.0)
    one("dry_fire", "f:725402")
    for i in range(3): one(f"imp_dirt_{i+1}", f"f:15083{7+i}")
    one("imp_hard_1", "f:423107")
    hits("step_grass", "f:546604", 8, 0.45, 0.4); hits("step_gravel", "f:556002", 8, 0.45, 0.45); hits("step_mud", "f:548384", 8, 0.5, 0.4)
    hits("step_wood", "f:533044", 8, 0.45, 0.4); hits("step_concrete", "f:272249", 8, 0.4, 0.45)
    for i, f in enumerate(["555415", "555416", "555417", "555414"]): one(f"husk_idle_{i+1}", "f:" + f)
    one("husk_attack_1", "f:454836"); one("husk_attack_2", "f:442815"); one("husk_pain_1", "f:555425"); one("husk_pain_2", "f:555411"); one("husk_die", "f:151710"); one("husk_die_1", "f:555412")
    one("dog_attack_1", "f:547368"); one("dog_attack_2", "f:550386"); one("dog_pain_1", "f:325477"); one("dog_die", "f:724927")
    hits("rat_idle", "f:841571", 4, 0.6, 0.3, thresh=-24)
    for i, f in enumerate(["744792", "744793", "744794"]): one(f"rat_attack_{i+1}", "f:" + f)
    one("rat_die", "f:744795")
    for i, t in enumerate([1.2, 12.0, 24.0]): one(f"snork_idle_{i+1}", "f:435825", t, 3.2, 0.5)      # inside a Soviet GP-5 gas mask
    one("snork_attack_1", "f:452318"); one("snork_attack_2", "f:452319"); one("snork_pain_1", "f:452321")
    one("brute_attack_1", "f:466830", rate=0.9); one("brute_idle_1", "f:345735"); one("brute_idle_3", "f:469123", 0, 5.0, 1.0)
    for i, f in enumerate(["840628", "505113", "616992", "534023"]): one(f"thunder_{i+1}", "f:" + f, 0, 15, 4.0, ch=2)
    loop("lp_crickets", "f:20575", 0.5, 62, -27); loop("lp_birds", "f:564270", 1, 60, -26)
    loop("lp_rain", "f:719747", 5, 60, -24); loop("lp_rain_roof", "f:639477", 5, 60, -24)
    loop("lp_wind", "f:113174", 0.5, 28, -26, af="lowpass=2600"); loop("lp_radio", "f:420888", 0.3, 20, -26, ch=1)      # the Buzzer, 4625 kHz
    loop("geiger_crazy", "f:555926", 1, 38, -22, ch=1)

    # ---- the fight: pistol, hits, the cries of a wave
    one("pm_1", "f:569174", v=-1.5); one("pm_2", "f:569174", v=-1.5, rate=0.96); one("pm_3", "f:569174", v=-1.5, rate=1.04)
    one("pm_mag_out", "f:871580"); one("pm_mag_in", "f:455921")
    for i, f in enumerate(["505122", "505131", "505120", "505130"]): one(f"roar_{i+1}", "f:" + f)
    one("horde", "f:210826", 0, None, 1.0); one("door_metal", "f:814977", 0, None, 0.8)
    hits("hit_body", "f:157105", 3, 1.2, 1.0, thresh=-12); hits("hit_mark", "f:719198", 3, 0.4, 0.4)
    for i, r in enumerate([1.0, 0.94, 1.06]):      # a headshot: the crack, and what it does
        one(f"hit_head_{i+1}", "f:660769", rate=r, out=0.1); one(f"head_gore_{i+1}", "f:511194", 0.03, 0.8, 0.3, rate=r, af="highpass=f=60")
    for i, r in enumerate([1.0, 0.93]):            # the gun comes up to the eye, and down again
        one(f"gun_up_{i+1}", "f:364470", 0.08, 0.34, 0.12, rate=r, v=-6, af="highpass=f=140"); one(f"gun_down_{i+1}", "f:364476", 0.16, 0.3, 0.12, rate=r, v=-6, af="highpass=f=110")
    one("whiz_1", "f:855248"); one("whiz_2", "f:90784")

    # ---- the other guns, the knife
    def gun(name, parts, dur=1.6, n=3, drive=1.2, out=0.5):      # the same shot a little faster and slower, with a body under it
        for i, r in enumerate([1.0, 0.96, 1.04][:n]):
            mix(f"{name}_{i+1}", [(p, t, g, sp * r, 0) for p, t, g, sp in parts], dur, drive=drive, out=out)
    gun("g_aksu", [("f:865984", 0, 0, 1.06), ("f:410261", 0.09, -9, 1.1)], 1.1)
    gun("g_akm", [("f:865983", 0, 0, 0.94), ("f:432366", 0.075, -6, 0.86)], 1.7, drive=1.4)
    gun("g_val", [("f:431837", 0, 0, 0.92), ("f:827945", 0, -7, 0.9)] if (RAW / "fsd/827945.wav").exists() else [("f:431837", 0, 0, 0.92)], 0.6, out=0.25)
    gun("g_lr", [("f:865985", 0, 0, 1.0), ("f:410262", 0.07, -8, 1.05)], 1.3)
    gun("g_smg", [("f:865993", 0, 0, 1.0)], 0.65, out=0.3)
    gun("g_toz", [("f:473846", 0, 0, 0.94), ("f:159709", 0.03, -5, 0.9)], 2.0, drive=1.5)
    gun("g_obrez", [("f:405504", 0.05, 0, 1.06), ("f:473846", 0, -4, 1.08)], 2.1, drive=1.6)
    gun("g_pump", [("f:159709", 0.03, 0, 1.0), ("f:408099", 0.05, -6, 1.0)], 2.0, drive=1.3)
    gun("g_saiga", [("f:882375", 0, 0, 1.0), ("f:405504", 0.05, -7, 1.1)], 1.8, drive=1.3)
    gun("g_mosin", [("f:855607", 0, 0, 0.92), ("f:524738", 0, -5, 0.95)], 2.0, drive=1.4)
    gun("g_svd", [("f:855608", 0, 0, 1.0), ("f:524738", 0, -3, 1.05)], 1.9, drive=1.3)
    for i, t in enumerate([0.0, 0.98, 2.94]): one(f"g_nagant_{i+1}", "f:541818", t, 0.95, 0.4, v=-1.5)
    for i in range(3): one(f"g_tt_{i+1}", f"f:88475{7+i}", v=-1.5)
    gun("g_aps", [("f:865987", 0, 0, 1.0)], 0.66, out=0.3)
    for i, f in enumerate(["449614", "449613", "449612"]): one(f"pump_{i+1}", "f:" + f)
    one("boltact", "f:267895", 1.1, 1.5, 0.2)
    for i, f in enumerate(["789646", "789645"]): one(f"shell_{i+1}", "f:" + f, 0.1 if i else 0.0, 0.75)
    one("rev_open", "f:693125", 0.0, 0.45); one("rev_eject", "f:693125", 0.45, 0.9); one("rev_cock", "f:240698", 0.3, 0.6)
    one("pistol_in", "f:884785", 0, 1.0); one("pistol_rack", "f:884786"); one("steel_in", "f:851746"); one("steel_out", "f:851742"); one("steel_rack", "f:851739")
    one("knife_1", "f:727592", v=-6); one("knife_2", "f:727592", v=-6, rate=0.9); one("knife_3", "f:389690", 0.45, 0.6, v=-6)
    one("knife_out", "f:329365", v=-6)
    for i, f in enumerate(["270476", "270478", "270475"]): one(f"stab_{i+1}", "f:" + f)
    one("cut_1", "f:704771", 0, 1.0); one("cut_2", "f:704771", 1.2, 1.0); one("cut_3", "f:471761", 0.15, 0.9); one("cut_4", "f:236331", 0.5, 0.8)
    one("rip", "f:30928")

    # ---- the outlands: crows over the fields, the bog, the pioneer camp, the church (all mono: 3D sources)
    far = "highpass=f=300,lowpass=f=4500"           # a little distance, no room
    one("crow_1", "f:404687", 4.12, 0.75, 0.25, v=-6, pre=far)          # a hooded crow from a birch, one caw
    one("crow_2", "f:512781", 0.0, None, 0.4, v=-6, pre=far)            # another bird, a rougher caw
    one("crow_3", "f:404687", 15.85, 1.6, 0.3, v=-6, pre=far)           # caw-caw
    layers("crows_amb", [("f:58838", 30, 0, 1.0, 0, None, "highpass=f=250,highpass=f=250"),     # a carrion crow in still countryside
                         ("f:404687", 4.12, -7, 1.0, 4.0, 2.95, "highpass=f=400,lowpass=f=2600"),   # and two more, further off
                         ("f:404687", 42.25, -9, 0.96, 33.5, 1.7, "highpass=f=400,lowpass=f=2400")], 50, rms=-29, xf=3)
    layers("frogs_loop", [("f:637081", 20, 0, 1.0, 0, None, "highpass=f=70")], 45, rms=-25, xf=3)       # a Bohemian pond at night
    one("bittern", "f:210823", 23.2, 5.2, 1.0, v=-6, pre="highpass=f=80,highpass=f=80,lowpass=f=900,lowpass=f=900")  # three booms; the dawn birds over it filtered out
    layers("wires_wind", [("f:862594", 5, 0, 1.0, 0, None, "highpass=f=250,highpass=f=250")], 50, rms=-26, xf=4)       # wires singing on a ferry's mast
    one("pigeons_flap", "f:616623", 0.9, 6.4, 2.5, v=-2, pre="highpass=f=150,apad=pad_dur=1.8,aecho=0.8:0.55:40|90|150|230:0.4|0.3|0.2|0.12,lowpass=f=7000")  # a flock goes up, echoing in a hall
    layers("hum_electric", [("f:495710", 1, 0, 1.0, 0), ("f:737060", 20, -13, 1.0, 0, None, "highpass=f=2500")], 26, rms=-26, xf=2)   # a transformer, a failing tube crackling
    worn("pioneer_song", "f:744694", 139.6, 23.6, "f:24961")            # children sing the Cossack lullaby (only its Russian verse, 140-162 s), through the camp loudspeaker
    one("water_drip_big", "f:546359", 9.98, 5.6, 1.5, v=-3, pre="alimiter=limit=0.15:attack=0.1:release=50")           # one drop, a long ring in a big space

main()
