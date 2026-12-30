#!/usr/bin/env python
"""xxi_convert_world.py: caps world / prop textures at 1024 px on the longest side (CLAUDE.md section 2), for the builder's `convert` stage.

  python xxi_convert_world.py --inputs-json FILE --out DIR [--max-side 1024] [--pillow-exact 13.0.0]
  python xxi_convert_world.py --compare --inputs-json ORIGINALS.json --converted DIR --report FILE   (quality evidence, PSNR per file)
  python xxi_convert_world.py --selftest

`--inputs-json` is {relative path: file} (the builder's private read-only copies). Every file is written to DIR under the SAME relative path, with the same
format and pixel mode: PNG stays PNG (8 bit RGB / RGBA / L / LA), JPEG stays JPEG, WebP stays WebP (lossless when the source is lossless). The aspect ratio
is kept, the longest side becomes --max-side, Lanczos. A file already within the limit is copied byte for byte. Nothing but DIR is written.

Pixel rules
  * RGBA: the alpha of these packs is DATA (puddle roughness, cavity, spill strength...), so every channel is resized on its own, nothing is premultiplied.
    Only a colour texture (name has alb / albedo / color / diffuse) whose alpha is not constant is a coverage alpha: it is premultiplied in float,
    resized, and un-premultiplied again, so cut-out edges do not darken (Pillow's own RGBA resize would premultiply the data maps too: not used).
  * Normal maps (name token nor / nrm / normal / n, e.g. concrete_nor_gl_2k.jpg, ground_mac_n.png): re-normalised to unit length after the resize.
  * Refused BY NAME, never degraded silently: palette, 16 bit or 1 bit PNG, a PNG with tRNS, animated files, CMYK JPEG, JPEG with an EXIF turn,
    a file whose extension does not match its bytes, a Pillow of another major version.
Deterministic: fixed encoder settings, no metadata kept (PNG ancillary chunks and JPEG EXIF dropped; a JPEG ICC profile is copied as is).
"""
import argparse
import json
import math
import os
import re
import shutil
import struct
import sys
import tempfile
from pathlib import Path

PILLOW_MAJOR = "13"
MAX_SIDE = 1024
JPEG_QUALITY = 95
WEBP_QUALITY = 95
COLOUR_RE = re.compile(r"(^|[_\-.])(alb|albedo|color|colour|diffuse|basecolor)([_\-.]|$)")
NORMAL_RE = re.compile(r"(^|[_\-.])(nor|nrm|normal|n)([_\-.]|$)")


class Refuse(Exception):
    """A file or the environment this tool will not convert; the message names it."""


def load_pillow(exact=None):
    try:
        import PIL
        from PIL import Image
    except ImportError:
        raise Refuse("Pillow is not installed; this tool is tied to Pillow " + PILLOW_MAJOR + ".x")
    if PIL.__version__.split(".")[0] != PILLOW_MAJOR:
        raise Refuse(f"Pillow {PIL.__version__} found, this tool writes bytes tied to Pillow {PILLOW_MAJOR}.x: refused")
    if exact and PIL.__version__ != exact:
        raise Refuse(f"Pillow {PIL.__version__} found, the build pins {exact}: refused")
    return Image


def sniff(data):
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return "PNG"
    if data[:2] == b"\xff\xd8":
        return "JPEG"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "WEBP"
    return None


def png_header(data):
    w, h, depth, ctype, _c, _f, interlace = struct.unpack(">IIBBBBB", data[16:29])
    chunks, i = [], 8
    while i + 8 <= len(data):
        n, t = struct.unpack(">I4s", data[i:i + 8])
        chunks.append(t)
        i += 12 + n
    return w, h, depth, ctype, chunks


def webp_chunks(data):
    chunks, i = [], 12
    while i + 8 <= len(data):
        t, n = data[i:i + 4], struct.unpack("<I", data[i + 4:i + 8])[0]
        chunks.append(t)
        i += 8 + n + (n & 1)
    return chunks


