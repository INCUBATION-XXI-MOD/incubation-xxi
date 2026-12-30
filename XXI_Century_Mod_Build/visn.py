"""VISN texture codec (Incubation world textures, WorldSet/World_*/TEXTURES/texture.lib).

decode() runs the game's own decoder from ENG3DFX.DLL inside the Unicorn CPU emulator, so the
result is exactly what the engine sees. The DLL is only read, never modified.

texture.dir is text: "name<TAB><TAB>type idx offset size stamp" per line after a 2-line header.
"""
import struct
from pathlib import Path

import numpy as np
from unicorn import Uc, UC_ARCH_X86, UC_MODE_32
from unicorn.x86_const import UC_X86_REG_EAX, UC_X86_REG_EDI, UC_X86_REG_ESI, UC_X86_REG_ESP

GAME = Path(__file__).resolve().parent.parent
DLL = GAME / "ENG3DFX.DLL"
INIT = 0x40fa11    # codec setup: colour tables, quant tables, Huffman tables; eax = pixel format
RGB565 = 0x565     # format code = bit counts of R, G, B
DECODE = 0x40e49c  # entry the engine calls (0x402e37): esi=src, edi=dst, eax=dst width in pixels
SRC, DST, STACK, RET = 0x10000000, 0x20000000, 0x30000000, 0x3fff0000


def _load_dll():
    d = DLL.read_bytes()
    pe = struct.unpack("<I", d[0x3C:0x40])[0]
    nsec, opt = struct.unpack("<H", d[pe + 6:pe + 8])[0], struct.unpack("<H", d[pe + 20:pe + 22])[0]
    base = struct.unpack("<I", d[pe + 52:pe + 56])[0]
    uc = Uc(UC_ARCH_X86, UC_MODE_32)
    uc.mem_map(base, 0x100000)
    for i in range(nsec):
        _, _, va, rs, ra = struct.unpack("<8sIIII", d[pe + 24 + opt + 40 * i:pe + 24 + opt + 40 * i + 24])
        uc.mem_write(base + va, d[ra:ra + rs])
    for addr, size in ((SRC, 0x200000), (DST, 0x400000), (STACK, 0x100000), (RET, 0x1000)):
        uc.mem_map(addr, size)
    _call(uc, INIT, {UC_X86_REG_EAX: RGB565})
    return uc


def _engine():
    global _uc
    if _uc is None:
        _uc = _load_dll()
    return _uc


def _call(uc, addr, regs=None):
    sp = STACK + 0x80000
    uc.mem_write(sp, struct.pack("<I", RET))
    uc.reg_write(UC_X86_REG_ESP, sp)
    for r, v in (regs or {}).items():
        uc.reg_write(r, v)
    uc.emu_start(addr, RET, count=200_000_000)


_uc = None


def size_of(data):
    w, h = struct.unpack("<HH", data[4:8])
    return w, h


def decode(data):
    """VISN bytes -> HxWx3 uint8 RGB (via the engine's 16-bit RGB565 output)."""
    uc = _engine()
    assert data[:4] == b"VISN", "not a VISN texture"
    w, h = size_of(data)
    uc.mem_write(SRC, bytes(data) + b"\0" * 64)
    uc.mem_write(DST, b"\0" * (w * h * 2))
    _call(uc, DECODE, {UC_X86_REG_ESI: SRC, UC_X86_REG_EDI: DST, UC_X86_REG_EAX: w})
    px = np.frombuffer(bytes(uc.mem_read(DST, w * h * 2)), "<u2").reshape(h, w).astype(np.uint32)
    r, g, b = (px >> 11) & 31, (px >> 5) & 63, px & 31
    return np.dstack([(r << 3) | (r >> 2), (g << 2) | (g >> 4), (b << 3) | (b >> 2)]).astype(np.uint8)


