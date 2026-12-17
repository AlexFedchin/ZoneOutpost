"""The opening film's lines, acted: voice/film.json is [voice, text, direction, level].

Unlike bake_vo.py (which continues the calm reference clip, and so reads every line calmly), this clones
only the speaker's timbre (reference_wav_path) and steers the delivery with the direction, VoxCPM2's
"(direction)text" control. It writes the same files the game looks up: game/assets/vo/<voice>_<key>.ogg.

Step 1 (VoxCPM venv):  python film_vo.py record [takes]     -> voice/takes/film/<voice>_<key>_t<n>.wav
Step 2 (Qwen venv):    python film_vo.py pick ["part of a line"]  -> game/assets/vo/<voice>_<key>.ogg (replaced)
    Keeps takes that Whisper reads as the script; of those, a loud line keeps the most forceful take,
    the others the closest. Levels: loud -13 LUFS, normal -16, quiet -20.
"""
import difflib
import glob
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from bake_vo import FFMPEG, LANG, OUT, REFS, key, norm_words, spoken, translate  # noqa: E402

FILM = os.path.join(HERE, "film.json")
TAKES = os.path.join(HERE, "takes", "film")
LUFS = {"loud": -13, "normal": -16, "quiet": -20}


def lines():
    """[voice, text, direction, level]; with --lang=ru the text is the Russian one (the direction stays English)."""
    return translate([tuple(x) for x in json.load(open(FILM, encoding="utf-8"))])


def record(n_takes, only=None):
    import numpy as np
    import soundfile as sf
    import torch
    from voxcpm import VoxCPM
    os.makedirs(TAKES, exist_ok=True)
    m = VoxCPM.from_pretrained("openbmb/VoxCPM2", load_denoiser=False, local_files_only=True)
    sr = m.tts_model.sample_rate
    todo = [x for x in lines() if not only or x[0] in only]
    for i, (v, s, how, _lvl) in enumerate(todo):
        k = key(v, s)
        for t in range(n_takes):
            f = os.path.join(TAKES, f"{v}_{k}_t{t}.wav")
            if os.path.exists(f):
                continue
            torch.manual_seed(2000 + t)
            wav = m.generate(text=f"({how}){spoken(s)}", reference_wav_path=os.path.join(REFS, v + ".wav"),
                             cfg_value=2.2, inference_timesteps=12)
            sf.write(f, np.asarray(wav, dtype=np.float32), sr)
        print(f"[record] {i + 1}/{len(todo)} {v}: {s[:60]}", flush=True)


def force(f):
    """How hard a take is delivered: loudness of its loudest half second against its median, plus its level."""
    import numpy as np
    import soundfile as sf
    a, sr = sf.read(f)
    if a.ndim > 1:
        a = a.mean(1)
    w = max(1, int(sr * 0.05))
    rms = np.sqrt(np.convolve(a * a, np.ones(w) / w, mode="valid") + 1e-12)
    peak = np.percentile(rms, 98)
    return float(20 * np.log10(peak + 1e-9))


def pick(only=None):
    import whisper
    wm = whisper.load_model(r"F:\LastBastion\last-bastion\scripts\audio\.cache\models\whisper\large-v3-turbo.pt", device="cuda")
    report = []
    for v, s, how, lvl in lines():
        if only and only not in s:
            continue
        k = key(v, s)
        takes = sorted(glob.glob(os.path.join(TAKES, f"{v}_{k}_t*.wav")))
        if not takes:
            print(f"[pick] missing takes: {v}: {s}")
            continue
        scored = []
        for f in takes:
            heard = wm.transcribe(f, language=LANG)["text"].strip()
            sc = difflib.SequenceMatcher(None, norm_words(spoken(s)), norm_words(heard)).ratio()
            scored.append((sc, force(f), f, heard))
        best_sc = max(x[0] for x in scored)
        ok = [x for x in scored if x[0] >= min(0.9, best_sc - 0.04)]
        if lvl == "loud":
            ch = max(ok, key=lambda x: x[1])
        elif lvl == "quiet":
            ch = max(ok, key=lambda x: (x[0], -x[1]))
        else:
            ch = max(ok, key=lambda x: x[0])
        dst = os.path.join(OUT, f"{v}_{k}.ogg")
        subprocess.run([FFMPEG, "-loglevel", "error", "-y", "-i", ch[2], "-af",
                        "silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse,"
                        f"loudnorm=I={LUFS[lvl]}:TP=-1.0", "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "6", dst], check=True)
        report.append(f"{ch[0]:.2f} {ch[1]:6.1f}dB {os.path.basename(ch[2])[-6:-4]} {v}: {s[:50]}  | heard: {ch[3][:60]}")
    print("\n".join(report))
    print("[pick] done")


if __name__ == "__main__":
    if sys.argv[1] == "record":
        record(int(sys.argv[2]) if len(sys.argv) > 2 else 5, sys.argv[3].split(",") if len(sys.argv) > 3 else None)
    else:
        pick(sys.argv[2] if len(sys.argv) > 2 else None)          # pick ["part of a line"]: only those lines