def target_size(w, h, limit):
    s = limit / max(w, h)
    return max(1, round(w * s)), max(1, round(h * s))


def name_flags(rel):
    stem = os.path.splitext(os.path.basename(rel).lower())[0]
    return bool(COLOUR_RE.search(stem)), bool(NORMAL_RE.search(stem))


# ------------------------------------------------------------------------------------------------------------------ pixels
def resize_float_premult(Image, im, size):
    """RGBA colour texture with a coverage alpha: premultiply in float, Lanczos, un-premultiply (plain colour where the alpha is ~0)."""
    from PIL import ImageMath
    r, g, b, a = (im.getchannel(i) for i in range(4))
    af = a.convert("F")
    outs = []
    plain = [c.resize(size, Image.LANCZOS) for c in (r, g, b)]
    a_small = af.resize(size, Image.LANCZOS)
    for c, pl in zip((r, g, b), plain):
        pm = ImageMath.lambda_eval(lambda x: x["c"] * x["a"] / 255.0, c=c.convert("F"), a=af).resize(size, Image.LANCZOS)
        un = ImageMath.lambda_eval(lambda x: x["p"] * 255.0 / x["a"], p=pm, a=ImageMath.lambda_eval(lambda x: x["a"] + (x["a"] < 0.5) * 1.0, a=a_small))
        mask = ImageMath.lambda_eval(lambda x: (x["a"] >= 0.5) * 255, a=a_small).convert("L")
        un8 = ImageMath.lambda_eval(lambda x: x["u"] + 0.5, u=un).convert("L")           # round half up; convert clips to 0..255
        outs.append(Image.composite(un8, pl, mask))
    a8 = ImageMath.lambda_eval(lambda x: x["a"] + 0.5, a=a_small).convert("L")
    return Image.merge("RGBA", outs + [a8])


def resize_pixels(Image, im, size, colour):
    mode = im.mode
    if mode in ("RGB", "L"):
        return im.resize(size, Image.LANCZOS)
    if mode in ("RGBA", "LA"):
        lo, hi = im.getchannel("A").getextrema()
        if colour and lo != hi and mode == "RGBA":
            return resize_float_premult(Image, im, size)
        return Image.merge(mode, [c.resize(size, Image.LANCZOS) for c in im.split()])       # alpha is data: every channel alone
    raise Refuse(f"pixel mode {mode!r}")


def renormalise(Image, im):
    """RGB normal map -> unit length vectors again (x = 2v/255 - 1), a zero vector becomes straight up."""
    if im.mode != "RGB":
        raise Refuse(f"a normal map must be RGB, this is {im.mode}")
    dec = [v * 2.0 / 255.0 - 1.0 for v in range(256)]
    src = im.tobytes()
    out = bytearray(len(src))
    sq = math.sqrt
    for i in range(0, len(src), 3):
        x, y, z = dec[src[i]], dec[src[i + 1]], dec[src[i + 2]]
        n = sq(x * x + y * y + z * z)
        if n < 1e-6:
            out[i], out[i + 1], out[i + 2] = 128, 128, 255
            continue
        n = 127.5 / n
        out[i] = min(255, max(0, int(x * n + 127.5 + 0.5)))
        out[i + 1] = min(255, max(0, int(y * n + 127.5 + 0.5)))
        out[i + 2] = min(255, max(0, int(z * n + 127.5 + 0.5)))
    return Image.frombytes("RGB", im.size, bytes(out))


