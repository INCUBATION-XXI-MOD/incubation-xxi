"""AI-upscale temp_png/ (4x, same names/tree) for rebuild_assets.py.

Usage:  python upscale_ai.py [model]
  realesr-animevideov3 (default)  Real-ESRGAN ncnn-vulkan on the GPU      -> temp_png_upscaled/
  ultrasharp | ultrasharpv2       CPU via torch (see textures.py models)  -> temp_png_<model>/
        (realesrgan-x4plus fails with vkAllocateMemory -2 on the Radeon 760M iGPU)
Then:   python rebuild_assets.py <that folder> --native-size
"""
import subprocess
import sys
from pathlib import Path

from PIL import Image

BUILD = Path(__file__).resolve().parent
EXE = BUILD / "tools" / "realesrgan" / "realesrgan-ncnn-vulkan.exe"
SRC = BUILD / "temp_png"


def main():
    model = sys.argv[1] if len(sys.argv) > 1 else "realesr-animevideov3"
    torch_model = None
    if model in ("ultrasharp", "ultrasharpv2"):
        import textures
        torch_model, out_root = textures._upscaler(model), BUILD / f"temp_png_{model}"
    else:
        if not EXE.exists():
            sys.exit(f"missing {EXE}")
        out_root = BUILD / "temp_png_upscaled"
    pngs = sorted(SRC.rglob("*.png"))
    failed = []
    for n, src in enumerate(pngs, 1):
        dst = out_root / src.relative_to(SRC)
        dst.parent.mkdir(parents=True, exist_ok=True)
        if torch_model:
            if not dst.exists():  # resumable
                torch_model(Image.open(src).convert("RGB")).save(dst)
            ok = True
        else:
            # ponytail: one process per file (reloads the model each time); fine for ~100 files
            r = subprocess.run([str(EXE), "-i", str(src), "-o", str(dst), "-n", model, "-s", "4", "-f", "png"],
                               cwd=EXE.parent, capture_output=True, text=True)
            ok = r.returncode == 0 and dst.exists()
        print(f"[{n}/{len(pngs)}] {'ok  ' if ok else 'FAIL'} {src.relative_to(SRC)}", flush=True)
        if not ok:
            failed.append(src)
    print(f"{len(pngs) - len(failed)} upscaled into {out_root}, {len(failed)} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
