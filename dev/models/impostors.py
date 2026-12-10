"""Take the pictures that stand in for far-off trees (game/assets/impostor).   python dev/models/impostors.py"""
import pathlib, subprocess, sys, tempfile
import numpy as np
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT, CELL = ROOT / "game/assets/impostor", 256
tmp = pathlib.Path(tempfile.mkdtemp(prefix="impostor_"))
subprocess.run([sys.executable, str(ROOT / "dev/hidden.py"), "engine:res://dev/impostors.tscn", f"--out={tmp.as_posix()}"], check=True)
def fill(rgb, a):
    """Spread the colours into the empty parts, so that no dark rim shows when the picture shrinks."""
    levels = [(rgb * a[..., None], a)]
    while levels[-1][1].shape[0] > 1:
        c, w = levels[-1]
        f = lambda x: (x[::2, ::2] + x[1::2, ::2] + x[::2, 1::2] + x[1::2, 1::2]) / 4
        levels.append((f(c), f(w)))
    c, w = levels[-1]
    col = c / np.maximum(w, 1e-6)[..., None]
    for c, w in reversed(levels[:-1]):
        col = col.repeat(2, 0).repeat(2, 1)
        k = np.clip(w, 0, 1)[..., None]
        col = c + col * (1 - k)
    return col
names = sorted({p.stem[:-4] for p in tmp.glob("*_a_0.png")})
OUT.mkdir(exist_ok=True)
for n in names:
    for ps in "an":
        atlas = np.zeros((CELL * 2, CELL * 4, 4), np.float32)
        for i in range(8):
            x = np.asarray(Image.open(tmp / f"{n}_{ps}_{i}.png").convert("RGBA"), np.float32) / 255
            q = x.shape[0] // CELL
            a = x[..., 3]; p = x[..., :3] * a[..., None]
            d = lambda v: v.reshape(CELL, q, CELL, q, -1).mean((1, 3))
            a2 = d(a)[..., 0]; col = fill(d(p) / np.maximum(a2, 1e-6)[..., None], a2)
            y0, x0 = (i // 4) * CELL, (i % 4) * CELL
            atlas[y0:y0 + CELL, x0:x0 + CELL] = np.dstack([col, a2])
        im = Image.fromarray((np.clip(atlas, 0, 1) * 255 + 0.5).astype(np.uint8))
        (im if ps == "a" else im.convert("RGB")).save(OUT / f"{n}_{ps}.png", optimize=True)
    print(n, (OUT / f"{n}_a.png").stat().st_size // 1024, "KB")
