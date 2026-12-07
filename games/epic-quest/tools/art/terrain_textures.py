"""Seamless terrain detail textures for assets/shaders/terrain.gdshader.

Writes assets/textures/terrain/<set>_albedo.jpg (sRGB detail, mean ~0.5 so the
shader can multiply it with the per-region palette) and <set>_nrm.png
(RG = tangent-space normal XY, B = height, A = cavity/AO) for four sets:
grass, dirt, rock, sand. Everything is built from periodic spectral noise and
wrapped Worley cells, so every map tiles without seams.

    python3 tools/art/terrain_textures.py [size]
"""
import os
import sys

import numpy as np
from PIL import Image

N = int(sys.argv[1]) if len(sys.argv) > 1 else 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "terrain")
rng = np.random.default_rng(7)


def spectral(beta: float, lo: float = 1.0, hi: float = 1e9, aniso=(1.0, 1.0)) -> np.ndarray:
    """Periodic 1/f^beta noise in [0,1]."""
    f = np.fft.fftfreq(N) * N
    fx, fy = np.meshgrid(f * aniso[0], f * aniso[1])
    r = np.sqrt(fx * fx + fy * fy)
    r[0, 0] = 1.0
    amp = r ** (-beta)
    amp[(r < lo) | (r > hi)] = 0.0
    ph = np.exp(2j * np.pi * rng.random((N, N)))
    v = np.real(np.fft.ifft2(amp * ph))
    v -= v.min()
    return v / max(v.max(), 1e-9)


def worley(cells: int, jitter: float = 0.9, warp: float = 0.0):
    """Wrapped Worley: returns (F1, F2, cell id) normalised to the cell size."""
    pts = (np.arange(cells)[:, None, None] + 0.5 + (rng.random((cells, cells, 2)) - 0.5) * jitter)
    gx = (np.arange(cells)[None, :] + 0.5 + (rng.random((cells, cells)) - 0.5) * jitter)
    gy = (np.arange(cells)[:, None] + 0.5 + (rng.random((cells, cells)) - 0.5) * jitter)
    del pts
    u = (np.arange(N) + 0.5) / N * cells
    X, Y = np.meshgrid(u, u)
    if warp > 0.0:   # periodic domain warp -> irregular, organic cells
        X = (X + (spectral(1.4, 1, 24) - 0.5) * warp * 2) % cells
        Y = (Y + (spectral(1.4, 1, 24) - 0.5) * warp * 2) % cells
    ci = np.floor(X).astype(int)
    cj = np.floor(Y).astype(int)
    f1 = np.full((N, N), 9.0)
    f2 = np.full((N, N), 9.0)
    ids = np.zeros((N, N), int)
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            ii = (ci + di) % cells
            jj = (cj + dj) % cells
            px = gx[jj, ii] + (ci + di - ii)
            py = gy[jj, ii] + (cj + dj - jj)
            d = np.sqrt((X - px) ** 2 + (Y - py) ** 2)
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d))
            ids = np.where(closer, jj * cells + ii, ids)
            f1 = np.where(closer, d, f1)
    return f1, f2, ids


def blur(a: np.ndarray, sigma: float) -> np.ndarray:
    f = np.fft.fftfreq(N)
    fx, fy = np.meshgrid(f, f)
    g = np.exp(-2 * (np.pi * sigma) ** 2 * (fx * fx + fy * fy))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def normal_from_height(h: np.ndarray, strength: float) -> np.ndarray:
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def cavity(h: np.ndarray) -> np.ndarray:
    c = h - blur(h, 6.0)
    c = 0.5 + c / (np.abs(c).max() * 0.6 + 1e-9)
    return np.clip(c, 0, 1)


def save(name: str, alb: np.ndarray, h: np.ndarray, strength: float) -> None:
    os.makedirs(OUT, exist_ok=True)
    h = (h - h.min()) / max(np.ptp(h), 1e-9)
    # albedo detail: mean luminance 0.5 so the shader can do palette * detail * 2
    lum = (alb * np.array([0.2126, 0.7152, 0.0722])).sum(-1).mean()
    alb = np.clip(alb * (0.5 / lum), 0, 1)
    Image.fromarray((alb ** (1 / 2.2) * 255).astype(np.uint8), "RGB").save(
        os.path.join(OUT, f"{name}_albedo.jpg"), quality=92)
    n = normal_from_height(h, strength)
    pack = np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, h, cavity(h)])
    Image.fromarray((np.clip(pack, 0, 1) * 255).astype(np.uint8), "RGBA").save(
        os.path.join(OUT, f"{name}_nrm.png"), optimize=True)
    print(name, "ok")


