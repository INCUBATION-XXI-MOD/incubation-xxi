"""'XXI century' material pass over the remastered world textures (still 256x256, the Glide 2 cap).

  python texture_xxi.py            temp_textures_ultrasharpv2/ -> temp_textures_xxi/
  python texture_xxi.py preview    + redraw/out/preview_xxi.png (before | after, a few textures)
  then: python textures.py build xxi && python textures.py verify xxi && python install_mod.py install

Per texture: a height map is guessed from brightness (bright = raised), lit from the top-left like a
normal map would be, crevices get baked ambient occlusion, and local contrast + a little saturation
are added. Effects, sky and lights are left alone (additive glows must not get shadows). Atlas gaps
(background colour, near-black) stay byte-exact, and every filter ignores them so pieces get no halos.
"""
import sys
import zlib
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

BUILD = Path(__file__).resolve().parent
SRC, DST = BUILD / "temp_textures_ultrasharpv2", BUILD / "temp_textures_xxi"
SKIP = ("fx_", "anim", "sky", "cld", "licht", "upgrade")
RELIEF, AO, CLARITY, SAT = 1.4, 1.6, 0.45, 1.12   # strength knobs, tune by eye in-game
GRIT = 1.3                                          # weathering (edge wear, grime, dirt); 0 = off
GLOW, SPEC, DETAIL = 0.7, 0.5, 0.35                 # 10-30 light pass: lamp/screen glow, metal sheen, micro detail


def gaps(o):
    cols, counts = np.unique(o.reshape(-1, 3), axis=0, return_counts=True)
    bg = cols[counts.argmax()].astype(int)
    return (np.abs(o.astype(int) - bg).max(-1) <= 10) | (o.max(-1) <= 12)