# ---------------------------------------------------------------- encoder
# Bitstream (all mode 2, as every shipped texture): MSB-first bits packed into little-endian 16-bit
# words. Two canonical Huffman tables (chroma, then luma), each: 12-bit symbol count, then code
# lengths coded with a fixed 17-symbol code (0-15 = length delta mod 16, 16 = zero run + 5 bits).
# Then per 8x8 block, row-major: Cb, Cr (chroma table), Y (luma table). Block: 6-bit n,
# 12-bit DC+2048 (unquantised), then n AC values in zigzag order: symbol v+58 for |v|<=58,
# else symbol 116+k followed by v as k-bit two's complement. Engine dequantises AC as (v*q)>>14.
CHROMA_Q, LUMA_Q, IDCT_FN, BLK = 0x4904e8, 0x4902e8, 0x40ee7a, 0x48ee5c
QSCALE_FN, STD_LUMA, STD_CHROMA, CUR_QUALITY = 0x40ee12, 0x41686c, 0x4168ac, 0x416868
CL_LENGTHS = [2, 2, 3, 4, 8, 8, 9, 9, 8, 8, 8, 8, 8, 5, 4, 3, 4]  # read from 0x4167d4
NSYM = 129


def _canonical(lengths):
    """Deflate-style canonical codes (what the engine's builder at 0x40ec52 assigns)."""
    count = [0] * 17
    for n in lengths:
        if n:
            count[n] += 1
    nxt, code = [0] * 17, 0
    for n in range(1, 17):
        code = (code + count[n - 1]) << 1
        nxt[n] = code
    codes = [0] * len(lengths)
    for s, n in enumerate(lengths):
        if n:
            codes[s], nxt[n] = nxt[n], nxt[n] + 1
    return codes


