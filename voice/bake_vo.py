"""Pre-record every scripted line with VoxCPM2: game/data/dialogue.json, and voice/lines.json (the
campaign's lines: story, jobs, radio; with every placeholder filled in).

Step 0 (any python):   python bake_vo.py list
    Asks the game for all the campaign's lines and writes voice/lines.json.

Step 1 (VoxCPM venv):  python bake_vo.py record [takes]
    Clones each speaker from voice/refs/<voice>.wav + its transcript (continuation mode) and writes
    takes to voice/takes/<voice>_<key>_t<n>.wav. Lines that already have a final file are skipped.
    One take is enough at first: "pick" leaves out the lines that read poorly, and "record 4" then gives those more.
Step 2 (Qwen venv, has Whisper):  python bake_vo.py pick
    Transcribes every take, keeps the one closest to the script, normalises it and writes
    game/assets/vo/<voice>_<key>.ogg. Prints lines whose best take still reads poorly.

<key> = first 12 hex chars of sha1("<voice>|<text>"); the game computes the same key.

--lang=ru (after the step): the same lines in Russian, from game/data/i18n/ru.json, cloned from voice/refs/ru/
(voice/design_voices_ru.py) and checked by Whisper in Russian. The game hashes the translated text, so both
languages' recordings sit side by side in game/assets/vo/.
"""
import difflib
import glob
import hashlib
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DIALOGUE = os.path.join(ROOT, "game", "data", "dialogue.json")
OUT = os.path.join(ROOT, "game", "assets", "vo")
TAKES = os.path.join(HERE, "takes")
FFMPEG = r"C:\ffmpeg\bin\ffmpeg.exe" if os.path.exists(r"C:\ffmpeg\bin\ffmpeg.exe") else "ffmpeg"


LINES = os.path.join(HERE, "lines.json")
LANG = next((a[7:] for a in sys.argv if a.startswith("--lang=")), "en")
sys.argv = [a for a in sys.argv if not a.startswith("--lang=")]
REFS = os.path.join(HERE, "refs") if LANG == "en" else os.path.join(HERE, "refs", LANG)
TABLE = os.path.join(ROOT, "game", "data", "i18n", f"{LANG}.json")


def translate(pairs):
    """[(voice, English)] -> [(voice, text in LANG)]; lines with no translation yet are left out (and listed)."""
    if LANG == "en":
        return pairs
    table = json.load(open(TABLE, encoding="utf-8"))
    out, miss = [], []
    for p in pairs:
        if p[1] in table:
            out.append((p[0], table[p[1]], *p[2:]))
        else:
            miss.append(p[1])
    if miss:
        print(f"[{LANG}] {len(miss)} lines have no translation yet (python dev/i18n/extract.py): {miss[:3]}")
    return out


def list_lines():
    exe = glob.glob(os.path.join(ROOT, "engine", "Godot_*win64_console.exe"))[0]
    subprocess.run([exe, "--headless", "--path", os.path.join(ROOT, "game"), "--audio-driver", "Dummy", "--",
                    "--no-llm", "--no-voice", "--no-autostart", "--voicelines=" + LINES], check=True, stdout=subprocess.DEVNULL)
    d = json.load(open(LINES, encoding="utf-8"))
    uniq = [list(x) for x in dict.fromkeys(map(tuple, d))]
    json.dump(uniq, open(LINES, "w", encoding="utf-8", newline="\n"), indent=0, ensure_ascii=False)
    print(f"[list] {len(uniq)} lines")


def key(voice, text):
    return hashlib.sha1(f"{voice}|{text}".encode("utf-8")).hexdigest()[:12]


def lines():
    d = json.load(open(DIALOGUE, encoding="utf-8"))
    out = []
    for voice, topics in d["npcs"].items():
        for t in topics:
            out.append(("newbie", t["ask"]))
            say = t["say"]
            for s in (say if isinstance(say, list) else list(say.values()) if isinstance(say, dict) else [say]):
                out.append((voice, s))
    for v, s in d.get("greet", {}).items():
        out.append((v, s))
    for f in d.get("fixed", []):
        out.append((f["voice"], f["say"]))
    if os.path.exists(LINES):
        out += [tuple(x) for x in json.load(open(LINES, encoding="utf-8"))]
    seen, uniq = set(), []
    for v, s in translate(out):
        if (v, s) not in seen:
            seen.add((v, s))
            uniq.append((v, s))
    return uniq


