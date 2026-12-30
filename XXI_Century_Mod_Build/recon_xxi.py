"""XXI visual reconstruction (prototype): new surface detail painted by a diffusion model, locked to the original.

  python recon_xxi.py A00/so010000 A00/mauer2 video_Seq_1/fa010000 [--force] [--strength S] [--steps N]
      -> xxi_recon_1024/<World_X | video_X>/<name>.png + recon_record.json

Method (per 1024 page, in overlapping 512 tiles):
  1. Stable Diffusion 1.5 (Realistic Vision 5.1) img2img, conditioned by ControlNet "tile" on the page's current HD
     version, with a material prompt per page (PROMPTS). The model repaints every texel with new material detail
     (plates, seams, wear, grime, skin pores, hair strands) while the tile control holds the layout.
  2. Identity lock, so the result stays the 1997 art: low frequencies (shape, painted lighting, composition) and
     colour (CIELAB a*b*, i.e. faction colours and palette) come from the original page; only luminance detail
     above LOCK_SIGMA comes from the model. UV islands, page size and names are unchanged.
  3. Colour key exact: texels the original keys (mesh_builder.gd colour_key) stay black at 4x; no other texel may
     fall into the key (the rule regen and hd_material follow).
Models: tools/models/sd15/ (safetensors only). CPU, about 1 min per tile step batch; deterministic (seed = name).
"""
import argparse
import hashlib
import json
import time
import zlib

import numpy as np
from PIL import Image

import godot_hd_sync as hs
from hd_material import page

OUT = hs.BUILD / "xxi_recon_1024"
MODELS = hs.BUILD / "tools" / "models" / "sd15"
CKPT = MODELS / "Realistic_Vision_V5.1_fp16-no-ema.safetensors"
CONTROL = MODELS / "control_v11f1e_sd15_tile_fp16.safetensors"
VERSION = 1
N, K, TILE, STRIDE = 1024, 4, 512, 256
IDENTITY = {"A00/so010000", "A00/mauer2"}  # pages whose emblems and signage the model must not repaint
MARK_PCT = (82, 96)
LOCK_SIGMA = 6.0  # px at 1024 (1.5 original texels): detail below it is the model's, shape above it the original's

NEGATIVE = ("cartoon, painting, illustration, anime, cgi render look, blurry, lowres, jpeg artifacts, text, "
            "watermark, logo, oversaturated, neon, deformed, extra objects, frame, border")
PROMPTS = {  # what the surface is made of; no new objects, no new shapes
    "A00/so010000": "texture sheet of a futuristic marine combat suit, armour plates of painted metal and hard "
                    "polymer, worn paint on the edges, fine scratches, dust and grime in the seams, rubber and "
                    "fabric webbing, rivets, realistic materials, highly detailed, sharp focus, photographic",
    "A00/mauer2": "texture of an industrial building facade, weathered painted concrete and steel panels, "
                  "ventilation grilles, heavy metal door, faded hazard stripes, rust streaks, water stains, dirt "
                  "in recesses, realistic materials, highly detailed, sharp focus, photographic",
    "video_Seq_1/fa010000": "texture map of a man's face, photorealistic skin with pores and fine wrinkles, natural "
                            "skin tone variation, stubble, realistic hair strands, detailed eyes and eyebrows, "
                            "highly detailed, sharp focus, studio photograph",
}


def gauss(a, sigma):
    import cv2
    return cv2.GaussianBlur(a, (0, 0), sigma, borderType=cv2.BORDER_REFLECT)


def to_lab(rgb):
    import cv2
    return cv2.cvtColor(rgb.astype(np.float32) / 255.0, cv2.COLOR_RGB2LAB)


def from_lab(lab):
    import cv2
    return np.clip(cv2.cvtColor(lab, cv2.COLOR_LAB2RGB) * 255.0 + 0.5, 0, 255).astype(np.uint8)


def pipeline():
    import torch
    dt = torch.bfloat16  # Zen 4 runs bf16 natively; halves memory (~3 GB) against fp32
    from diffusers import ControlNetModel, StableDiffusionControlNetImg2ImgPipeline, UniPCMultistepScheduler
    torch.set_num_threads(max(1, (torch.get_num_threads() or 6)))
    cn = ControlNetModel.from_single_file(str(CONTROL), torch_dtype=dt)
    pipe = StableDiffusionControlNetImg2ImgPipeline.from_single_file(
        str(CKPT), controlnet=cn, torch_dtype=dt, safety_checker=None, requires_safety_checker=False)
    pipe.scheduler = UniPCMultistepScheduler.from_config(pipe.scheduler.config)
    pipe.enable_attention_slicing()
    pipe.set_progress_bar_config(disable=True)
    return pipe


def generate(pipe, hd, prompt, seed, strength, steps):
    """The model's repaint of the 1024 HD page, tile by tile with feathered overlaps."""
    import torch
    acc = np.zeros((N, N, 3), np.float64)
    wsum = np.zeros((N, N, 1), np.float64)
    ramp = np.minimum(np.arange(TILE) + 1, TILE - np.arange(TILE)).astype(np.float64)
    w = np.minimum(np.minimum.outer(ramp, ramp) / (TILE - STRIDE) * 2, 1.0)[..., None]
    starts = list(range(0, N - TILE + 1, STRIDE))
    for i, y in enumerate(starts):
        for j, x in enumerate(starts):
            tile = Image.fromarray(hd[y:y + TILE, x:x + TILE])
            g = torch.Generator().manual_seed(seed + i * 16 + j)
            t0 = time.time()
            out = pipe(prompt=prompt, negative_prompt=NEGATIVE, image=tile, control_image=tile,
                       strength=strength, num_inference_steps=steps, guidance_scale=6.0,
                       controlnet_conditioning_scale=1.0, generator=g).images[0]
            acc[y:y + TILE, x:x + TILE] += np.asarray(out, np.float64) * w
            wsum[y:y + TILE, x:x + TILE] += w
            print(f"    tile {y},{x}: {time.time() - t0:.0f} s", flush=True)
    return np.clip(acc / wsum + 0.5, 0, 255).astype(np.uint8)