def grass() -> None:
    # clumps of blades seen from above: elongated streaks in random directions
    clumps = spectral(1.2, 2, 40)
    h = np.zeros((N, N))
    for k in range(6):
        ang = rng.random() * np.pi
        a = (1.0 + 5.0 * abs(np.cos(ang)), 1.0 + 5.0 * abs(np.sin(ang)))
        h += spectral(0.8, 30, 400, a) * (0.5 + 0.5 * spectral(1.5, 1, 12))
    h = h / h.max()
    h = 0.65 * h + 0.35 * clumps
    f1, f2, ids = worley(36, 1.0)
    tuft = np.clip(1 - f1 * 1.6, 0, 1) ** 2
    h = h + tuft * 0.35
    hue = spectral(1.6, 1, 30)
    tip = np.clip((h - 0.55) * 2.5, 0, 1)
    base = np.array([0.09, 0.22, 0.04])
    lush = np.array([0.16, 0.36, 0.06])
    dry = np.array([0.38, 0.36, 0.12])
    col = base[None, None] * (1 - h[..., None]) + lush[None, None] * h[..., None]
    col = col * (1 - 0.35 * hue[..., None]) + dry[None, None] * 0.35 * hue[..., None] * tip[..., None]
    col *= (0.55 + 0.7 * cavity(h))[..., None]
    save("grass", col, h, 6.0)


def dirt() -> None:
    soil = spectral(1.4, 1, 300)
    fine = spectral(0.6, 60, 500)
    f1, f2, ids = worley(28, 0.95, 1.2)
    pebble = np.clip((f2 - f1) * 3.0, 0, 1) ** 0.5
    keep = (np.sin(ids * 12.9898) * 43758.5453 % 1.0) > 0.6          # only some cells hold a stone
    size = 0.55 + 0.4 * ((np.sin(ids * 78.233) * 12345.678) % 1.0)
    stone = np.where(keep, np.clip(1 - f1 / (0.42 * size), 0, 1), 0.0) ** 0.6
    f1b, f2b, idb = worley(70, 1.0)
    grit = np.clip(1 - f1b * 2.2, 0, 1) * ((np.sin(idb * 3.7) * 9.1) % 1.0 > 0.5)
    h = soil * 0.45 + fine * 0.15 + stone * 0.6 + grit * 0.15
    tone = (np.sin(ids * 4.13) * 777.7) % 1.0
    mud = np.array([0.36, 0.25, 0.15])
    dark = np.array([0.22, 0.15, 0.09])
    grey = np.array([0.30, 0.28, 0.25]) * (0.7 + 0.5 * tone[..., None])
    col = dark * (1 - soil[..., None]) + mud * soil[..., None]
    col = col * (1 - stone[..., None] * 0.8) + grey * stone[..., None] * 0.8
    col *= (0.6 + 0.6 * cavity(h))[..., None]
    del pebble
    save("dirt", col, h, 9.0)


def rock() -> None:
    f1, f2, ids = worley(9, 0.85, 1.6)
    cracks = np.clip((f2 - f1) * 6.0, 0, 1) ** 0.7
    big = spectral(1.8, 1, 50)
    mid = spectral(1.1, 8, 300)
    fine = spectral(0.5, 120, 600)
    strata = np.sin((np.arange(N)[:, None] / N) * np.pi * 2 * 14 + big * 9.0) * 0.5 + 0.5
    h = big * 0.4 + mid * 0.3 + fine * 0.1 + strata * 0.15
    h *= 0.35 + 0.65 * cracks
    lich = np.clip((spectral(1.3, 4, 200) - 0.62) * 6, 0, 1) * np.clip((h - 0.4) * 3, 0, 1)
    tone = ((np.sin(ids * 1.7) * 991.1) % 1.0)[..., None]
    a = np.array([0.33, 0.32, 0.31])
    b = np.array([0.45, 0.43, 0.40])
    col = a * (1 - tone) + b * tone
    col = col * (0.7 + 0.5 * mid[..., None])
    col = col * (1 - lich[..., None] * 0.6) + np.array([0.42, 0.45, 0.22]) * lich[..., None] * 0.6
    col *= (0.45 + 0.8 * cavity(h))[..., None]
    save("rock", col, h, 12.0)


def sand() -> None:
    warp = spectral(1.6, 1, 20)
    y = np.arange(N)[:, None] / N
    x = np.arange(N)[None, :] / N
    ripple = np.sin((y * 22 + x * 6 + warp * 1.8) * 2 * np.pi) * 0.5 + 0.5
    ripple = ripple ** 1.6
    grains = spectral(0.2, 200, 1000)
    dunes = spectral(1.8, 1, 10)
    h = ripple * 0.45 + dunes * 0.35 + grains * 0.2
    f1, f2, ids = worley(90, 1.0)
    shell = np.clip(1 - f1 * 3.0, 0, 1) * (((np.sin(ids * 5.1) * 333.3) % 1.0) > 0.86)
    h += shell * 0.25
    light = np.array([0.80, 0.70, 0.50])
    dark = np.array([0.62, 0.52, 0.36])
    col = dark * (1 - ripple[..., None]) + light * ripple[..., None]
    col *= (0.88 + 0.24 * grains[..., None])
    col = col * (1 - shell[..., None]) + np.array([0.9, 0.86, 0.8]) * shell[..., None]
    save("sand", col, h, 5.0)


if __name__ == "__main__":
    grass()
    dirt()
    rock()
    sand()