def convert_file(Image, rel, src, dst, limit):
    """Returns (status, (w0, h0), (w1, h1), note). status: 'kept' (copied unchanged) or 'resized'."""
    data = Path(src).read_bytes()
    fmt = sniff(data)
    ext = os.path.splitext(rel)[1].lower()
    if fmt is None or {"PNG": (".png",), "JPEG": (".jpg", ".jpeg"), "WEBP": (".webp",)}[fmt].count(ext) == 0:
        raise Refuse(f"{rel}: the bytes are {fmt or 'not a known image'}, the name says {ext}")
    if fmt == "PNG":
        w, h, depth, ctype, chunks = png_header(data)
        if depth != 8:
            raise Refuse(f"{rel}: PNG with {depth} bits per channel (only 8 bit is converted; 16/1/2/4 bit would be degraded)")
        if ctype == 3 or b"PLTE" in chunks:
            raise Refuse(f"{rel}: palette PNG (converting it would change the pixel mode)")
        if b"tRNS" in chunks:
            raise Refuse(f"{rel}: PNG with a tRNS transparency key")
        if b"acTL" in chunks:
            raise Refuse(f"{rel}: animated PNG")
    if fmt == "WEBP":
        ch = webp_chunks(data)
        if b"ANIM" in ch or b"ANMF" in ch:
            raise Refuse(f"{rel}: animated WebP")
    with Image.open(src) as im:
        im.load()
        w0, h0 = im.size
        if max(w0, h0) <= limit:
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dst)
            return "kept", (w0, h0), (w0, h0), ""
        if getattr(im, "n_frames", 1) > 1:
            raise Refuse(f"{rel}: more than one frame")
        if fmt == "JPEG":
            if im.mode not in ("RGB", "L"):
                raise Refuse(f"{rel}: JPEG in mode {im.mode} (CMYK or other)")
            if im.getexif().get(0x0112, 1) != 1:
                raise Refuse(f"{rel}: JPEG with an EXIF turn (the pixels would change meaning)")
        mode_in = im.mode
        if fmt == "PNG" and mode_in not in ("RGB", "RGBA", "L", "LA"):
            raise Refuse(f"{rel}: PNG pixel mode {mode_in}")
        if fmt == "WEBP" and mode_in not in ("RGB", "RGBA"):
            raise Refuse(f"{rel}: WebP pixel mode {mode_in}")
        colour, normal = name_flags(rel)
        size = target_size(w0, h0, limit)
        res = resize_pixels(Image, im, size, colour)
        if normal:
            res = renormalise(Image, res)
        icc = im.info.get("icc_profile") if fmt == "JPEG" else None
        lossless = fmt == "WEBP" and b"VP8L" in webp_chunks(data)
    assert res.mode == mode_in and res.size == size
    dst.parent.mkdir(parents=True, exist_ok=True)
    if fmt == "PNG":
        res.save(dst, "PNG", optimize=True, compress_level=9)
    elif fmt == "JPEG":
        kw = {"icc_profile": icc} if icc else {}
        res.save(dst, "JPEG", quality=JPEG_QUALITY, subsampling=0, optimize=True, progressive=False, **kw)
    else:
        res.save(dst, "WEBP", lossless=lossless, quality=100 if lossless else WEBP_QUALITY, method=6, exact=lossless)
    note = ("normal map renormalised" if normal else "") + ("; coverage alpha premultiplied" if colour and mode_in == "RGBA" else "")
    return "resized", (w0, h0), size, note.strip("; ")


# ------------------------------------------------------------------------------------------------------------------ stage
def read_inputs(path):
    try:
        mapping = json.loads(Path(path).read_bytes().decode("utf-8"))
    except (OSError, ValueError) as e:
        raise Refuse(f"--inputs-json {path}: {e}")
    if not isinstance(mapping, dict):
        raise Refuse("--inputs-json must be an object {relative path: file}")
    for rel in mapping:
        parts = rel.split("/")
        if rel.startswith("/") or "\\" in rel or ":" in rel or any(p in ("", ".", "..") for p in parts):
            raise Refuse(f"input path {rel!r} is not a plain relative path")
    return mapping


def run_stage(inputs_json, out, limit, exact=None):
    Image = load_pillow(exact)
    mapping = read_inputs(inputs_json)
    out = Path(out).resolve()
    n_rs = n_kept = 0
    for rel in sorted(mapping):
        dst = (out / rel).resolve()
        if out not in dst.parents:
            raise Refuse(f"output of {rel!r} would leave the output folder")
        status, _a, _b, _n = convert_file(Image, rel, mapping[rel], dst, limit)
        n_rs += status == "resized"
        n_kept += status == "kept"
    print(f"xxi_convert_world: {n_rs} resized to <= {limit}, {n_kept} copied unchanged, Pillow {sys.modules['PIL'].__version__}")
    return 0


