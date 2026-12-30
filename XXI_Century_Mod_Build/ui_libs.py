"""Clean the 2D UI sprite libraries (<game>/Libs/*.LIB, Libs/Items/*.LIB) at native size.

  python ui_libs.py MODEL      MODEL: ultrasharp (default) | ultrasharpv2 | animevideov3
                               -> XXI_Century_Mod_Build/Libs/... (install with install_mod.py)

LIB format: u32 0xFF, u32 count, u32 filesize, u32 20, u32 data_start, then count x 9 u32
[type=2, w, h, 0, offset, index, size=w*h, ?, ?]; pixels are raw 8-bit indices at data_start+offset,
palette in <game>/Graphics/<name>.pal (a 2x1 BMP). The UI is drawn into a 640x480 frame buffer, so
sprites keep their size: each one is AI-upscaled 4x, scaled back, and re-mapped onto its own palette.
Bytes are replaced in place; headers, offsets and transparent/background pixels stay identical.
"""
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import textures
from rebuild_assets import to_indexed

BUILD = Path(__file__).resolve().parent
GAME = BUILD.parent
BACKUP = BUILD / "backup_original"
MIN_SIDE = 16  # smaller icons are pixel art; AI only smears them
SKIP = {"font_0", "font_1", "font_2", "font_3", "mouse", "addons", "addons2"}  # fonts, cursor, unknown palette


def palette_for(stem):
    s = stem.lower()
    if s.startswith("item_e"):
        name = "items_e"
    elif s.startswith("item_w"):
        n = int(s[6:])
        name = f"itm_w_{n}" if 13 <= n <= 16 else "items_w"
    else:
        name = {"uicons2": "uicons"}.get(s, s)
    pal = next((p for p in (GAME / "Graphics").glob("*.pal") if p.stem.lower() == name), None)
    if pal is None:
        return None
    with Image.open(pal) as im:
        flat = im.getpalette()
    return [flat[i:i + 3] for i in range(0, 768, 3)]


def entries(d):
    n, data0 = struct.unpack("<I", d[4:8])[0], struct.unpack("<I", d[16:20])[0]
    out = []
    for i in range(n):
        _, w, h, _, off, _, size, _, _ = struct.unpack("<9I", d[20 + 36 * i:56 + 36 * i])
        out.append((w, h, data0 + off, size))
    return out


def protected_indices(d, ents):
    """Index 0 plus the library's dominant border colour (colour key / item background)."""
    border = np.concatenate([np.r_[a[0], a[-1], a[:, 0], a[:, -1]] for a in
                             (np.frombuffer(d[o:o + s], np.uint8).reshape(h, w) for w, h, o, s in ents)])
    vals, counts = np.unique(border, return_counts=True)
    keep = {0}
    if counts.max() >= 0.6 * counts.sum():
        keep.add(int(vals[counts.argmax()]))
    return keep


def main(model="ultrasharp"):
    upscale = textures._upscaler(model)
    libs = sorted((GAME / "Libs").rglob("*.LIB"))
    done = skipped = 0
    for lib in libs:
        rel = lib.relative_to(GAME)
        src = BACKUP / rel if (BACKUP / rel).exists() else lib  # always start from the 1997 original
        pal = None if lib.stem.lower() in SKIP else palette_for(lib.stem)
        if pal is None or (BUILD / rel).exists():  # resumable: a library is written only once complete
            continue
        d = bytearray(src.read_bytes())
        ents = entries(d)
        keep = protected_indices(d, ents)
        # never let a cleaned pixel turn into a transparent/background index
        cand = [c if i not in keep else [-4096, -4096, -4096] for i, c in enumerate(pal)]
        rgb_pal = np.array(pal, np.uint8)
        for w, h, off, size in ents:
            if min(w, h) < MIN_SIDE:
                skipped += 1
                continue
            idx = np.frombuffer(bytes(d[off:off + size]), np.uint8).reshape(h, w)
            small = upscale(Image.fromarray(rgb_pal[idx])).resize((w, h), Image.Resampling.LANCZOS)
            new = to_indexed(np.asarray(small), cand, np.bincount(idx.ravel(), minlength=256).tolist())
            mask = np.isin(idx, list(keep))
            new[mask] = idx[mask]
            d[off:off + size] = new.tobytes()
            done += 1
        out = BUILD / rel
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_bytes(d)
        print(f"{rel}: {len(ents)} sprites, protected indices {sorted(keep)}", flush=True)
    print(f"{done} sprites cleaned, {skipped} tiny ones left as pixel art")


def verify():
    """Headers, sizes and every protected pixel must be byte-identical to the originals."""
    n = 0
    for out in sorted((BUILD / "Libs").rglob("*.LIB")):
        rel = out.relative_to(BUILD)
        src = BACKUP / rel if (BACKUP / rel).exists() else GAME / rel
        a, b = src.read_bytes(), out.read_bytes()
        ents = entries(a)
        assert len(a) == len(b) and a[:min(o for _, _, o, _ in ents)] == b[:min(o for _, _, o, _ in ents)], rel
        keep = protected_indices(a, ents)
        for w, h, o, s in ents:
            ia, ib = np.frombuffer(a[o:o + s], np.uint8), np.frombuffer(b[o:o + s], np.uint8)
            m = np.isin(ia, list(keep))
            assert (ia[m] == ib[m]).all() and not np.isin(ib[~m], list(keep)).any(), f"{rel}: protected pixels changed"
        n += 1
    print(f"OK: {n} libraries keep headers, sizes and transparent pixels")


if __name__ == "__main__":
    arg = sys.argv[1] if len(sys.argv) > 1 else "ultrasharp"
    if arg == "verify":
        verify()
    elif arg in textures.MODELS:
        main(arg)
        verify()
    else:
        sys.exit(__doc__)
