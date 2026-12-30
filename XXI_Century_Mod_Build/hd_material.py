"""XXI HD material pass: true 1024 pages (godot_hd_sync.py regen) -> weathered industrial surface detail.

  python hd_material.py A00/wall A00/hall1 ...        -> hd_textures_1024/World_A00/<name>.png + material_record.json
  python hd_material.py --all [A00]                   every page of the set (or of all sets) with a regen output
  Existing outputs are skipped unless --force; a page identical to one already weathered is copied.

The pass adds only what a 256 texel cannot hold -- metal grain, pitting, edge wear, recess grime, rain streaks --
as a zero-mean, luminance-scaled detail layer. Each original 4x4 block keeps its colour, so layout, UVs, material
boundaries, painted lighting and the art itself stay the original's. Every detail field is periodic (FFT noise,
wrapped scratches), so pages that repeat on a face still tile. Colour-key texels (mesh_builder.gd colour_key)
stay exactly regen's and no other texel may fall into the key. Deterministic: the seed is the page name.
"""
import argparse
import hashlib
import json
import shutil
import zlib

import numpy as np
from PIL import Image

import godot_hd_sync as hs

OUT = hs.BUILD / "hd_textures_1024"
VERSION = 1
N = 1024
K = 4  # 1024 / 256

# Detail weights per material: grain, blotch, pits, streaks, scratches, recess grime, rust tint.
# None = the regen upscale as it is (effects, skies): no surface to weather.
PROFILES = {
    "industrial": (1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0),  # walls, halls, floors, doors, machinery
    "unit": (0.6, 0.5, 0.0, 0.0, 0.6, 0.4, 0.0),        # armour, weapons and faces: wear only on edges, no rust
    "organic": (0.6, 0.6, 0.0, 0.0, 0.0, 0.3, 0.0),     # alien skin, vegetation, terrain: no tool marks
    "skin": (0.35, 0.4, 0.0, 0.0, 0.0, 0.0, 0.0),       # cutscene faces and hair: pores and tone only, no grime
    "plain": None,
}
VIDEO_PROFILE = {  # cutscene pages (video_* sets), by name; anything not listed falls through to PAGE_PROFILE
    **dict.fromkeys("fa010000 faly0000 fard0000 faie0000 faro0000 fais0000".split(), "skin"),
    # uniforms, weapons, ship hulls: edge wear only (no rust or rain streaks in space)
    **dict.fromkeys("boal0000 ruin0000 rudy0000 solm0000 wen10000 plm70010 plm70011 sh010002 sh010003 sp010010 "
                    "sp010011 fly0010 fly0011 stly0002 stly0003".split(), "unit"),
    **dict.fromkeys("bu020011 arn60002 arn60003 bu020000 bu020004 bu020007 bu020009".split(), "organic"),
    # space, skies, planets, city skylines, on-screen text, effect sheets, flat fills
    **dict.fromkeys("sp010000 sp010001 sp010004 sp010005 sp010008 sp010009 sp010012 sp010013 pl040000 pl020000 "
                    "pl020001 pl020002 pl020003 plnh0000 plnh0001 plnh0002 plnh0003 fly0000 fly0001 fly0004 fly0005 "
                    "aug30010 plm70000 plm70001 bu010007 st010000 stly0000 stly0001 bu010012 arn60000 arn60001 "
                    "arn60004 kio50012 kio50013 fx_40000 anex0000 mxte0001".split(), "plain"),
}
PAGE_PROFILE = {  # A00; anything not listed is industrial
    **dict.fromkeys("so010000 so020000 coot0000 caan0000 ra000000 scut0000 wa1b0000 wa2b0000 ki010000".split(),
                    "unit"),
    **dict.fromkeys("alc-0000 all10000 al040000 al050000 aloo0000 bois0000 cyoo0000 fais0000 goer0000 raoo0000 "
                    "stii0000 tryn0000 int30000 buga0000 re_00_00 re_00_01 re_01_00 re_01_01 rw_01_00".split(),
                    "organic"),
    **dict.fromkeys("fx_1 fx_3 fx_4 sky02 st010000".split(), "plain"),
}
SET_PROFILE = {  # SET/name, checked first: other sets reuse names for different art (C00 re_* are halls, not terrain)
    **dict.fromkeys("C00/re_00_00 C00/re_00_01 C00/re_01_00 C00/re_01_01".split(), "industrial"),
    **dict.fromkeys("B00/licht E00/sky2c2 G00/cldsmap G00/city".split(), "plain"),
    **dict.fromkeys("D00/alnwand F00/bird H00/baum H00/ground H00/pmap H00/statue H00/wb_00_00 H00/wb_01_00 "
                    "H00/blatdach H00/dunkel H00/dunkel2 H00/dunkel3 H00/dunkel4 I00/tex8".split(), "organic"),
    **dict.fromkeys("H00/munbox E00/upgrade1".split(), "unit"),
}