def _huff_lengths(freq, limit=15):
    import heapq
    f = [x for x in freq]
    if sum(1 for x in f if x) < 2:  # the builder needs a real tree
        f[58] = f[58] or 1
        f[59] = f[59] or 1
    while True:
        heap = [(x, i, (s,)) for i, (s, x) in enumerate((s, x) for s, x in enumerate(f) if x)]
        heapq.heapify(heap)
        depth = [0] * len(f)
        uid = len(heap)
        while len(heap) > 1:
            a, b = heapq.heappop(heap), heapq.heappop(heap)
            for s in a[2] + b[2]:
                depth[s] += 1
            heapq.heappush(heap, (a[0] + b[0], uid, a[2] + b[2]))
            uid += 1
        if max(depth) <= limit:
            return depth
        f = [(x + 1) // 2 if x else 0 for x in f]  # ponytail: flatten-and-retry instead of package-merge


class _Bits:
    def __init__(self):
        self.acc, self.n, self.out = 0, 0, bytearray()

    def put(self, value, nbits):
        self.acc = (self.acc << nbits) | (value & ((1 << nbits) - 1))
        self.n += nbits
        while self.n >= 16:
            self.n -= 16
            self.out += struct.pack("<H", (self.acc >> self.n) & 0xFFFF)
        self.acc &= (1 << self.n) - 1

    def finish(self):
        if self.n:
            self.put(0, 16 - self.n)
        return bytes(self.out) + b"\0" * 8  # decoder prefetches past the end


def _tables(quality):
    """Engine-scaled (mult, natural index) per zigzag position, for chroma and luma."""
    uc = _engine()
    for std, dst in ((STD_LUMA, LUMA_Q), (STD_CHROMA, CHROMA_Q)):
        _call(uc, QSCALE_FN, {UC_X86_REG_EAX: quality, UC_X86_REG_ESI: std, UC_X86_REG_EDI: dst})
    uc.mem_write(CUR_QUALITY, struct.pack("<I", quality))
    out = []
    for base in (CHROMA_Q, LUMA_Q):
        ent = [struct.unpack("<ii", bytes(uc.mem_read(base + 8 * k, 8))) for k in range(64)]
        nat, pos = [], 0
        for _, off in ent:
            pos += off
            nat.append(pos // 4)
        out.append((np.array([m for m, _ in ent], np.int64), np.array(nat)))
    return out


_idct_inv = None


def _idct_inverse():
    """Pseudo-inverse of the engine's integer IDCT, measured column by column in the emulator."""
    global _idct_inv
    if _idct_inv is None:
        uc, cols, V = _engine(), [], 1024
        for i in range(64):
            uc.mem_write(BLK, struct.pack("<64i", *[V if j == i else 0 for j in range(64)]))
            _call(uc, IDCT_FN, {UC_X86_REG_ESI: BLK})
            cols.append(np.array(struct.unpack("<64i", bytes(uc.mem_read(BLK + 0x600, 256)))) / V)
        # the decoder relies on its 6 coefficient buffers staying zero past each block's last
        # coefficient; wipe what the measurement left behind
        uc.mem_write(BLK, b"\0" * 0xC00)
        _idct_inv = np.linalg.inv(np.stack(cols, 1))
    return _idct_inv


def _quantise(c, mult, nat):
    """Natural-order IDCT-domain coefficients -> zigzag integer values the bitstream carries."""
    v = np.empty(64, np.int64)
    v[0] = np.clip(np.rint(c[nat[0]]), -2048, 2047)
    ac = c[nat[1:]]
    q = np.rint(ac * 16384 / mult[1:]).astype(np.int64)
    # pick the neighbour whose engine dequantisation ((v*m)>>14) lands closest to the target
    cand = np.stack([q - 1, q, q + 1])
    err = np.abs(((cand * mult[1:]) >> 14) - ac)
    v[1:] = np.clip(cand[err.argmin(0), np.arange(63)], -2047, 2047)
    return v


def encode(rgb, quality=93):
    """HxWx3 uint8 RGB (W, H multiples of 16) -> VISN bytes the engine decodes to the same image."""
    # the engine truncates to RGB565; aim half a step up so truncation lands on the nearest level
    rgb = np.clip(np.asarray(rgb, np.float64) + [255 / 62, 255 / 126, 255 / 62], 0, 255)
    h, w = rgb.shape[:2]
    assert w % 16 == 0 and h % 16 == 0
    R, G, B = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    planes = [  # JFIF, matching the engine's 1.402 / -0.34414 / -0.71414 / 1.772 inverse
        -0.168736 * R - 0.331264 * G + 0.5 * B + 128,
        0.5 * R - 0.418688 * G - 0.081312 * B + 128,
        0.299 * R + 0.587 * G + 0.114 * B,
    ]
    (cq, cnat), (lq, lnat) = _tables(quality)
    inv = _idct_inverse()
    blocks = []  # (table 0=chroma/1=luma, zigzag values)
    for by in range(0, h, 8):
        for bx in range(0, w, 8):
            for p, plane in enumerate(planes):
                t = plane[by:by + 8, bx:bx + 8].reshape(64)
                mult, nat = (cq, cnat) if p < 2 else (lq, lnat)
                blocks.append((0 if p < 2 else 1, _quantise(inv @ t, mult, nat)))

    def sym(v):
        if -58 <= v <= 58:
            return v + 58, 0
        k = int(v if v > 0 else ~v).bit_length() + 1
        return 116 + k, k

    freq = [[0] * NSYM, [0] * NSYM]
    for t, v in blocks:
        last = int(np.flatnonzero(v[1:])[-1]) + 1 if v[1:].any() else 0
        for x in v[1:last + 1]:
            freq[t][sym(int(x))[0]] += 1
    lengths = [_huff_lengths(f) for f in freq]
    codes = [_canonical(l) for l in lengths]
    cl_codes = _canonical(CL_LENGTHS)

    bits = _Bits()
    for L in lengths:  # chroma table first, then luma
        bits.put(NSYM, 12)
        prev = 0
        for n in L:
            d = (n - prev) & 15
            bits.put(cl_codes[d], CL_LENGTHS[d])
            prev = n
    for t, v in blocks:
        last = int(np.flatnonzero(v[1:])[-1]) + 1 if v[1:].any() else 0
        bits.put(last, 6)
        bits.put(int(v[0]) + 2048, 12)
        for x in v[1:last + 1]:
            s, k = sym(int(x))
            bits.put(codes[t][s], lengths[t][s])
            if k:
                bits.put(int(x), k)
    return b"VISN" + struct.pack("<HHBB", w, h, quality, 2) + bits.finish()


def read_lib(tex_dir):
    """-> list of (name, row_fields, bytes) in .dir order."""
    tex_dir = Path(tex_dir)
    lib = (tex_dir / "texture.lib").read_bytes()
    out = []
    for line in (tex_dir / "texture.dir").read_bytes().decode("latin1").splitlines()[2:]:
        f = line.split()
        if len(f) >= 5:
            off, size = int(f[3]), int(f[4])
            out.append((f[0], f, lib[off:off + size]))
    return out
