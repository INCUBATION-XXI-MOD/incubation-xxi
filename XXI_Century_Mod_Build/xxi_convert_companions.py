#!/usr/bin/env python3
"""xxi_convert_companions.py - builder convert stage: text files of a scenery pack that must follow a converted picture (audit phase 3c).

The world stage (xxi_convert_world.py) caps pictures at 1024 px. A shader that reads a picture at an ABSOLUTE mip level assumes the
picture's size: kit174_inst.gdshader looks the ground lightmap up with `textureLod(glm_tex, uv, glm_bias)`, glm_bias 5.0 being the level
of a 2048 px map. Halving the map moves every level one down, so the bias has to follow: `glm_bias + log2(textureSize / 2048)`, which is
exactly 5.0 for a 2048 map (unchanged pack) and 4.0 for the 1024 map, the same texel footprint either way.

Contract: each input must be named in EDITS (by its file name) and every edit text must occur exactly once in it; anything else is REFUSED
by name. An input already carrying the new text is refused too (the stage runs on the pack's own source, never twice).
Usage: --inputs-json IN.json --out DIR      or      --selftest
"""
import argparse
import json
import os
import sys
import tempfile
from pathlib import Path

GLM_OLD = "guv.w), glm_bias).rgb;"
GLM_NEW = "guv.w), glm_bias + log2(float(textureSize(glm_tex, 0).x) / 2048.0)).rgb;"
# file name -> [(old text, new text)]; every old text must occur exactly once
EDITS = {"kit174_inst.gdshader": [(GLM_OLD, GLM_NEW)]}


class Refuse(Exception):
    """An input this stage will not edit; the message names it."""


def edit_text(rel, text):
    name = rel.rsplit("/", 1)[-1]
    if name not in EDITS:
        raise Refuse(f"{rel}: no edit is defined for {name!r} (known: {sorted(EDITS)})")
    for old, new in EDITS[name]:
        n = text.count(old)
        if n != 1:
            if text.count(new) and n == 0:
                raise Refuse(f"{rel}: already carries the new text {new!r} (the stage edits the pack's own source only)")
            raise Refuse(f"{rel}: expected text {old!r} occurs {n} times, wanted exactly once")
        text = text.replace(old, new)
    return text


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


def run_stage(inputs_json, out):
    mapping = read_inputs(inputs_json)
    out = Path(out).resolve()
    for rel in sorted(mapping):
        dst = (out / rel).resolve()
        if out not in dst.parents:
            raise Refuse(f"output of {rel!r} would leave the output folder")
        raw = Path(mapping[rel]).read_bytes()
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError:
            raise Refuse(f"{rel}: not UTF-8 text")
        crlf = "\r\n" in text
        new = edit_text(rel, text.replace("\r\n", "\n") if crlf else text)
        if crlf:
            new = new.replace("\n", "\r\n")                # same line ends as the source
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(new.encode("utf-8"))
    print(f"xxi_convert_companions: {len(mapping)} text files edited")
    return 0


def selftest():
    n_ok = 0

    def check(name, cond):
        nonlocal n_ok
        if not cond:
            raise AssertionError("FAILED: " + name)
        n_ok += 1
        print("ok:", name)

    def refuses(fn, word):
        try:
            fn()
        except Refuse as e:
            return word in str(e)
        return False

    src_text = "a\nvec3 c = textureLod(glm_tex, vec2(x, guv.z * wpos.z + guv.w), glm_bias).rgb;\nb\n"
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        (td / "in").mkdir()
        (td / "in/s.gdshader").write_bytes(src_text.encode("utf-8"))
        (td / "in/c.gdshader").write_bytes(src_text.replace("\n", "\r\n").encode("utf-8"))
        (td / "in/other.gdshader").write_bytes(b"x\n")
        (td / "in/twice.gdshader").write_bytes((src_text + src_text).encode("utf-8"))

        def stage(files, name="m.json"):
            (td / name).write_bytes(json.dumps({rel: str(td / "in" / f) for rel, f in files.items()}).encode("utf-8"))
            return lambda: run_stage(td / name, td / "out")

        # the file name decides: copy the same text under the known name
        for f in ("s", "c", "twice"):
            (td / "in" / (f + ".k")).write_bytes((td / "in" / (f + ".gdshader")).read_bytes())
        stage({"_C_1/kit174_inst.gdshader": "s.k", "_C_2/kit174_inst.gdshader": "c.k"})()
        a = (td / "out/_C_1/kit174_inst.gdshader").read_bytes().decode()
        b = (td / "out/_C_2/kit174_inst.gdshader").read_bytes().decode()
        check("the lookup follows the map size (textureSize, 2048 reference), one occurrence edited", GLM_NEW in a and a.count("textureSize") == 1 and GLM_OLD not in a)
        check("the other lines stay byte for byte", a == src_text.replace(GLM_OLD, GLM_NEW))
        check("CRLF files keep CRLF", b == src_text.replace("\n", "\r\n").replace(GLM_OLD, GLM_NEW))
        check("an unknown file name is refused by name", refuses(stage({"_C_1/other.gdshader": "other.gdshader"}), "other.gdshader"))
        check("expected text missing is refused by name", refuses(stage({"_C_1/kit174_inst.gdshader": "other.gdshader"}), "kit174_inst.gdshader"))
        check("expected text twice is refused", refuses(stage({"_C_1/kit174_inst.gdshader": "twice.k"}), "2 times"))
        (td / "in/done.k").write_bytes(a.encode("utf-8"))
        check("an already edited input is refused", refuses(stage({"_C_1/kit174_inst.gdshader": "done.k"}), "already"))
        (td / "in/bin.k").write_bytes(b"\xff\xfe\x00")
        check("non-UTF-8 input is refused", refuses(stage({"_C_1/kit174_inst.gdshader": "bin.k"}), "UTF-8"))
        check("an escaping path is refused", refuses(stage({"../kit174_inst.gdshader": "s.k"}), "plain relative"))
    print(f"xxi_convert_companions selftest: {n_ok} checks passed")
    return 0


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--inputs-json")
    ap.add_argument("--out")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args(argv[1:])
    try:
        if a.selftest:
            return selftest()
        if not (a.inputs_json and a.out):
            ap.error("needs --inputs-json and --out")
        return run_stage(a.inputs_json, a.out)
    except Refuse as e:
        print(f"REFUSED: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