# Noisy, high-frequency cutscene pages (station hull, carpets, wallpaper) where the model turns texel noise into
# invented outlines: the regen page is blended with a Lanczos upscale of the original at this model weight.
VIDEO_MODEL_WEIGHT = dict.fromkeys("to020000 to020001 to020002 to020003 bu020001 st060001".split(), 0.3)
VIDEO_MODEL_WEIGHT.update(bu020000=0.15, bu020004=0.15)  # red carpets: 0.3 still embossed the motif edges


def model_weight(sid, name):
    return VIDEO_MODEL_WEIGHT.get(name, 1.0) if sid.startswith("video_") else 1.0


def tame(up, orig, w):
    """w * model + (1 - w) * Lanczos; regen's colour key stays exact and no texel newly falls into it."""
    lz = np.asarray(Image.fromarray(orig).resize((N, N), Image.LANCZOS), np.float64)
    res = np.clip(np.rint(w * up + (1 - w) * lz), 0, 255).astype(np.uint8)
    key = keyed(up)
    res[key] = up[key]
    res[keyed(res) & ~key, 1] = hs.KEY_GREEN + 1
    return res


def profile_of(sid, name):
    video = VIDEO_PROFILE.get(name) if sid.startswith("video_") else None
    return SET_PROFILE.get(f"{sid}/{name}") or video or PAGE_PROFILE.get(name, "industrial")


def band_noise(rng, lo, hi, aniso=(1.0, 1.0)):
    """Periodic noise with wavelengths between lo and hi pixels, unit std. aniso stretches (y, x)."""
    f = np.fft.fftfreq(N)
    fy, fx = np.meshgrid(f * aniso[0], f * aniso[1], indexing="ij")
    r = np.hypot(fy, fx)
    mask = (r >= 1 / hi) & (r <= 1 / lo)
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * mask).real
    return n / (n.std() + 1e-9)