def spoken(text):
    t = re.sub(r"\s*\[[^\]]*\]\s*", " ", text)          # Chatterbox-style tags are not for VoxCPM
    t = re.sub(r"\.\.\.\s*krrk\s*\.\.\.", "", t)            # (the radio adds its own noise)
    return re.sub(r"^\W+", "", t).strip()


def record(n_takes):
    import numpy as np
    import soundfile as sf
    import torch
    from voxcpm import VoxCPM
    os.makedirs(TAKES, exist_ok=True)
    tx = json.load(open(os.path.join(REFS, "transcripts.json"), encoding="utf-8"))
    todo = [(v, s) for v, s in lines() if not os.path.exists(os.path.join(OUT, f"{v}_{key(v, s)}.ogg"))]
    print(f"[record] {len(todo)} lines to record, {n_takes} takes each", flush=True)
    m = VoxCPM.from_pretrained("openbmb/VoxCPM2", load_denoiser=False, local_files_only=True)
    sr = m.tts_model.sample_rate
    for i, (v, s) in enumerate(todo):
        k = key(v, s)
        for t in range(n_takes):
            f = os.path.join(TAKES, f"{v}_{k}_t{t}.wav")
            if os.path.exists(f):
                continue
            torch.manual_seed(1000 + t)
            wav = m.generate(text=spoken(s), prompt_wav_path=os.path.join(REFS, v + ".wav"),
                             prompt_text=tx[v], cfg_value=2.0, inference_timesteps=10)
            sf.write(f, np.asarray(wav, dtype=np.float32), sr)
        print(f"[record] {i + 1}/{len(todo)} {v}: {s[:60]}", flush=True)


NUMERALS = {"5.45": "five forty five", "545": "five forty five", "7.62": "seven sixty two", "762": "seven sixty two", "5.56": "five fifty six", "556": "five fifty six",
            "9x39": "nine by thirty nine", "9": "nine", "39": "thirty nine", "12": "twelve", "2": "two", "3": "three", "4": "four", "5": "five"}


def norm_words(t):
    """The letters alone: Whisper writes "Northeast" for "north-east", "Mmm" for "Mm", 7 for seven."""
    t = t.lower().replace("ё", "е")
    if LANG == "en":
        for k, v in NUMERALS.items():
            t = re.sub(rf"\b{re.escape(k)}\b", v, t)
    return re.sub(r"(.)\1+", r"\1", re.sub(r"[^a-zа-я0-9]", "", t))


def pick():
    import whisper
    os.makedirs(OUT, exist_ok=True)
    wm = whisper.load_model(r"F:\LastBastion\last-bastion\scripts\audio\.cache\models\whisper\large-v3-turbo.pt", device="cuda")
    weak = []
    for v, s in lines():
        k = key(v, s)
        dst = os.path.join(OUT, f"{v}_{k}.ogg")
        if os.path.exists(dst):
            continue
        takes = sorted(glob.glob(os.path.join(TAKES, f"{v}_{k}_t*.wav")))
        if not takes:
            print(f"[pick] missing takes: {v}: {s}")
            continue
        best, best_score, best_heard = None, -1.0, ""
        for f in takes:
            heard = wm.transcribe(f, language=LANG)["text"].strip()
            score = difflib.SequenceMatcher(None, norm_words(spoken(s)), norm_words(heard)).ratio()
            if score > best_score:
                best, best_score, best_heard = f, score, heard
        if best_score < 0.9:
            weak.append((best_score, v, s, best_heard))
            if len(takes) < 4:       # more takes first: "record 4", then "pick" again
                continue
        # loudness-normalise and encode
        subprocess.run([FFMPEG, "-loglevel", "error", "-y", "-i", best, "-af",
                        "silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse,loudnorm=I=-16:TP=-1.5",
                        "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "6", dst], check=True)
        print(f"[pick] {best_score:.2f} {v}: {s[:70]}", flush=True)
    for sc, v, s, h in weak:
        print(f"[weak] {sc:.2f} {v}\n   script: {s}\n   heard:  {h}")
    print("[pick] done")


if __name__ == "__main__":
    if sys.argv[1] == "list":
        list_lines()
    elif sys.argv[1] == "record":
        record(int(sys.argv[2]) if len(sys.argv) > 2 else 2)
    else:
        pick()
