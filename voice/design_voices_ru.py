"""Russian reference voices: each stalker's English clip (voice/refs/<id>.wav) cloned by Qwen3-TTS Base into Russian,
so a voice keeps its timbre in both languages. Writes voice/refs/ru/<id>.wav and voice/refs/ru/transcripts.json.

    (venv-qwen) python voice/design_voices_ru.py [ids...] [takes=4]

Several takes per voice; Whisper must read the take as the script (>= 0.85), and of those the one whose speaker
embedding (WavLM-SV) is closest to the English clip wins. Candidates stay in voice/refs/ru/cand/.
"""
import difflib
import json
import os
import re
import sys

import numpy as np
import soundfile as sf
import torch

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = r"F:\LastBastion\last-bastion\scripts\audio\.cache\models"
REFS = os.path.join(HERE, "refs")
OUT = os.path.join(REFS, "ru")
TEXT = {
    "belov": "Слушай меня внимательно. Мы держим эту площадь до утра. Никто не тратит патроны зря, никто не геройствует, и все возвращаются живыми.",
    "kuzmich": "А, друг мой, заходи, заходи! Здесь у всего есть цена, но для тебя — особая цена. Покажи, что ты нашёл в этих старых квартирах.",
    "grisha": "Слышал? Опять что-то выло возле школы. Говорят, в старой больнице ночью их полно, клянусь, это правда.",
    "vera": "Сядь и перестань заливать кровью мой пол. Я латала мужиков и похрабрее тебя, и почти все слушались меня с первого раза.",
    "tolik": "Ночь идёт. Зона сегодня злая. Я беру южные ворота. Ты держись рядом. Не беги.",
    "newbie": "Так вот она, та самая застава, про которую все говорят. Я пришёл за работой, и темноты я не боюсь. С чего начать?",
    "sasha": "Я не сплю уже третьи сутки. Приборы ещё работают, так что я записываю всё подряд. Кто-то должен узнать, что с нами здесь случилось.",
}


def letters(t):
    return re.sub(r"[^а-я]", "", t.lower().replace("ё", "е"))


def main():
    from qwen_tts import Qwen3TTSModel
    import whisper
    from transformers import AutoFeatureExtractor, WavLMForXVector
    import librosa

    args = [a for a in sys.argv[1:] if "=" not in a]
    takes = int(next((a[6:] for a in sys.argv[1:] if a.startswith("takes=")), 4))
    ids = args or list(TEXT)
    tx = json.load(open(os.path.join(REFS, "transcripts.json"), encoding="utf-8"))
    os.makedirs(os.path.join(OUT, "cand"), exist_ok=True)

    m = Qwen3TTSModel.from_pretrained(os.path.join(MODELS, "Qwen3-TTS-12Hz-1.7B-Base"), device_map="cuda:0",
                                      dtype=torch.bfloat16, attn_implementation="sdpa")
    for vid in ids:
        prompt = m.create_voice_clone_prompt(ref_audio=os.path.join(REFS, vid + ".wav"), ref_text=tx[vid])
        for t in range(takes):
            f = os.path.join(OUT, "cand", f"{vid}_t{t}.wav")
            if os.path.exists(f):
                continue
            torch.manual_seed(100 + t)
            wavs, sr = m.generate_voice_clone(text=[TEXT[vid]], language=["Russian"], voice_clone_prompt=prompt,
                                              do_sample=True, temperature=0.8, top_p=1.0, top_k=50, repetition_penalty=1.05)
            sf.write(f, wavs[0], sr)
            print(vid, t, f"{len(wavs[0]) / sr:.1f}s", flush=True)
    del m
    torch.cuda.empty_cache()

    wm = whisper.load_model(os.path.join(MODELS, "whisper", "large-v3-turbo.pt"), device="cuda")
    fe = AutoFeatureExtractor.from_pretrained(os.path.join(MODELS, "wavlm-base-plus-sv"))
    sv = WavLMForXVector.from_pretrained(os.path.join(MODELS, "wavlm-base-plus-sv")).cuda().eval()

    def emb(path):
        y, _ = librosa.load(path, sr=16000, mono=True)
        x = fe(y, sampling_rate=16000, return_tensors="pt").to("cuda")
        with torch.no_grad():
            e = sv(**x).embeddings[0]
        return torch.nn.functional.normalize(e, dim=-1)

    out = json.load(open(os.path.join(OUT, "transcripts.json"), encoding="utf-8")) if os.path.exists(os.path.join(OUT, "transcripts.json")) else {}
    for vid in ids:
        ref = emb(os.path.join(REFS, vid + ".wav"))
        best = None
        for t in range(takes):
            f = os.path.join(OUT, "cand", f"{vid}_t{t}.wav")
            heard = wm.transcribe(f, language="ru")["text"].strip()
            acc = difflib.SequenceMatcher(None, letters(TEXT[vid]), letters(heard)).ratio()
            sim = float((emb(f) * ref).sum())
            print(f"[{vid} t{t}] read {acc:.2f}  likeness {sim:.3f}  | {heard}", flush=True)
            score = sim if acc >= 0.85 else sim - 1.0
            if best is None or score > best[0]:
                best = (score, f, acc, sim)
        y, sr = sf.read(best[1])
        sf.write(os.path.join(OUT, vid + ".wav"), y, sr)
        out[vid] = TEXT[vid]
        print(f"[pick] {vid}: {os.path.basename(best[1])} read {best[2]:.2f} likeness {best[3]:.3f}", flush=True)
    json.dump(out, open(os.path.join(OUT, "transcripts.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