def blur(a, sigma):
    """Periodic gaussian blur (FFT)."""
    f = np.fft.fftfreq(N)
    g = np.exp(-2 * (np.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    if a.ndim == 3:
        return np.stack([blur(a[..., c], sigma) for c in range(a.shape[2])], -1)
    return np.fft.ifft2(np.fft.fft2(a) * g).real


def scratches(rng, count):
    """Thin short wrapped line segments, value 0..1, mostly along the page axes like panel wear."""
    import cv2
    pad = 64
    c = np.zeros((N + 2 * pad, N + 2 * pad), np.float32)
    for _ in range(count):
        x, y = rng.uniform(pad, pad + N, 2)
        axis = rng.random()
        ang = (0 if axis < 0.4 else np.pi / 2 if axis < 0.7 else rng.uniform(0, np.pi)) + rng.normal(0, 0.08)
        ln = rng.uniform(4, 36)
        p0 = (int(x * 16), int(y * 16))
        p1 = (int((x + np.cos(ang) * ln) * 16), int((y + np.sin(ang) * ln) * 16))
        cv2.line(c, p0, p1, float(rng.uniform(0.4, 1.0)), 1, cv2.LINE_AA, shift=4)
    c[pad:2 * pad] += c[N + pad:]  # fold the margins back: the layer wraps like the page
    c[N:N + pad] += c[:pad]
    c[:, pad:2 * pad] += c[:, N + pad:]
    c[:, N:N + pad] += c[:, :pad]
    return np.clip(c[pad:N + pad, pad:N + pad], 0, 1)


keyed = hs.key_mask


def weather(up, orig, seed, prof):
    g_, b_, p_, s_, k_, c_, r_ = prof
    rng = np.random.default_rng(seed)
    x = up.astype(np.float64) / 255.0
    lum = x @ [0.299, 0.587, 0.114]
    mx, mn = x.max(-1), x.min(-1)
    sat = (mx - mn) / (mx + 1e-6)
    # painted lights and glowing displays keep their look: no surface detail on emissive texels
    glow = blur(mx, 3)
    emissive = np.maximum(np.clip((glow - 0.45) * 5, 0, 1) * np.clip((sat - 0.45) * 4, 0, 1),  # coloured lights
                          np.clip((blur(mn, 3) - 0.5) * 6, 0, 1))                               # white lamps
    warm = np.clip(((x[..., 0] - x[..., 2]) - 0.04) * 8, 0, 1) * np.clip(sat * 3, 0, 1)  # rust / ochre paint
    gy, gx = np.gradient(blur(lum, 1.0))
    edge = np.clip(np.hypot(gx, gy) * 18, 0, 1)

    grain = 0.55 * band_noise(rng, 1.5, 4) + 0.45 * band_noise(rng, 4, 12)        # surface roughness
    blotch = band_noise(rng, 40, 160)                                               # material variation
    pits = np.clip(band_noise(rng, 1.5, 3) - 2.2, 0, None) * (0.4 + warm)           # corrosion pits
    streak = band_noise(rng, 2, 10, aniso=(0.12, 1.0))                              # rain / grime streaks
    streak *= np.clip(band_noise(rng, 30, 120) + 0.3, 0, None)
    scr = scratches(rng, 900)
    cavity = np.clip(blur(lum, 6) - blur(lum, 1), 0, None) * 6                      # dirt in recesses

    d = (g_ * 0.04 * grain + b_ * 0.035 * blotch - p_ * 0.25 * pits - s_ * 0.06 * np.clip(streak, 0, None)
         + k_ * scr * (0.08 + 0.45 * edge) - c_ * 0.35 * cavity)
    d -= np.repeat(np.repeat(d.reshape(N // K, K, N // K, K).mean((1, 3)), K, 0), K, 1)  # each 4x4 block: zero mean
    w = (1 - emissive) * np.clip(lum * 6, 0, 1)                                     # shadows stay clean
    local = np.clip(blur(x, 2.0).mean(-1, keepdims=True), 0.02, 0.3)    # detail scales with surface brightness
    dw = (d * w)[..., None]
    out = (x + 0.35 * (x - blur(x, 1.2)) * (1 - emissive)[..., None]      # crisper than the upscale
           + dw * local * 1.6
           + r_ * dw * warm[..., None] * local * 0.4 * np.array([0.6, 0.15, -0.35]))  # rust tint follows the wear
    res = np.clip(np.rint(out * 255), 0, 255).astype(np.uint8)

    keep = keyed(up) | keyed(res)  # the key stays exactly regen's (the original's holes, nothing new)
    res[keep] = up[keep]
    # guard rails: key unchanged, block colours unchanged (layout and painted lighting are the original's)
    assert (keyed(res) == keyed(up)).all() and (keyed(up) == np.repeat(np.repeat(keyed(orig), K, 0), K, 1)).all()
    bm = lambda a: a.astype(float).reshape(N // K, K, N // K, K, 3).mean((1, 3))
    drift = np.abs(bm(res) - bm(up))
    assert drift.mean() < 2.5 and np.percentile(drift, 99) < 14, (drift.mean(), np.percentile(drift, 99))
    return res, float(drift.mean())


def page(world, name):
    tex = hs.tex_dir(world)
    entry = next(e for e in hs.rvisn.read_din_index(str(hs.ci(tex, "texture.din"))) if e.name == name)
    data = hs.ci(tex, "texture.lib").read_bytes()[entry.offset:entry.offset + entry.size]
    img = hs.rvisn.decode_record(data, exact=True)
    return np.asarray(Image.frombytes("RGB", (img.width, img.height), img.exact))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("targets", nargs="*", help="SET/name, e.g. A00/wall")
    ap.add_argument("--all", nargs="?", const="*", metavar="SET",
                    help="every page of SET (every set when SET is omitted) with a regen output")
    ap.add_argument("--force", action="store_true", help="remake pages that already exist (default: skip them)")
    a = ap.parse_args()
    targets = list(a.targets)
    if a.all:
        sets = [a.all] if a.all.startswith("video_") else [f"World_{a.all}"] + (["video_*"] if a.all == "*" else [])
        targets += [f"{hs.set_id(p.parent.name)}/{p.stem}"
                    for s in sets for p in sorted(hs.TEXTURES_1024.glob(f"{s}/*.png"))]
    rec_path = OUT / "material_record.json"
    record = json.loads(rec_path.read_text()) if rec_path.exists() else {}
    for t in targets:
        sid, name = t.split("/")
        world = sid if sid.startswith("video_") else f"World_{sid}"
        src = hs.TEXTURES_1024 / world / f"{name}.png"
        dst = OUT / world / f"{name}.png"
        if name in hs.EXCLUDE_TEXTURES or not src.exists():
            print(f"{t}: {'excluded' if src.exists() else 'no regen output, run godot_hd_sync.py regen first'}")
            continue
        if dst.exists() and not a.force:
            continue
        seed = zlib.crc32(f"{sid}/{name}".encode())
        profile = profile_of(sid, name)
        weight = model_weight(sid, name)
        src_sha = hs.sha256(src)
        # a page another set shares byte for byte gets the same artwork, not a second weathering
        twin = next((k for k, v in record.items() if v["source_sha256"] == src_sha and v["profile"] == profile
                     and v.get("model_weight", 1.0) == weight
                     and k != f"{world}/{name}.png" and "copied_from" not in v and (OUT / k).exists()), None)
        if twin:
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(OUT / twin, dst)
            record[f"{world}/{name}.png"] = {**record[twin], "source": hs.rel(src), "copied_from": twin,
                                             "made": hs.now()}
            rec_path.write_text(json.dumps(record, indent=1, sort_keys=True))
            print(f"{t}: {profile}, identical to {twin}, copied", flush=True)
            continue
        up = np.asarray(Image.open(src).convert("RGB"))
        if up.shape != (N, N, 3):
            print(f"{t}: FAILED, {src} is {up.shape}, need {N}x{N}", flush=True)
            continue
        if weight != 1.0:
            up = tame(up, page(world, name), weight)
        if PROFILES[profile] is None:
            res, drift = up, 0.0
        else:
            try:
                res, drift = weather(up, page(world, name), seed, PROFILES[profile])
            except AssertionError as e:  # a guard rail tripped: report the page, keep going with the rest
                print(f"{t}: FAILED guard rail {e!r}", flush=True)
                continue
        dst.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(res).save(dst, optimize=True)
        record[f"{world}/{name}.png"] = {"source": hs.rel(src), "source_sha256": hs.sha256(src),
                                         "pass": f"hd_material.py v{VERSION}", "profile": profile, "seed": seed,
                                         **({"model_weight": weight} if weight != 1.0 else {}),
                                         "block_drift": round(drift, 3), "sha256": hs.sha256(dst), "made": hs.now()}
        rec_path.write_text(json.dumps(record, indent=1, sort_keys=True))
        print(f"{t}: {profile} ok (mean 4x4 block drift {drift:.2f}/255)", flush=True)


if __name__ == "__main__":
    main()
