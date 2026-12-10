"""Generate the soundtrack with ACE-Step 1.5 (close the game first: it needs the GPU).

Run from tools/ACE-Step-1.5:  .venv/Scripts/python.exe ../../dev/music/make.py [name ...]
Takes land in tools/music/<name>_<seed>.wav; dev/audio/build.py turns the chosen ones into OGG.
"""
import os, shutil, sys, time
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ACE = os.path.join(ROOT, "tools", "ACE-Step-1.5")
OUT = os.path.join(ROOT, "tools", "music")
os.chdir(ACE)
sys.path.insert(0, ACE)
os.makedirs(OUT, exist_ok=True)

TAIL = " Instrumental, no vocals, no singing. Bleak post-Soviet exclusion zone atmosphere, cinematic video game soundtrack, warm analog, wide reverb."
# name: (caption, bpm, key, seconds)
TRACKS = {
    "menu": ("Dark moody clean electric guitar riff, slow reverb-drenched baritone guitar arpeggio over a deep bass synth drone, tape hiss, melancholy and lonely, minimal sparse percussion.", 70, "D minor", 150),
    "day1": ("Dark ambient exploration music. Sparse brooding tremolo electric guitar riff, low sub bass synth pulses, distant metallic textures, slow and desolate.", 68, "E minor", 170),
    "day2": ("Slow desert-noir baritone guitar riff with spring reverb, heavy warm analog bass synth, brushed low drums, dusty, moody, abandoned city.", 76, "A minor", 170),
    "day3": ("Dark ambient drone with lonely slide guitar notes, bass heavy evolving synth pads, rusted metal scrapes, uneasy and cold.", 60, "C minor", 170),
    "night1": ("Tense dark synth, pulsing bass heavy analog sequencer, palm-muted detuned electric guitar chugs far in the distance, ominous, creeping dread.", 84, "C# minor", 160),
    "night2": ("Horror dark ambient, deep sub bass synth swells, dissonant bowed guitar feedback, slow heartbeat kick, menacing.", 64, "F minor", 160),
    "combat1": ("Aggressive dark industrial, heavy distorted down-tuned guitar riff, massive distorted bass synth, pounding drums, relentless combat music, gritty.", 120, "D minor", 130),
    "combat2": ("Dark midtempo, menacing distorted bass synth growl, chugging low-tuned guitar riff, tribal industrial drums, violent survival fight.", 104, "E minor", 130),
    "emission": ("Apocalyptic dark synth, huge growling distorted bass synth braams, wailing guitar feedback, siren-like rising tones, thunderous slow drums, overwhelming dread.", 90, "C minor", 120),
    "camp": ("Quiet campfire acoustic guitar, sad fingerpicked nylon-string melody, intimate and close, East European folk, soft low bass synth pad underneath.", 72, "A minor", 150),
}
SEEDS = (11, 42)

def main():
    from acestep.handler import AceStepHandler
    from acestep.llm_inference import LLMHandler
    from acestep.inference import GenerationParams, GenerationConfig, generate_music
    dit, lm = AceStepHandler(), LLMHandler()
    print(dit.initialize_service(project_root=ACE, config_path="acestep-v15-turbo", device="cuda", offload_to_cpu=True, offload_dit_to_cpu=True)[0][-300:], flush=True)
    print(lm.initialize(checkpoint_dir=os.path.join(ACE, "checkpoints"), lm_model_path="acestep-5Hz-lm-1.7B", backend="pt", device="cuda", offload_to_cpu=True), flush=True)
    names = sys.argv[1:] or list(TRACKS)
    for seed in SEEDS:
        for n in names:
            dst = os.path.join(OUT, f"{n}_{seed}.wav")
            if os.path.exists(dst):
                continue
            cap, bpm, key, secs = TRACKS[n]
            t = time.time()
            r = generate_music(dit, lm, GenerationParams(task_type="text2music", caption=cap + TAIL, lyrics="[Instrumental]", instrumental=True,
                bpm=bpm, keyscale=key, timesignature="4", duration=secs, inference_steps=8, shift=3.0, seed=seed, thinking=True,
                use_cot_caption=False, use_cot_language=False),
                GenerationConfig(batch_size=1, use_random_seed=False, seeds=[seed], audio_format="wav"), save_dir=os.path.join(OUT, "raw"))
            if not r.success:
                print("FAILED", n, seed, r.error, flush=True)
                continue
            shutil.copy(r.audios[0]["path"], dst)
            print("DONE", n, seed, f"{time.time()-t:.0f}s", flush=True)

if __name__ == "__main__":
    main()
