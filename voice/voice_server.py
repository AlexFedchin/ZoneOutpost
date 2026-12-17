"""Zone Outpost voice server: Chatterbox Turbo with one cloned voice per stalker.

Runs in LastBastion's Chatterbox venv (venv-cb). The game starts it and stops it.
  GET  /health                       -> 200 when the model is loaded (503 while loading)
  POST /speak {"voice","text"}       -> raw PCM, 16-bit mono; header X-Sample-Rate
Results are cached on disk (voice/cache), so repeated lines are instant.
  python voice_server.py --bench     -> prints speed and VRAM use, then exits
"""
import hashlib
import json
import os
import re
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
REFS = os.path.join(HERE, "refs")
CACHE = os.path.join(HERE, "cache")
MODELS = os.environ.get("CB_MODELS", r"F:\LastBastion\last-bastion\scripts\audio\.cache\models")
PORT = 8090
TAGS = {"sigh", "laugh", "chuckle", "cough", "gasp", "groan", "sniff", "clear throat", "shush"}

state = {"model": None, "conds": {}, "ready": False, "lang": ""}
gpu = threading.Lock()


def load(lang="en"):
    """English: Chatterbox Turbo with voice/refs/<id>.wav. Russian: Chatterbox Multilingual with voice/refs/ru/<id>.wav
    (the same voices cloned into Russian, voice/design_voices_ru.py). One model at a time: they don't both fit."""
    import torch
    import perth
    if getattr(perth, "PerthImplicitWatermarker", None) is None:   # native part fails to load on this machine
        perth.PerthImplicitWatermarker = perth.DummyWatermarker
    t = time.time()
    state["model"] = None
    state["conds"] = {}
    torch.cuda.empty_cache()
    if lang == "ru":
        from chatterbox.mtl_tts import ChatterboxMultilingualTTS, Conditionals
        m = ChatterboxMultilingualTTS.from_local(os.path.join(MODELS, "chatterbox"), "cuda")
        refs = os.path.join(REFS, "ru")
    else:
        from chatterbox.tts_turbo import ChatterboxTurboTTS, Conditionals
        m = ChatterboxTurboTTS.from_local(os.path.join(MODELS, "chatterbox-turbo"), "cuda")
        refs = REFS
    for f in sorted(os.listdir(REFS)):
        if not f.endswith(".wav"):
            continue
        vid = f[:-4]
        src = os.path.join(refs, f) if os.path.exists(os.path.join(refs, f)) else os.path.join(REFS, f)
        pt = os.path.join(CACHE, f"cond_{vid}.pt" if lang == "en" else f"cond_{lang}_{vid}.pt")
        if os.path.exists(pt) and os.path.getmtime(pt) > os.path.getmtime(src):
            state["conds"][vid] = Conditionals.load(pt).to("cuda")
        else:
            m.prepare_conditionals(src)
            m.conds.save(pt)
            state["conds"][vid] = m.conds
    state["model"] = m
    state["lang"] = lang
    state["ready"] = True
    print(f"[voice] Chatterbox {'Multilingual' if lang == 'ru' else 'Turbo'} ready in {time.time() - t:.1f}s, voices: {', '.join(state['conds'])}", flush=True)


def clean(text):
    # keep only the paralinguistic tags Turbo understands
    text = re.sub(r"\[([^\]]*)\]", lambda mt: f"[{mt.group(1).lower()}]" if mt.group(1).lower() in TAGS else "", text)
    return re.sub(r"\s+", " ", text).strip()


def speak(voice, text, lang="en"):
    """Returns (pcm_bytes, sample_rate, seconds_taken, cached)."""
    import numpy as np
    import torch
    text = clean(text) if lang == "en" else re.sub(r"\s+", " ", re.sub(r"\[[^\]]*\]", "", text)).strip()
    key = hashlib.sha1((f"{voice}|{text}" if lang == "en" else f"{lang}|{voice}|{text}").encode("utf-8")).hexdigest()[:20]
    f = os.path.join(CACHE, key + ".pcm")
    if os.path.exists(f):
        with open(f, "rb") as fh:
            return fh.read(), state["model"].sr, 0.0, True
    t = time.time()
    with gpu:
        if state["lang"] != lang:          # the player changed the language: swap the model
            state["ready"] = False
            load(lang)
        m = state["model"]
        m.conds = state["conds"].get(voice) or next(iter(state["conds"].values()))
        with torch.inference_mode():
            if lang == "en":
                wav = m.generate(text, temperature=0.8, top_p=0.95, repetition_penalty=1.2)
            else:
                wav = m.generate(text, language_id=lang, temperature=0.8)
    y = wav.squeeze(0).cpu().numpy().astype(np.float32)
    peak = float(np.abs(y).max()) or 1.0
    y = y * min(0.9 / peak, 4.0)
    pcm = (np.clip(y, -1, 1) * 32767).astype("<i2").tobytes()
    with open(f, "wb") as fh:
        fh.write(pcm)
    return pcm, m.sr, time.time() - t, False


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        code = 200 if state["ready"] else 503
        body = json.dumps({"ready": state["ready"], "voices": list(state["conds"])}).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        if not state["ready"]:
            self.send_error(503)
            return
        try:
            req = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            pcm, sr, took, cached = speak(req.get("voice", ""), req.get("text", ""), req.get("lang", "en"))
            print(f"[voice] {req.get('voice')}: {took:.2f}s{' (cache)' if cached else ''} | {req.get('text', '')[:70]}", flush=True)
        except Exception as e:  # never take the server down for one bad line
            print("[voice] error:", e, flush=True)
            self.send_error(500)
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("X-Sample-Rate", str(sr))
        self.send_header("Content-Length", str(len(pcm)))
        self.end_headers()
        self.wfile.write(pcm)


def bench():
    import torch
    load()
    lines = ["Night's here. Positions, everyone.",
             "Ah, my friend! You brought me a radio? [chuckle] I'll give you ninety rubles, not a kopek more.",
             "Did you see that? The dog came right through the north gate!",
             "Sit still. This will sting a bit.",
             "Good shot."]
    voices = ["belov", "kuzmich", "grisha", "vera", "tolik"]
    for v, t in zip(voices, lines):
        pcm, sr, took, _ = speak(v, t + f" ")  # fresh (cache key differs from game lines)
        dur = len(pcm) / 2 / sr
        print(f"[bench] {v:8s} {took:5.2f}s for {dur:4.1f}s of audio | {t}", flush=True)
    print(f"[bench] peak VRAM {torch.cuda.max_memory_allocated() / 2**30:.2f} GB", flush=True)


if __name__ == "__main__":
    os.makedirs(CACHE, exist_ok=True)
    if "--bench" in sys.argv:
        bench()
        sys.exit(0)
    srv = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    lang = next((a[7:] for a in sys.argv if a.startswith("--lang=")), "en")
    threading.Thread(target=load, args=(lang,), daemon=True).start()
    print(f"[voice] listening on {PORT}, loading model…", flush=True)
    srv.serve_forever()
