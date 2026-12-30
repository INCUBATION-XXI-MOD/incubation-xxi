"""World texture pipeline for the 384 VISN textures in <game>/WorldSet/World_*/TEXTURES.

  python textures.py extract          decode every texture with the engine's own decoder -> temp_textures/
  python textures.py enhance MODEL    AI 4x -> back to 256x256 -> light sharpen, background/colour-key
                                      pixels kept exact                    -> temp_textures_MODEL/
  python textures.py build MODEL      re-encode + repack texture.lib/.dir/.din -> WorldSet/World_*/TEXTURES/
  python textures.py verify MODEL     decode every rebuilt texture with the engine decoder, report PSNR

MODEL: ultrasharpv2 (most natural, ~1 min/texture on CPU), ultrasharp (sharpest, ~11 s),
       animevideov3 (smooth, GPU, seconds). Models are loaded from .safetensors only (no pickle).
Textures stay 256x256: that is the largest texture Glide 2 (the game's 3D API) can use.
Edit any PNG in temp_textures_MODEL/ by hand before 'build' to repaint a texture.
"""
import hashlib
import struct
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

import visn

BUILD = Path(__file__).resolve().parent
SRC_WORLDS = BUILD.parent / "WorldSet"
RAW = BUILD / "temp_textures"
OUT_WORLDS = BUILD / "WorldSet"
ESRGAN = BUILD / "tools" / "realesrgan" / "realesrgan-ncnn-vulkan.exe"
TORCH_MODELS = {"ultrasharp": "4x-UltraSharp.safetensors", "ultrasharpv2": "4x-UltraSharpV2.safetensors"}
MODELS = ("animevideov3", *TORCH_MODELS, "xxi")  # xxi = texture_xxi.py material pass (no enhance step)
QUALITY = 93  # same as the shipped textures; keeps texture.lib sizes unchanged


def worlds():
    return sorted(p.parent.parent.name for p in SRC_WORLDS.glob("*/TEXTURES/texture.lib"))


def extract():
    n = 0
    for w in worlds():
        (RAW / w).mkdir(parents=True, exist_ok=True)
        for name, _, data in visn.read_lib(SRC_WORLDS / w / "TEXTURES"):
            Image.fromarray(visn.decode(data)).save(RAW / w / f"{name}.png")
            n += 1
    print(f"{n} textures decoded to {RAW}")


def _upscaler(model):
    """-> function(PIL RGB) -> PIL RGB at 4x."""
    if model == "animevideov3":
        tmp_in, tmp_out = BUILD / "_esrgan_in.png", BUILD / "_esrgan_out.png"

        def run(im):
            im.save(tmp_in)
            r = subprocess.run([str(ESRGAN), "-i", str(tmp_in), "-o", str(tmp_out), "-n", "realesr-animevideov3",
                                "-s", "4"], cwd=ESRGAN.parent, capture_output=True)
            if r.returncode or not tmp_out.exists():
                raise RuntimeError("Real-ESRGAN failed")
            out = Image.open(tmp_out).convert("RGB")
            out.load()
            return out
        return run
    import torch
    from spandrel import ModelLoader
    net = ModelLoader().load_from_file(BUILD / "tools" / "models" / TORCH_MODELS[model]).eval()

    def run(im, T=256, P=32):
        x = torch.from_numpy(np.asarray(im, np.float32) / 255).permute(2, 0, 1)[None]
        H, W = x.shape[2:]
        with torch.inference_mode():
            if max(H, W) <= T:  # textures: whole image, exactly as the shipped remaster was made
                y = net(x)
            else:  # bigger images (640x480 screens): overlapping tiles keep RAM ~1.5 GB
                y = torch.zeros(1, 3, H * 4, W * 4)
                for ty in range(0, H, T):
                    for tx in range(0, W, T):
                        y0, x0, y1, x1 = max(ty - P, 0), max(tx - P, 0), min(ty + T + P, H), min(tx + T + P, W)
                        o = net(x[:, :, y0:y1, x0:x1])
                        th, tw = min(T, H - ty), min(T, W - tx)
                        y[:, :, ty * 4:(ty + th) * 4, tx * 4:(tx + tw) * 4] = \
                            o[:, :, (ty - y0) * 4:(ty - y0 + th) * 4, (tx - x0) * 4:(tx - x0 + tw) * 4]
        y = y[0].permute(1, 2, 0).clamp(0, 1).numpy()
        return Image.fromarray((y * 255 + 0.5).astype(np.uint8))
    return run


