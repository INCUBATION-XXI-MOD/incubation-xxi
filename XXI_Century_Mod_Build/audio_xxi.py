"""Remaster the 1997 sound effects (Waves/) and briefing voices (Briefing/): 8-bit 22 kHz -> 16-bit 44.1 kHz.

  python audio_xxi.py            -> XXI_Century_Mod_Build/{Waves,Briefing}/ (then: python install_mod.py install)
  python audio_xxi.py MB100AIF   only files whose name contains the text (for listening tests)

Per file (ffmpeg): FFT denoise tuned to the 8-bit hiss floor (~-50 dBFS), soxr resampling, a mild harmonic
exciter so the band above 11 kHz the 22 kHz originals never had is not empty. afftdn delays the sound by
~25 ms, so the result is aligned back to the original by cross-correlation and cut to the exact original
length (lip sync / effect timing unchanged). Sources are always the originals (backup_original/ once
installed), so reruns never process twice.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import scipy.io.wavfile as wf
from scipy.signal import correlate, resample_poly

BUILD = Path(__file__).resolve().parent
GAME = BUILD.parent
SETS = ("Waves", "Briefing")
RATE = 44100
CHAIN = ("afftdn=nr=12:nf=-50:tn=1,aresample=44100:resampler=soxr:precision=28,"
         "aexciter=amount=1:drive=6:freq=5500:ceil=16000")


def as_float(x):
    if x.dtype == np.uint8:
        return (x.astype(np.float64) - 128) / 128
    return x.astype(np.float64) / np.iinfo(x.dtype).max


def remaster(src, dst):
    r, x = wf.read(src)
    x = as_float(x)
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td) / "o.wav"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(src), "-af", f"apad=pad_dur=0.2,{CHAIN}",
                        "-c:a", "pcm_s16le", str(tmp)], check=True)
        _, y = wf.read(tmp)
    y = as_float(y)
    ref = resample_poly(x, RATE, r) if r != RATE else x
    n = len(ref)
    lag = 0
    if np.abs(ref).max() > 1e-3:
        c = correlate(y[:n + 4000], ref, "full", method="fft")[n - 1:n - 1 + 4000]   # lags 0..3999
        lag = int(c.argmax())
    y = y[lag:lag + n]
    y = np.pad(y, (0, n - len(y)))
    peak = np.abs(y).max()
    if peak > 0.98:
        y *= 0.98 / peak
    dst.parent.mkdir(parents=True, exist_ok=True)
    wf.write(dst, RATE, np.round(y * 32767).astype(np.int16))
    return lag


def main(only=""):
    n = 0
    for s in SETS:
        for game in sorted((GAME / s).glob("*")):
            if game.suffix.lower() != ".wav" or only.lower() not in game.name.lower():
                continue
            rel = game.relative_to(GAME)
            src = BUILD / "backup_original" / rel
            src = src if src.exists() else game
            r, x = wf.read(src)
            # These two original effects already have the output format but still need the filters.
            original_fx = s == "Waves" and game.name.lower() in ("mhuman.wav", "select.wav")
            if r >= RATE and x.dtype == np.int16 and not original_fx:
                continue   # already CD quality
            lag = remaster(src, BUILD / rel)
            n += 1
            print(f"{rel}  {r} Hz {x.dtype} -> 44100 Hz int16  (realigned {lag} samples)")
    print(f"{n} sounds -> {BUILD}/{{{','.join(SETS)}}}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "")