# ------------------------------------------------------------------------------------------------------------------ evidence
def family_of(rel):
    base = os.path.basename(rel).lower()
    stem, ext = os.path.splitext(base)
    stem = re.sub(r"\d+", "N", stem)
    if "/cc0/" in "/" + rel.lower() or "_nor_" in stem:
        return "cc0 normal (jpg)"
    if stem.endswith("_msk") or stem == "deck_msk":
        return "mission mask atlas (*_msk)"
    if stem.endswith("_lm"):
        return "lightmap (*_lm)"
    if stem.startswith(("ground_mac", "mac_")):
        return "macro maps (ground_mac_*)"
    if stem in ("deck_albedo", "deck_noise", "deck_rough"):
        return stem.replace("deck_", "deck ") + " (floor146 / floor274)"
    if stem == "spill":
        return "spill"
    if stem == "deck_trf":
        return "deck_trf"
    if stem.endswith("_alb"):
        return "baked albedo (*_alb)"
    if "hall" in stem:
        return "hall material packs"
    return "other"


def psnr_mad(Image, a, b):
    from PIL import ImageChops
    d = ImageChops.difference(a, b)
    h = d.histogram()
    n = a.size[0] * a.size[1] * len(d.getbands())
    se = sum(c * (i % 256) ** 2 for i, c in enumerate(h))
    ad = sum(c * (i % 256) for i, c in enumerate(h))
    mse = se / n
    return (99.0 if mse == 0 else 10 * math.log10(255.0 * 255.0 / mse)), ad / n


def compare(inputs_json, converted, report):
    Image = load_pillow()
    mapping = read_inputs(inputs_json)
    conv = Path(converted)
    rows = []
    for rel in sorted(mapping):
        c = conv / rel
        if not c.is_file():
            continue
        if Path(mapping[rel]).read_bytes() == c.read_bytes():
            continue
        with Image.open(mapping[rel]) as o, Image.open(c) as n:
            o.load()
            n.load()
            back = n.resize(o.size, Image.LANCZOS) if n.mode in ("RGB", "L") else Image.merge(n.mode, [c.resize(o.size, Image.LANCZOS) for c in n.split()])   # per band: Pillow would premultiply a data alpha
            p, mad = psnr_mad(Image, o, back) if o.mode == back.mode else (None, None)
            rows.append({"path": rel, "family": family_of(rel), "from": list(o.size), "to": list(n.size), "mode": o.mode,
                         "bytes_before": os.path.getsize(mapping[rel]), "bytes_after": os.path.getsize(c),
                         "psnr_db": None if p is None else round(p, 2), "mad": None if mad is None else round(mad, 3)})
    fam = {}
    for r in rows:
        f = fam.setdefault(r["family"], {"count": 0, "bytes_before": 0, "bytes_after": 0, "worst_psnr_db": None, "worst_file": None})
        f["count"] += 1
        f["bytes_before"] += r["bytes_before"]
        f["bytes_after"] += r["bytes_after"]
        if r["psnr_db"] is not None and (f["worst_psnr_db"] is None or r["psnr_db"] < f["worst_psnr_db"]):
            f["worst_psnr_db"], f["worst_file"] = r["psnr_db"], r["path"]
    worst = sorted((r for r in rows if r["psnr_db"] is not None), key=lambda r: r["psnr_db"])[:10]
    doc = {"schema": "xxi.convert_world_stats/1", "method": "converted file scaled back up to the original size with Lanczos; PSNR (8 bit, all bands) and mean abs diff per file",
           "files": len(rows), "bytes_before": sum(r["bytes_before"] for r in rows), "bytes_after": sum(r["bytes_after"] for r in rows),
           "families": fam, "worst_10": [{"path": r["path"], "psnr_db": r["psnr_db"], "mad": r["mad"]} for r in worst], "per_file": rows}
    Path(report).parent.mkdir(parents=True, exist_ok=True)
    Path(report).write_bytes((json.dumps(doc, indent=1, sort_keys=True) + "\n").encode("utf-8"))
    print(f"{'family':40} {'n':>4} {'MB before':>10} {'MB after':>9} {'worst PSNR':>10}")
    for k, v in sorted(fam.items()):
        print(f"{k:40} {v['count']:4d} {v['bytes_before'] / 1e6:10.1f} {v['bytes_after'] / 1e6:9.1f} {v['worst_psnr_db']!s:>10}")
    print("worst 10:")
    for r in worst:
        print(f"  {r['psnr_db']:6.2f} dB  mad {r['mad']:6.3f}  {r['path']}")
    return 0


