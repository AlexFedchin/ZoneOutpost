"""Loudness of every recording made by --soundtest.   python dev/audio/levels.py <folder>"""
import pathlib, re, subprocess, sys
for p in sorted(pathlib.Path(sys.argv[1]).glob("*.wav")):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(p), "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True, errors="replace").stderr
    g = lambda k: (re.findall(k + r":\s+(-?[\d.]+|-inf)", r) or ["?"])[-1]
    print(f"{p.stem:18} {g('I'):>7} LUFS   range {g('LRA'):>5}   peak {g('Peak'):>6} dBFS")