def fbm(shape, rng, scales=(64, 24, 8, 3)):
    """Fractal value noise in [-1, 1]: smooth blotches plus fine speckle."""
    hgt, wid = shape
    n = sum(cv2.resize(rng.normal(0, 1, (max(hgt // s, 2), max(wid // s, 2))).astype(np.float32), (wid, hgt),
                       interpolation=cv2.INTER_CUBIC) * (s ** 0.5) for s in scales)
    return np.clip(n / (3 * n.std() + 1e-6), -1, 1)


def grit(f, h, mblur, seed):
    """Weathering, strongest on grey metal (low saturation), barely on coloured skins and armour:
    chipped bright edges on ridges, brown grime in crevices, a large-scale dirt map."""
    rng = np.random.default_rng(seed)
    sat = (f.max(2) - f.min(2)) / (f.max(2) + 1e-3)
    metal = np.clip(1.4 - 2.2 * sat, 0, 1) * GRIT
    curv = cv2.Laplacian(mblur(h, 0.7), cv2.CV_32F, ksize=3)
    breakup = fbm(h.shape, rng, (16, 6, 2))
    edge = np.clip((-curv - 0.025) * 18, 0, 1) * np.clip(breakup + 0.35, 0, 1) * metal   # paint chipped off ridges
    cav = np.clip((curv - 0.015) * 14, 0, 1) * np.clip(0.6 + breakup, 0, 1) * metal      # dirt settles in crevices
    dirt = fbm(h.shape, rng) * metal
    L = f @ np.float32([0.299, 0.587, 0.114])
    steel = np.float32([0.78, 0.80, 0.82]) * np.clip(L * 1.6 + 0.25, 0, 1)[..., None]
    f = f * (1 - 0.55 * edge[..., None]) + steel * 0.55 * edge[..., None]
    f = f * (1 - 0.6 * cav[..., None]) + f * np.float32([0.42, 0.33, 0.24]) * 0.6 * cav[..., None]
    return f * (1 + 0.14 * dirt)[..., None] * np.where(dirt[..., None] < 0, np.float32([1, 0.97, 0.93]), 1)


def light(f, src, h, shade, mblur):
    """Baked 'modern' lighting: emissive pixels (lamps, screens, warning lights) bleed a coloured glow onto
    the surface around them, raised metal gets a cool specular sheen, fine relief gets extra crispness."""
    sat = (src.max(2) - src.min(2)) / (src.max(2) + 1e-3)
    v = src.max(2)
    emit = np.clip((v - 0.62) * 4, 0, 1) * np.clip(sat * 2.5 + (v > 0.94), 0, 1)
    emit *= np.clip((v - mblur(v, 6)) * 5, 0, 1)   # only spots brighter than their surroundings (lamps, LEDs)
    e = src * emit[..., None]
    glow = mblur(e, 3) * 1.6 + mblur(e, 9) * 1.2
    f = np.clip(f, 0, 1)   # every light term below only uses the headroom left under white: no burnt highlights
    f = f + (1 - f) * np.clip(GLOW * glow * (1 - emit[..., None]), 0, 1)
    metal = np.clip(1.4 - 2.2 * sat, 0, 1)
    sheen = np.clip(shade - 1, 0, None) ** 1.5 * metal
    f = f + (1 - f) * np.clip(SPEC * sheen[..., None] * np.float32([0.85, 0.92, 1.0]), 0, 1)
    d = (DETAIL * np.clip(h * 4, -0.5, 0.5))[..., None]
    return np.where(d > 0, f + (1 - f) * d, f * (1 + d))


def xxi(o, seed=0):
    keep = gaps(o)
    valid = (~keep).astype(np.float32)
    f = o.astype(np.float32) / 255

    def mblur(x, s):   # blur that only sees texture pixels, not atlas gaps
        v = cv2.GaussianBlur(valid, (0, 0), s) + 1e-4
        if x.ndim == 3:
            return cv2.GaussianBlur(x * valid[..., None], (0, 0), s) / v[..., None]
        return cv2.GaussianBlur(x * valid, (0, 0), s) / v

    L = f @ np.float32([0.299, 0.587, 0.114])
    h = mblur(L, 0.8) - mblur(L, 6)                       # fine relief, large shading removed
    gx, gy = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=3), cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=3)
    shade = 1 + RELIEF * (-gx * 0.6 - gy * 0.8)           # light from top-left
    ao = 1 + AO * np.clip(mblur(L, 1) - mblur(L, 4), -0.5, 0)
    out = f + CLARITY * (f - mblur(f, 3))                 # local contrast
    grey = out @ np.float32([0.299, 0.587, 0.114])
    out = grey[..., None] + SAT * (out - grey[..., None])
    out = out * (shade * ao)[..., None]
    out = grit(out, h, mblur, seed)
    out = light(out, f, h, shade, mblur)
    out = np.clip(out * 255 + 0.5, 0, 255).astype(np.uint8)
    out[keep] = o[keep]
    return out


def main(preview=False):
    n = 0
    for src in sorted(SRC.glob("*/*.png")):
        dst = DST / src.parent.name / src.name
        dst.parent.mkdir(parents=True, exist_ok=True)
        o = np.asarray(Image.open(src).convert("RGB"))
        seed = zlib.crc32(src.stem.lower().encode())   # same texture -> same weathering in every world
        Image.fromarray(o if src.stem.lower().startswith(SKIP) else xxi(o, seed)).save(dst)
        n += 1
    print(f"{n} textures -> {DST}")
    if preview:
        names = ["World_A00/wall", "World_A00/hall1", "World_E00/gitter", "World_A00/tuer1", "World_A00/mauer",
                 "World_E00/fassade7", "World_A00/al040000"]
        rows = []
        for nm in names:
            a = SRC / f"{nm}.png"
            if a.exists():
                rows.append(np.hstack([np.asarray(Image.open(a).convert("RGB")), np.asarray(Image.open(DST / f"{nm}.png"))]))
        rows = [np.hstack(rows[i:i + 2]) if i + 1 < len(rows) else np.hstack([rows[i], np.zeros_like(rows[i])]) for i in range(0, len(rows), 2)]
        Image.fromarray(np.vstack(rows)).save(BUILD / "redraw" / "out" / "preview_xxi.png")


if __name__ == "__main__":
    main("preview" in sys.argv)