# ------------------------------------------------------------------------------------------------------------------ selftest
def selftest():
    Image = load_pillow()
    from PIL import ImageDraw
    n_ok = 0

    def check(name, cond):
        nonlocal n_ok
        if not cond:
            print("FAIL", name)
            raise SystemExit(1)
        n_ok += 1
        print("  ok  ", name)

    def refuses(fn, word):
        try:
            fn()
        except Refuse as e:
            return word in str(e)
        return False
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        src = td / "in"
        src.mkdir()

        def make(rel, im, **kw):
            p = src / rel
            p.parent.mkdir(parents=True, exist_ok=True)
            im.save(p, **kw)
            return p
        rgb = Image.new("RGB", (2048, 1024))
        d = ImageDraw.Draw(rgb)
        for i in range(0, 2048, 16):
            d.rectangle([i, 0, i + 7, 1023], fill=(i % 256, 255 - i % 256, 90))
        rgba = Image.merge("RGBA", [*rgb.split(), Image.linear_gradient("L").resize((2048, 1024))])
        files = {"a/deck_x.png": make("a/deck_x.png", rgb), "a/mask_msk.png": make("a/mask_msk.png", rgba),
                 "a/small.png": make("a/small.png", rgb.resize((512, 256))), "a/c.jpg": make("a/c.jpg", rgb, quality=90),
                 "a/w.webp": make("a/w.webp", rgb, quality=80), "a/wl.webp": make("a/wl.webp", rgb, lossless=True),
                 "a/odd.png": make("a/odd.png", rgb.resize((1097, 300))), "a/grey.png": make("a/grey.png", rgb.convert("L"))}
        mapping = {k: str(v) for k, v in files.items()}
        (td / "m.json").write_bytes(json.dumps(mapping).encode("utf-8"))
        outs = []
        for n in ("o1", "o2"):
            run_stage(td / "m.json", td / n, 1024)
            outs.append(td / n)
        same = all((outs[0] / k).read_bytes() == (outs[1] / k).read_bytes() for k in files)
        check("two runs give identical bytes", same)
        for k in files:
            with Image.open(outs[0] / k) as r, Image.open(files[k]) as o:
                want = target_size(*o.size, 1024) if max(o.size) > 1024 else o.size
                check(f"{k}: size {o.size} -> {r.size}, format {r.format}, mode {r.mode}", r.size == want and r.format == o.format and r.mode == o.mode)
        check("a file within the limit is copied byte for byte", (outs[0] / "a/small.png").read_bytes() == files["a/small.png"].read_bytes())
        with Image.open(outs[0] / "a/odd.png") as r:
            check("odd size 1097x300 -> 1024x280 (ratio kept)", r.size == (1024, 280))
        wl = Image.open(outs[0] / "a/wl.webp")
        check("a lossless WebP stays lossless", b"VP8L" in webp_chunks((outs[0] / "a/wl.webp").read_bytes()) and b"VP8L" not in webp_chunks((outs[0] / "a/w.webp").read_bytes()))
        wl.close()
        # data alpha: nothing premultiplied (a transparent texel keeps its colour channels)
        data = Image.new("RGBA", (2048, 2048), (200, 100, 50, 0))
        data.paste((10, 240, 30, 255), (0, 0, 1024, 2048))
        p = make("b/pack_msk.png", data)
        mp = {"b/pack_msk.png": str(p)}
        (td / "m2.json").write_bytes(json.dumps(mp).encode("utf-8"))
        run_stage(td / "m2.json", td / "o3", 1024)
        r = Image.open(td / "o3/b/pack_msk.png")
        check("RGBA data pack: colour of an alpha-0 area is kept (no premultiply)", r.getpixel((900, 100)) == (200, 100, 50, 0) and r.getpixel((100, 100)) == (10, 240, 30, 255))
        # coverage alpha on a colour texture: the edge colour does not darken
        alb = Image.new("RGBA", (2048, 2048), (255, 255, 255, 0))
        alb.paste((255, 255, 255, 255), (0, 0, 1000, 2048))
        p = make("b/leaf_albedo.png", alb)
        (td / "m3.json").write_bytes(json.dumps({"b/leaf_albedo.png": str(p)}).encode("utf-8"))
        run_stage(td / "m3.json", td / "o4", 1024)
        r = Image.open(td / "o4/b/leaf_albedo.png")
        edge = [r.getpixel((x, 50)) for x in range(488, 512)]
        check("coverage alpha: the white edge stays white where alpha > 0", all(px[:3] == (255, 255, 255) for px in edge if px[3] > 8))
        # normal maps are unit length again
        nrm = Image.new("RGB", (2048, 2048))
        dn = ImageDraw.Draw(nrm)
        for i in range(0, 2048, 4):
            dn.rectangle([i, 0, i + 1, 2047], fill=(255 if (i // 4) % 2 else 0, 128, 255 if (i // 4) % 2 else 200))
        p = make("b/rock_nor_gl_2k.png", nrm)
        (td / "m4.json").write_bytes(json.dumps({"b/rock_nor_gl_2k.png": str(p)}).encode("utf-8"))
        run_stage(td / "m4.json", td / "o5", 1024)
        r = Image.open(td / "o5/b/rock_nor_gl_2k.png")
        worst = max(abs(math.sqrt(sum((v * 2 / 255 - 1) ** 2 for v in r.getpixel((x, 7)))) - 1) for x in range(0, 1024, 3))
        check(f"normal map renormalised (worst length error {worst:.3f})", worst < 0.012)
        # audit R1: a JPEG normal map (the cc0 packs ship them as .jpg) is re-normalised too, and stays a JPEG
        gr = Image.linear_gradient("L").resize((2048, 2048)).point(lambda v: 60 + v * 140 // 255)       # a smooth, NOT unit-length normal field (JPEG blocks stay small)
        nrm_s = Image.merge("RGB", [gr, Image.new("L", (2048, 2048), 128), Image.new("L", (2048, 2048), 255)])
        p = make("b/rock_nor_gl_2k.jpg", nrm_s, quality=95, subsampling=0)
        (td / "m4j.json").write_bytes(json.dumps({"b/rock_nor_gl_2k.jpg": str(p)}).encode("utf-8"))
        run_stage(td / "m4j.json", td / "o5j", 1024)
        r = Image.open(td / "o5j/b/rock_nor_gl_2k.jpg")
        worst_j = max(abs(math.sqrt(sum((v * 2 / 255 - 1) ** 2 for v in r.getpixel((x, 7)))) - 1) for x in range(0, 1024, 3))
        check(f"JPEG normal map: still a JPEG, 1024 px, unit length again (worst length error {worst_j:.3f})", r.format == "JPEG" and r.size == (1024, 1024) and worst_j < 0.02)
        # audit R1: the boundary of the cap: 1024 px is within the limit (copied byte for byte), 1025 px is resized (to 1024)
        edge = {"e/a1024.png": make("e/a1024.png", rgb.resize((1024, 1024))), "e/a1025.png": make("e/a1025.png", rgb.resize((1025, 1025))),
                "e/a1025w.png": make("e/a1025w.png", rgb.resize((1025, 400))), "e/a1024w.png": make("e/a1024w.png", rgb.resize((1024, 2))),
                "e/t1025.png": make("e/t1025.png", rgb.resize((400, 1025)))}
        (td / "me.json").write_bytes(json.dumps({k: str(v) for k, v in edge.items()}).encode("utf-8"))
        run_stage(td / "me.json", td / "oe", 1024)
        got = {}
        for k in edge:
            with Image.open(td / "oe" / k) as r:
                got[k] = r.size
        check("boundary: 1024x1024 and 1024x2 are copied unchanged, 1025x1025 -> 1024x1024, 1025x400 -> 1024x400, 400x1025 -> 400x1024",
              got == {"e/a1024.png": (1024, 1024), "e/a1024w.png": (1024, 2), "e/a1025.png": (1024, 1024), "e/a1025w.png": (1024, 400), "e/t1025.png": (400, 1024)}
              and (td / "oe/e/a1024.png").read_bytes() == edge["e/a1024.png"].read_bytes() and (td / "oe/e/a1025.png").read_bytes() != edge["e/a1025.png"].read_bytes())
        check("name flags: nor/nrm/normal/n are normals, noise is not", [name_flags(n)[1] for n in ("a_nor_gl_2k.jpg", "x_nrm.png", "hall_normal.png", "ground_mac_n.png", "deck_noise.png", "snow.png")] == [True, True, True, True, False, False])
        # refusals by name
        p16 = make("c/deep.png", Image.new("I;16", (2048, 2048), 40000))
        pal = make("c/pal.png", Image.new("P", (2048, 2048), 3))
        trn = make("c/trn.png", Image.new("RGB", (2048, 2048), (1, 2, 3)), transparency=(1, 2, 3))
        for nm, word in (("deep", "16"), ("pal", "palette"), ("trn", "tRNS")):
            mpx = {f"c/{nm}.png": str(src / f"c/{nm}.png")}
            (td / "mx.json").write_bytes(json.dumps(mpx).encode("utf-8"))
            check(f"{nm}.png is refused by name ({word})", refuses(lambda: run_stage(td / "mx.json", td / "ox", 1024), nm + ".png"))
        shutil.copyfile(src / "a/deck_x.png", src / "a/liar.jpg")
        (td / "mx.json").write_bytes(json.dumps({"a/liar.jpg": str(src / "a/liar.jpg")}).encode("utf-8"))
        check("a .jpg that holds PNG bytes is refused", refuses(lambda: run_stage(td / "mx.json", td / "ox", 1024), "liar.jpg"))
        (td / "mx.json").write_bytes(json.dumps({"../x.png": str(src / "a/deck_x.png")}).encode("utf-8"))
        check("an escaping path is refused", refuses(lambda: run_stage(td / "mx.json", td / "ox", 1024), "plain relative"))
        check("another Pillow pin is refused", refuses(lambda: load_pillow("12.9.9"), "pins"))
    print(f"xxi_convert_world selftest: {n_ok} checks passed")
    return 0


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--inputs-json")
    ap.add_argument("--out")
    ap.add_argument("--max-side", type=int, default=MAX_SIDE)
    ap.add_argument("--pillow-exact")
    ap.add_argument("--compare", action="store_true")
    ap.add_argument("--converted")
    ap.add_argument("--report")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args(argv[1:])
    try:
        if a.selftest:
            return selftest()
        if a.compare:
            if not (a.inputs_json and a.converted and a.report):
                ap.error("--compare needs --inputs-json, --converted and --report")
            return compare(a.inputs_json, a.converted, a.report)
        if not (a.inputs_json and a.out):
            ap.error("needs --inputs-json and --out")
        if not 1 <= a.max_side <= 8192:
            ap.error("--max-side must be 1..8192")
        return run_stage(a.inputs_json, a.out, a.max_side, a.pillow_exact)
    except Refuse as e:
        print(f"REFUSED: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