def _enhance_one(src, upscale):
    orig = Image.open(src).convert("RGB")
    ai = upscale(orig).resize(orig.size, Image.Resampling.LANCZOS)
    ai = ai.filter(ImageFilter.UnsharpMask(radius=1.0, percent=60, threshold=3))
    o, a = np.asarray(orig).astype(int), np.asarray(ai).copy()
    # keep the atlas background (its most common colour) and near-black exactly as shipped:
    # those are the gaps between atlas pieces and the transparent parts of additive effects
    cols, counts = np.unique(o.reshape(-1, 3), axis=0, return_counts=True)
    bg = cols[counts.argmax()]
    keep = (np.abs(o - bg).max(-1) <= 10) | (o.max(-1) <= 12)
    a[keep] = o[keep]
    return Image.fromarray(a.astype(np.uint8))


def enhance(model):
    enh, upscale = BUILD / f"temp_textures_{model}", _upscaler(model)
    done = {}  # identical textures are shared between worlds; enhance each once
    files = sorted(RAW.glob("*/*.png"))
    for i, src in enumerate(files, 1):
        dst = enh / src.parent.name / src.name
        dst.parent.mkdir(parents=True, exist_ok=True)
        key = hashlib.sha1(src.read_bytes()).hexdigest()
        if key not in done:
            # resumable: a texture already enhanced by an earlier (interrupted) run is reused
            done[key] = Image.open(dst).convert("RGB") if dst.exists() else _enhance_one(src, upscale)
        done[key].save(dst)
        print(f"[{i}/{len(files)}] {len(done)} unique enhanced", flush=True)


def build(model):
    ENH = BUILD / f"temp_textures_{model}"
    for w in worlds():
        src_dir, out_dir = SRC_WORLDS / w / "TEXTURES", OUT_WORLDS / w / "TEXTURES"
        out_dir.mkdir(parents=True, exist_ok=True)
        lib, layout = bytearray(), {}
        for name, _, data in visn.read_lib(src_dir):
            png = ENH / w / f"{name}.png"
            enc = visn.encode(np.asarray(Image.open(png).convert("RGB")), QUALITY) if png.exists() else data
            layout[name] = (len(lib), len(enc))
            lib += enc
        (out_dir / "texture.lib").write_bytes(lib)
        # .dir: rewrite only the offset/size numbers, keep every other byte of each line
        lines = (src_dir / "texture.dir").read_bytes().decode("latin1").split("\r\n")
        for i, line in enumerate(lines):
            f = line.split()
            if len(f) >= 5 and f[0] in layout:
                head, nums = line.split("\t\t", 1)
                n = nums.split(" ")
                n[2], n[3] = map(str, layout[f[0]])
                lines[i] = head + "\t\t" + " ".join(n)
        (out_dir / "texture.dir").write_bytes("\r\n".join(lines).encode("latin1"))
        din = bytearray((src_dir / "texture.din").read_bytes())
        for k in range(struct.unpack("<I", din[4:8])[0]):
            e = 8 + k * 25
            name = din[e + 4:e + 17].split(b"\0")[0].decode("latin1")
            din[e + 17:e + 25] = struct.pack("<II", *layout[name])
        (out_dir / "texture.din").write_bytes(din)
        old = (src_dir / "texture.lib").stat().st_size
        print(f"{w}: {len(layout)} textures, texture.lib {old // 1024} KB -> {len(lib) // 1024} KB")


def verify(model):
    ENH, worst, n = BUILD / f"temp_textures_{model}", 99.0, 0
    for w in worlds():
        out_dir = OUT_WORLDS / w / "TEXTURES"
        ents = visn.read_lib(out_dir)
        din = (out_dir / "texture.din").read_bytes()
        assert struct.unpack("<I", din[4:8])[0] == len(ents), f"{w}: .din/.dir count mismatch"
        for k, (name, f, data) in enumerate(ents):
            e = 8 + k * 25
            assert din[e + 4:e + 17].split(b"\0")[0].decode("latin1") == name
            assert struct.unpack("<II", din[e + 17:e + 25]) == (int(f[3]), int(f[4])), f"{w}/{name}: .din offsets"
            got = visn.decode(data).astype(float)  # the engine's own decoder
            want = np.asarray(Image.open(ENH / w / f"{name}.png").convert("RGB")).astype(float)
            psnr = 10 * np.log10(255 ** 2 / max(np.mean((got - want) ** 2), 1e-9))
            worst, n = min(worst, psnr), n + 1
            if psnr < 35:
                print(f"LOW {w}/{name}: {psnr:.1f} dB")
    print(f"OK: {n} textures decode through the engine decoder; worst PSNR vs target {worst:.1f} dB")
    return 0 if worst >= 35 else 1


if __name__ == "__main__":
    cmds = {"extract": extract, "enhance": enhance, "build": build, "verify": verify}
    args = sys.argv[1:]
    if not args or args[0] not in cmds or (args[0] != "extract" and (len(args) != 2 or args[1] not in MODELS)):
        sys.exit(__doc__)
    sys.exit(cmds[args[0]](*args[1:]) or 0)
