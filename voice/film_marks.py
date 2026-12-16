"""When each word of the film's long lines is spoken, read from their recordings by Whisper.

    (Qwen venv) python voice/film_marks.py   -> game/data/film_marks.json: {"<voice>_<key>": [[word, start s], ...]}

intro.gd cuts to what a speaker names at the moment the word is heard, not at a guess from the text's length.
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from bake_vo import OUT, key  # noqa: E402



def main():
    import whisper
    wm = whisper.load_model(r"F:\LastBastion\last-bastion\scripts\audio\.cache\models\whisper\large-v3-turbo.pt", device="cuda")
    out = {}
    for v, s, _how, _lvl in json.load(open(os.path.join(HERE, "film.json"), encoding="utf-8")):
        if len(s) < 120:
            continue
        k = f"{v}_{key(v, s)}"
        f = os.path.join(OUT, k + ".ogg")
        if not os.path.exists(f):
            continue
        r = wm.transcribe(f, language="en", word_timestamps=True)
        out[k] = [[w["word"].strip(), round(w["start"], 2)] for seg in r["segments"] for w in seg["words"]]
        print(k, len(out[k]), "words")
    dst = os.path.join(HERE, "..", "game", "data", "film_marks.json")
    with open(dst, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(out, fh, ensure_ascii=False, indent=0)
    print("wrote", dst)


if __name__ == "__main__":
    main()
