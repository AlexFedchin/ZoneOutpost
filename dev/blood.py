"""Draws the blood stains (game/assets/blood): colour with alpha, normal and ORM maps.   python dev/blood.py"""
import pathlib
import numpy as np
from PIL import Image
OUT = pathlib.Path(__file__).resolve().parents[1] / "game/assets/blood"
N, S = 256, 512
y, x = (np.mgrid[0:S, 0:S] + 0.5) / S * 2 - 1          # -1..1, down is +y

def noise(r, cells, oct=4):
    out, amp = np.zeros((S, S)), 1.0
    for _ in range(oct):
        g = Image.fromarray(r.random((cells, cells)).astype(np.float32))
        out += amp * (np.asarray(g.resize((S, S), Image.BICUBIC)) - 0.5); amp *= 0.5; cells *= 2
    return out

def blur(a, px):
    for ax in (0, 1):
        k = np.ones(2 * px + 1) / (2 * px + 1)
        a = np.apply_along_axis(lambda v: np.convolve(np.pad(v, px, mode="edge"), k, "valid"), ax, a)
    return a

class Field:
    """Union of drops, as a distance (negative inside)."""
    def __init__(s, r): s.d, s.r = np.full((S, S), 1.0), r
    def drop(s, cx, cy, rad, ang=0.0, stretch=1.0, tail=0.0):
        u = (x - cx) * np.cos(ang) + (y - cy) * np.sin(ang); v = -(x - cx) * np.sin(ang) + (y - cy) * np.cos(ang)
        w = np.where(u < 0, 1 + tail, 1.0) * stretch
        s.d = np.minimum(s.d, np.hypot(u / w, v) - rad)
    def line(s, x0, y0, x1, y1, w0, w1):
        dx, dy = x1 - x0, y1 - y0
        t = np.clip(((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
        s.d = np.minimum(s.d, np.hypot(x - x0 - t * dx, y - y0 - t * dy) - (w0 + (w1 - w0) * t))

def save(name, f, warp):
    r = f.r
    d = f.d + noise(r, 10) * warp
    a = np.clip(0.5 - d / 0.02, 0, 1)
    deep = np.clip(-d / 0.16, 0, 1)                      # how thick it lies
    tone = np.clip(deep + noise(r, 14) * 0.5, 0, 1)[..., None]
    col = np.array([92, 7, 6]) * (1 - tone) + np.array([46, 3, 3]) * tone
    edge = np.clip(1 - np.abs(d + 0.012) / 0.014, 0, 1)[..., None]       # it dries dark at the rim
    col = col * (1 - 0.35 * edge)
    alpha = a * (0.93 + 0.06 * deep) * np.clip((1 - np.maximum(abs(x), abs(y))) / 0.06, 0, 1)
    h = blur(np.sqrt(np.clip(-d, 0, 0.1) / 0.1) * 1.0, 3)
    gy, gx = np.gradient(h, 1.0); n = np.dstack([-gx * 14, gy * 14, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    rough = np.clip(0.55 - 0.25 * deep + noise(r, 20) * 0.1, 0.26, 0.7)
    orm = np.dstack([np.ones_like(h), rough, np.zeros_like(h)])
    def put(arr, suf):
        Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).resize((N, N), Image.LANCZOS).save(OUT / f"{name}{suf}.png", optimize=True)
    put(np.dstack([col, alpha * 255]), ""); put((n * 0.5 + 0.5) * 255, "_n"); put(orm * 255, "_orm")

for i in range(4):                                       # thrown at it head on
    r = np.random.default_rng(10 + i); f = Field(r)
    for _ in range(7): f.drop(*r.normal(0, 0.11, 2), r.uniform(0.1, 0.2))
    for _ in range(16):
        a, L = r.uniform(0, 2 * np.pi), r.uniform(0.3, 0.75)
        f.line(0.15 * np.cos(a), 0.15 * np.sin(a), L * np.cos(a), L * np.sin(a), 0.05, 0.003)
        f.drop(L * np.cos(a), L * np.sin(a), r.uniform(0.012, 0.035), a, 1.5, 1.0)
    for _ in range(60):
        a, L = r.uniform(0, 2 * np.pi), r.uniform(0.35, 0.95)
        f.drop(L * np.cos(a), L * np.sin(a), r.uniform(0.004, 0.026) * (1.25 - L), a, 1.6, 1.5)
    save(f"splat_{i+1}", f, 0.07)
for i in range(4):                                       # sprayed across it, downwards in the picture
    r = np.random.default_rng(30 + i); f = Field(r)
    for _ in range(5): f.drop(r.normal(0, 0.06), r.uniform(-0.85, -0.5), r.uniform(0.05, 0.11), np.pi / 2, r.uniform(1.2, 2.4))
    for _ in range(130):
        t = r.random() ** 0.8; spread = 0.07 + 0.5 * t
        cx, cy = r.normal(0, spread * 0.5), -0.8 + 1.65 * t
        f.drop(cx, cy, r.uniform(0.006, 0.04) * (1.15 - t * 0.75), np.arctan2(cy + 1.1, cx), r.uniform(1.6, 4.0), 0.8)
    save(f"spray_{i+1}", f, 0.035)
for i in range(4):                                       # on a wall, running down
    r = np.random.default_rng(50 + i); f = Field(r)
    for _ in range(7): f.drop(r.normal(0, 0.15), -0.6 + r.normal(0, 0.09), r.uniform(0.06, 0.13))
    for _ in range(45):
        a, L = r.uniform(0, 2 * np.pi), r.uniform(0.15, 0.42)
        f.drop(L * 1.6 * np.cos(a), -0.58 + 0.8 * L * np.sin(a), r.uniform(0.005, 0.024), a, 1.4, 0.8)
    for _ in range(r.integers(6, 10)):
        cx, y1, w = r.uniform(-0.32, 0.32), r.uniform(-0.2, 0.9) , r.uniform(0.009, 0.02)
        f.line(cx, -0.6, cx + r.normal(0, 0.015), y1, w * 1.3, w * 0.6); f.drop(cx, y1, w * 1.25, np.pi / 2, 1.8, 0.6)
    save(f"drip_{i+1}", f, 0.03)
for i in range(2):                                       # lying on the ground
    r = np.random.default_rng(70 + i); f = Field(r)
    for _ in range(12): f.drop(*r.normal(0, 0.2, 2), r.uniform(0.18, 0.34))
    for _ in range(14):
        a, L = r.uniform(0, 2 * np.pi), r.uniform(0.6, 0.9); f.drop(L * np.cos(a), L * np.sin(a), r.uniform(0.01, 0.05))
    save(f"pool_{i+1}", f, 0.16)
for i in range(3):                                       # a few drops
    r = np.random.default_rng(90 + i); f = Field(r)
    for _ in range(9): f.drop(*r.uniform(-0.75, 0.75, 2), r.uniform(0.02, 0.15))
    for _ in range(14): f.drop(*r.uniform(-0.85, 0.85, 2), r.uniform(0.008, 0.03))
    save(f"drops_{i+1}", f, 0.06)
