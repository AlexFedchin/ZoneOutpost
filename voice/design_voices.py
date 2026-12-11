"""One-off: design a reference voice per stalker with Qwen3-TTS VoiceDesign.
Run with LastBastion's venv-qwen python. Writes voice/refs/<id>.wav (used by Chatterbox Turbo)."""
import os, sys, torch, soundfile as sf
from qwen_tts import Qwen3TTSModel

MODELS = r"F:\LastBastion\last-bastion\scripts\audio\.cache\models"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "refs")
VOICES = {
    "belov": ("A stern Russian army officer in his late fifties speaking English with a noticeable Russian accent. "
              "Deep, low, gravelly voice, slow and clipped, calm authority, slightly hoarse from smoking.",
              "Listen to me carefully. We hold this square until morning. Nobody wastes ammunition, nobody plays the hero, and everybody comes back alive."),
    "kuzmich": ("An old man, a Russian market trader around seventy, speaking English with a strong Russian accent. "
                "Male baritone voice, raspy and a little wheezy, warm and sly, chuckling, talks fast.",
                "Ah, my friend, come in, come in! Everything has a price here, but for you, special price. Show me what you found in those old flats."),
    "grisha": ("A young Ukrainian man in his early twenties speaking English with a light Eastern European accent. "
               "Adult male tenor voice, energetic, nervous and excited, talks fast.",
               "Did you hear that? Something was howling near the school again. They say the old hospital is full of them at night, I swear it's true."),
    "vera": ("A Russian woman in her thirties speaking English with a light Russian accent. "
             "Low, smoky, calm alto voice, dry and sarcastic, unhurried.",
             "Sit down and stop bleeding on my floor. I've patched up braver men than you, and most of them listened to me the first time."),
    "newbie": ("A man in his late twenties speaking English with a slight Eastern European accent. "
               "Adult male baritone voice, calm, curious and a little tired, natural conversational pace.",
               "So this is the outpost everyone talks about. I came looking for work, and I'm not afraid of the dark. Where do I start?"),
    "tolik": ("A huge Russian man in his forties speaking English with a heavy Russian accent. "
              "Very deep bass voice, slow, few words, flat and rumbling.",
              "Night is coming. Zone is angry today. I take the south gate. You, stay close. Do not run."),
    "sasha": ("A young Ukrainian man of twenty seven, a scientist, speaking English with a light Eastern European accent. "
              "Adult male light baritone voice, exhausted and hoarse, quiet, slow, short of breath, sad but calm, close to the microphone.",
              "I have been awake for three days now. The instruments still work, so I keep writing everything down. Somebody should know what happened to us here."),
}

m = Qwen3TTSModel.from_pretrained(os.path.join(MODELS, "Qwen3-TTS-12Hz-1.7B-VoiceDesign"), device_map="cuda:0",
                                  dtype=torch.bfloat16, attn_implementation="sdpa")
only = [a for a in sys.argv[1:] if not a.startswith("seed=")] or list(VOICES)
seeds = [int(a[5:]) for a in sys.argv[1:] if a.startswith("seed=")] or [7]
for vid0 in [(v, sd) for v in only for sd in seeds]:
    vid, sd = vid0
    instruct, text = VOICES[vid]
    torch.manual_seed(sd)
    wavs, sr = m.generate_voice_design(text=[text], instruct=[instruct], language=["English"],
                                       do_sample=True, temperature=0.8, top_p=1.0, top_k=50, repetition_penalty=1.05)
    f = os.path.join(OUT, vid + ".wav") if len(seeds) == 1 else os.path.join(OUT, "cand", f"{vid}_s{sd}.wav")
    os.makedirs(os.path.dirname(f), exist_ok=True)
    sf.write(f, wavs[0], sr)
    print(vid, f"{len(wavs[0]) / sr:.1f}s", flush=True)