def identity_mask(lr):
    """0..1 where the original carries a mark rather than a surface: emblems, painted signs, lights, grilles --
    texels whose local contrast is in the page's top band (MARK_PCT percentiles of the original's luminance)."""
    hf = gauss(np.abs(lr - gauss(lr, 2.0)), 2.5)
    lo, hi = np.percentile(hf, MARK_PCT)
    return np.clip((hf - lo) / max(hi - lo, 1e-6), 0.0, 1.0)[..., None]


def lock(gen, orig, hd=None):
    """Identity lock: the original's low frequencies and colour, the model's fine luminance detail; exact key.
    With *hd* (pages in IDENTITY), marks found by identity_mask keep the approved HD page's pixels instead."""
    import cv2
    ref = cv2.resize(orig, (N, N), interpolation=cv2.INTER_LANCZOS4)
    lg, lr = to_lab(gen), to_lab(ref)
    out = lr.copy()
    out[..., 0] = gauss(lr[..., 0], LOCK_SIGMA) + (lg[..., 0] - gauss(lg[..., 0], LOCK_SIGMA))
    out[..., 1:] = gauss(lr[..., 1:], 1.0)
    if hd is not None:
        m = identity_mask(lr[..., 0])
        out = ((1.0 - m) * out + m * to_lab(hd)).astype(np.float32)
    res = from_lab(out)
    key = np.repeat(np.repeat(hs.key_mask(orig), K, 0), K, 1)
    res[key] = 0
    res[hs.key_mask(res) & ~key, 1] = hs.KEY_GREEN + 1
    assert (hs.key_mask(res) == key).all()
    return res


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("targets", nargs="+", help="SET/name with a prompt in PROMPTS, e.g. A00/so010000")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--strength", type=float, default=0.55)
    ap.add_argument("--steps", type=int, default=24)
    ap.add_argument("--relock", type=float, metavar="SIGMA",
                    help="only re-apply the identity lock to the saved raw output with this LOCK_SIGMA")
    a = ap.parse_args()
    rec_path = OUT / "recon_record.json"
    record = json.loads(rec_path.read_text()) if rec_path.exists() else {}
    pipe = None
    for t in a.targets:
        sid, name = t.split("/")
        world = sid if sid.startswith("video_") else f"World_{sid}"
        dst = OUT / world / f"{name}.png"
        if a.relock:
            global LOCK_SIGMA
            LOCK_SIGMA = a.relock
            gen = np.asarray(Image.open(dst.with_name(f"{name}.raw.png")).convert("RGB"))
            hd = np.asarray(Image.open(hs.HD / "textures" / sid / f"{name}.png").convert("RGB")) if t in IDENTITY else None
            Image.fromarray(lock(gen, page(world, name), hd)).save(dst)
            record[t].update(lock_sigma=a.relock, identity_mask=list(MARK_PCT) if t in IDENTITY else None,
                             sha256=hs.sha256(dst), relocked=hs.now())
            rec_path.write_text(json.dumps(record, indent=1, sort_keys=True))
            print(f"{t}: relocked at sigma {a.relock}")
            continue
        if dst.exists() and not a.force:
            print(f"{t}: exists (--force to remake)")
            continue
        hd_src = hs.HD / "textures" / sid / f"{name}.png"
        orig = page(world, name)
        hd = np.asarray(Image.open(hd_src).convert("RGB"))
        assert orig.shape == (N // K, N // K, 3) and hd.shape == (N, N, 3), (orig.shape, hd.shape)
        pipe = pipe or pipeline()
        seed = zlib.crc32(t.encode())
        print(f"{t}: generating ({a.strength} strength, {a.steps} steps)", flush=True)
        t0 = time.time()
        gen = generate(pipe, hd, PROMPTS[t], seed, a.strength, a.steps)
        res = lock(gen, orig, hd if t in IDENTITY else None)
        dst.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(gen).save(dst.with_name(f"{name}.raw.png"))  # unlocked model output, for review only
        Image.fromarray(res).save(dst)
        record[t] = {"version": VERSION, "made": hs.now(), "seconds": round(time.time() - t0),
                     "model": CKPT.name, "control": CONTROL.name, "prompt": PROMPTS[t], "negative": NEGATIVE,
                     "strength": a.strength, "steps": a.steps, "seed": seed, "tile": [TILE, STRIDE],
                     "lock_sigma": LOCK_SIGMA, "identity_mask": list(MARK_PCT) if t in IDENTITY else None,
                     "init_and_control": hs.rel(hd_src),
                     "init_sha256": hs.sha256(hd_src), "original": f"{world}/texture.lib:{name}",
                     "original_sha256": hashlib.sha256(orig.tobytes()).hexdigest(), "sha256": hs.sha256(dst)}
        rec_path.write_text(json.dumps(record, indent=1, sort_keys=True))
        print(f"{t}: done in {time.time() - t0:.0f} s -> {hs.rel(dst)}", flush=True)


if __name__ == "__main__":
    main()
