"""xxi_convert_units.py --src DIR --out DIR   (audit phase 3; the pack builder calls it as an external convert stage)

Turns a read-only source unit pack (hd_manifest.json + models/<record>/{model.json, *.glb, *.png}) into the shipping
one:
  * every page converted by HdModels.page_image at the unit limit (2048) and saved as DDS (BC compressed, mipmaps)
  * one stand-in file per record (schema xxi.stand_ins/2) holding the capped body: `full` <= 20,000 triangles,
    `shadow`, and with --light also `light` <= 8,000 (off by default: at the mission camera the 8,000-triangle body
    shows large shards, so a shipped record has the capped full body only and no "xxi_light_meshes"); the uncapped glTF is not copied, so its geometry is never uploaded
  * model.json rewritten: max_texture_size 2048, DDS names, xxi_stand_in_file, xxi_stand_in_meshes_sha256 (the source
    glTF's sha256, also in the file's meshes_sha256: the loader refuses a body file under another record), triangles,
    no "meshes"; every other field (xxi_units, xxi_paint, hidden, ...) preserved in order.  A record folder holding a
    file the converter does not ship (a light/skin json, a second glTF) or a record naming one is refused by name
  * hd_manifest.json regenerated: each DDS entry names its PNG's sha256, every sha256 is of the file written
  * no PNG is copied; the source is only read
The Godot half (xxi_convert_units.gd, run through qa/godot_bg.py, windowed) makes the pages and the bodies and measures
them against the budgets after reading them back with the loader's own readers; this half then checks the whole output
again (sizes from the DDS headers, manifest, no PNG, triangle counts measured from the written .bin files by the pack
builder's read_stand_in, not taken from the Godot report) and exits non-zero on any miss.  The same input gives the same
output bytes: `--compare A B` proves two outputs identical.

  python xxi_convert_units.py --src SRC --out OUT [--light]
  python xxi_convert_units.py --inputs-json FILE --out DIR      (pack builder entry: FILE = {relative path: path of a read-only copy})
  python xxi_convert_units.py --compare OUT_A OUT_B

Builder entry: the source layout is rebuilt from the mapping (every copy must sit at <one root>/<relative path>; a path that
escapes, or a copy that is not there, is refused by name).  The converter's report and log live only in a private working
folder (the builder's current directory in this mode, a temporary folder removed afterwards in --src mode); nothing is
written outside --out and that folder, on success or failure.  --light is not available in the builder mode.
"""
import argparse
import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile

H = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, H)
import xxi_build_packs as builder   # read_stand_in: the self-check measures the written files itself (module has no side effects on import)
R = os.path.dirname(H)
GODOT_PROJECT = os.path.join(R, 'IncubationRemake-master', 'godot')
BG = os.path.join(H, 'qa', 'godot_bg.py')
SCRIPT = os.path.join(H, 'xxi_convert_units.gd')
UNIT_TEXTURE_LIMIT = 2048
BODY_TRIANGLES = 20000
LIGHT_TRIANGLES = 8000
NOTE = ' + phase 3 (xxi_convert_units.py): %s'


def sha(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def fwd(path):
    return os.path.abspath(path).replace('\\', '/')


def write_json(path, document):
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(json.dumps(document, indent=1, ensure_ascii=False) + '\n')


def dds_size(path):
    """(width, height, has_mipmaps) from the DDS header."""
    with open(path, 'rb') as f:
        head = f.read(128)
    if head[:4] != b'DDS ':
        raise ValueError('%s is not a DDS file' % path)
    height, width = struct.unpack_from('<II', head, 12)
    mips = struct.unpack_from('<I', head, 28)[0]
    return width, height, mips > 1


def source_files(src):
    """Every record folder -> its files; refuses what the converter does not know (nothing is dropped silently)."""
    models = os.path.join(src, 'models')
    if not os.path.isfile(os.path.join(src, 'hd_manifest.json')) or not os.path.isdir(models):
        sys.exit('xxi_convert_units: %s is not a unit pack (hd_manifest.json and models/ expected)' % src)
    out = {}
    for folder in sorted(os.listdir(models)):
        at = os.path.join(models, folder)
        if not os.path.isdir(at):
            sys.exit('xxi_convert_units: models/%s is not a record folder' % folder)
        files = sorted(os.listdir(at))
        for f in files:
            if os.path.splitext(f)[1].lower() not in ('.json', '.png', '.glb'):
                sys.exit('xxi_convert_units: models/%s/%s is a file kind the converter does not know' % (folder, f))
        out[folder] = files
    return out


def nested(a, b):
    """True when one folder contains the other; folders on different drives contain nothing of each other."""
    try:
        common = os.path.normcase(os.path.commonpath([a, b]))
    except ValueError:
        return False
    return common in (os.path.normcase(a), os.path.normcase(b))


def unshipped(folder, files, record):
    """Problems of one source record folder: what the converter does not ship or understand, by name (nothing is dropped silently)."""
    bad = []
    if 'meshes' not in record or not isinstance(record.get('meshes'), str):
        bad.append('%s: the record names no meshes file (already converted?)' % folder)
    if not isinstance(record.get('textures'), dict) or not all(isinstance(v, str) for v in record['textures'].values()):
        bad.append('%s: textures is not a {map: file} table (shared pages are not converted)' % folder)
    for key in ('skin', 'xxi_stand_in_file', 'xxi_stand_in_meshes_sha256'):
        if key in record:
            bad.append('%s: the record has %s, which the converter neither ships nor makes' % (folder, key))
    if not isinstance(record.get('xxi_light_meshes', False), bool):
        bad.append('%s: xxi_light_meshes names a file (%r), which the converter does not ship' % (folder, record['xxi_light_meshes']))
    if not bad:
        known = {'model.json', record['meshes']} | set(record['textures'].values())
        for f in files:
            if f not in known:
                bad.append('%s/%s is a file the record does not name and the converter does not ship' % (folder, f))
    return bad


def run_godot(src, out, report, light):
    cmd = [sys.executable, BG, '--path', fwd(GODOT_PROJECT), '--resolution', '640x480', '--script', fwd(SCRIPT), '--',
           '--src=' + fwd(src), '--out=' + fwd(out), '--report=' + fwd(report), '--light=%d' % (1 if light else 0)]
    log = report + '.log'
    with open(log, 'w', encoding='utf-8') as f:
        code = subprocess.call(cmd, stdout=f, stderr=subprocess.STDOUT)
    text = open(log, encoding='utf-8', errors='replace').read()
    lines = [l for l in text.splitlines() if l.startswith('xxi_convert')]
    print('\n'.join(lines))
    bad = [l for l in text.splitlines() if l.startswith('SCRIPT ERROR') or l.startswith('ERROR')]
    if code != 0 or 'xxi_convert done, 0 failures' not in text or bad:
        fails = [l for l in lines if l.startswith('xxi_convert FAIL')]
        sys.exit('xxi_convert_units: the Godot half failed (exit %d)\n%s' % (code, '\n'.join((fails + bad)[:8])))
    os.remove(log)


def source_from_mapping(mapping_file):
    """Root folder of the read-only copies named by the builder's {in} JSON; every entry must be <root>/<relative path>."""
    mapping = json.load(open(mapping_file, encoding='utf-8'))
    if not isinstance(mapping, dict) or not mapping:
        sys.exit('xxi_convert_units: %s is not a non-empty {relative path: file} mapping' % mapping_file)
    root = None
    for rel, path in sorted(mapping.items()):
        parts = rel.split('/')
        if (not isinstance(path, str) or rel.startswith('/') or '\\' in rel or ':' in rel
                or any(p in ('', '.', '..') for p in parts)):
            sys.exit('xxi_convert_units: input path %r is not a safe relative path' % rel)
        full = os.path.abspath(path)
        if not os.path.isfile(full):
            sys.exit('xxi_convert_units: input copy of %s is missing (%s)' % (rel, path))
        r = os.path.abspath(os.path.join(full, *['..'] * len(parts)))
        if os.path.normcase(os.path.join(r, *parts)) != os.path.normcase(full):
            sys.exit('xxi_convert_units: input %s is not at <root>/%s (%s)' % (rel, rel, path))
        if root is None:
            root = r
        elif os.path.normcase(root) != os.path.normcase(r):
            sys.exit('xxi_convert_units: input %s sits under another root than the others (%s vs %s)' % (rel, r, root))
    return root


def convert(src, out, light=False, work=None):
    """Converts the pack at *src* into the empty folder *out*.  The Godot report and log live in *work* (the builder's
    private folder) or, without one, in a temporary folder removed afterwards: nothing is left outside *out*."""
    src, out = os.path.abspath(src), os.path.abspath(out)
    if os.path.exists(out) and os.listdir(out):
        sys.exit('xxi_convert_units: --out %s is not empty' % out)
    if nested(src, out):
        sys.exit('xxi_convert_units: --src and --out must not contain one another')
    own = work is None
    work = tempfile.mkdtemp(prefix='xxi_convert_') if own else os.path.abspath(work)
    try:
        return convert_in(src, out, light, work)
    finally:
        if own:
            shutil.rmtree(work, ignore_errors=True)
        elif os.path.isfile(os.path.join(work, 'convert_report.json')):
            os.remove(os.path.join(work, 'convert_report.json'))


def convert_in(src, out, light, work):
    records = source_files(src)
    manifest = json.load(open(os.path.join(src, 'hd_manifest.json'), encoding='utf-8'))
    old = {e['path']: e for e in manifest['files']}
    refused = []
    for folder in sorted(records):
        rec = json.load(open(os.path.join(src, 'models', folder, 'model.json'), encoding='utf-8'), object_pairs_hook=dict)
        refused += unshipped(folder, records[folder], rec)
    if refused:
        sys.exit('xxi_convert_units: ' + '; '.join(refused))
    os.makedirs(out, exist_ok=True)
    report_path = os.path.join(work, 'convert_report.json')
    run_godot(src, out, report_path, light)
    report = json.load(open(report_path, encoding='utf-8'))
    files = []
    problems = []
    totals = {}
    for folder in sorted(records):
        rec_src = os.path.join(src, 'models', folder, 'model.json')
        record = json.load(open(rec_src, encoding='utf-8'), object_pairs_hook=dict)
        got = report.get(folder)
        if not got or 'stand_in_file' not in got or len(got.get('pages', {})) != len(record['textures']):
            problems.append('%s: the Godot half produced nothing usable' % folder)
            continue
        glb_sha = sha(os.path.join(src, 'models', folder, record['meshes']))
        if got['glb_sha256'] != glb_sha:
            problems.append('%s: the Godot half read another glTF than %s (sha256 differs)' % (folder, record['meshes']))
            continue
        at = os.path.join(out, 'models', folder)
        new = dict(record)
        new.pop('meshes', None)
        if not light:
            new.pop('xxi_light_meshes', None)
        new['textures'] = {key: got['pages'][key] for key in record['textures']}
        new['max_texture_size'] = got['max_texture_size']
        new['triangles'] = got['full_triangles']
        new['xxi_stand_in_file'] = got['stand_in_file']
        new['xxi_stand_in_meshes_sha256'] = glb_sha
        new['source'] = record['source'] + NOTE % (
            'pages DDS at %d, capped body %d -> %d triangles (light %d) in %s, glTF %s not shipped' % (
                got['max_texture_size'], got['source_triangles'], got['full_triangles'], got['light_triangles'],
                got['stand_in_file'], record['meshes']))
        write_json(os.path.join(at, 'model.json'), new)
        rel = 'models/%s/' % folder
        mesh_entry = old.get(rel + record['meshes'])
        files.append({'path': rel + 'model.json', 'layer': 'models',
                      'source': old.get(rel + 'model.json', {}).get('source', 'model record') + NOTE % 'record rewritten',
                      'sha256': sha(os.path.join(at, 'model.json'))})
        for key, dds in sorted(got['pages'].items()):
            png = record['textures'][key]
            entry = old.get(rel + png, {})
            files.append({'path': rel + dds, 'layer': 'models',
                          'source': entry.get('source', png) + NOTE % ('DDS page of %s (png sha256 %s), %d max' % (
                              png, got['png_sha256'][key], got['max_texture_size'])),
                          'sha256': sha(os.path.join(at, dds))})
        files.append({'path': rel + got['stand_in_file'], 'layer': 'models',
                      'source': (mesh_entry or {}).get('source', record['meshes']) + NOTE % (
                          'capped body of %s (glb sha256 %s): full %d, light %d, shadow %d triangles' % (
                              record['meshes'], got['glb_sha256'], got['full_triangles'], got['light_triangles'],
                              got['shadow_triangles'])),
                      'sha256': sha(os.path.join(at, got['stand_in_file']))})
        totals[folder] = got
    if problems:
        sys.exit('xxi_convert_units: ' + '; '.join(problems))
    out_manifest = {k: v for k, v in manifest.items() if k != 'files'}
    out_manifest['files'] = sorted(files, key=lambda e: e['path'])
    write_json(os.path.join(out, 'hd_manifest.json'), out_manifest)
    self_check(out, totals)
    return totals


def stand_in_meshes_sha(path):
    """The meshes_sha256 stored in a stand-in file, decoded with the pack builder's reader (None if it does not decode)."""
    try:
        data = open(path, 'rb').read(builder.STAND_IN_MAX_BYTES + 64)
        d = builder._zstd().ZstdDecompressor()
        doc = builder.decode_variant(d.decompress(data[12:], struct.unpack_from('<I', data, 8)[0] + 1))
        return doc.get('meshes_sha256')
    except Exception:
        return None


def self_check(out, totals):
    """The output against the budgets and against itself; any miss ends the run."""
    bad = []
    measured = {}
    on_disk = set()
    for root, _, names in os.walk(out):
        for n in names:
            rel = os.path.relpath(os.path.join(root, n), out).replace('\\', '/')
            on_disk.add(rel)
            if n.lower().endswith(('.png', '.glb')):
                bad.append('%s must not be in the converted pack' % rel)
    manifest = json.load(open(os.path.join(out, 'hd_manifest.json'), encoding='utf-8'))
    listed = {e['path']: e for e in manifest['files']}
    if set(listed) != on_disk - {'hd_manifest.json'}:
        bad.append('manifest and files differ: %s' % sorted(set(listed) ^ (on_disk - {'hd_manifest.json'}))[:5])
    for rel, e in listed.items():
        if sha(os.path.join(out, rel)) != e['sha256']:
            bad.append('%s: manifest sha256 is wrong' % rel)
    for folder, got in sorted(totals.items()):
        record = json.load(open(os.path.join(out, 'models', folder, 'model.json'), encoding='utf-8'))
        if record.get('max_texture_size') != UNIT_TEXTURE_LIMIT:
            bad.append('%s: max_texture_size %s' % (folder, record.get('max_texture_size')))
        if 'meshes' in record or not record.get('xxi_stand_in_file'):
            bad.append('%s: the record still names meshes or has no stand-in file' % folder)
        for key, dds in record['textures'].items():
            w, h, mips = dds_size(os.path.join(out, 'models', folder, dds))
            if max(w, h) > UNIT_TEXTURE_LIMIT or not mips or not dds.endswith('.dds'):
                bad.append('%s: %s page %s is %dx%d, mipmaps %s' % (folder, key, dds, w, h, mips))
        # Triangles from the written .bin itself (index arrays of every part and surface), not from the Godot report.
        bin_path = os.path.join(out, 'models', folder, record.get('xxi_stand_in_file', ''))
        tris, schema, err = builder.read_stand_in(bin_path)
        if err:
            bad.append('%s: %s is unreadable: %s' % (folder, record.get('xxi_stand_in_file'), err))
        else:
            if schema != 'xxi.stand_ins/2' or 'full' not in tris:
                bad.append('%s: %s is schema %s with kinds %s, not a capped body' % (folder, record['xxi_stand_in_file'], schema, sorted(tris)))
            elif not 0 < tris['full'] <= BODY_TRIANGLES:
                bad.append('%s: full body %d triangles in %s' % (folder, tris['full'], record['xxi_stand_in_file']))
            if tris.get('light', 0) > LIGHT_TRIANGLES:
                bad.append('%s: light body %d triangles in %s' % (folder, tris['light'], record['xxi_stand_in_file']))
            if tris.get('full') != got['read_full_triangles'] or record.get('triangles') != tris.get('full'):
                bad.append('%s: the .bin holds %s full triangles, the Godot report %s, the record %s' % (
                    folder, tris.get('full'), got['read_full_triangles'], record.get('triangles')))
            measured[folder] = tris
        made_for = stand_in_meshes_sha(bin_path)
        if not made_for or made_for != record.get('xxi_stand_in_meshes_sha256'):
            bad.append('%s: the file names glTF %s, the record %s' % (folder, made_for, record.get('xxi_stand_in_meshes_sha256')))
    if bad:
        sys.exit('xxi_convert_units: self-check failed:\n  ' + '\n  '.join(bad))
    print('xxi_convert_units: self-check OK, %d records, %d files, max full %d, max light %d triangles (measured from the .bin files)' % (
        len(totals), len(listed) + 1, max(t['full'] for t in measured.values()), max(t.get('light', 0) for t in measured.values())))


def compare(a, b):
    def tree(root):
        return {os.path.relpath(os.path.join(r, f), root).replace('\\', '/'): sha(os.path.join(r, f))
                for r, _, fs in os.walk(root) for f in fs}
    ta, tb = tree(a), tree(b)
    differ = sorted(k for k in set(ta) | set(tb) if ta.get(k) != tb.get(k))
    print('xxi_convert_units --compare: %d files in %s, %d in %s, %d differ%s' % (
        len(ta), a, len(tb), b, len(differ), (': ' + ', '.join(differ[:10])) if differ else ''))
    return not differ


def check_mapping():
    """Runnable check of the builder entry's path handling (no Godot): python xxi_convert_units.py --check"""
    import tempfile
    with tempfile.TemporaryDirectory() as td:
        def mk(rel, at=None):
            f = os.path.join(at or td, 'in', *rel.split('/'))
            os.makedirs(os.path.dirname(f), exist_ok=True)
            open(f, 'w').write('x')
            return f
        def refused(mapping):
            mf = os.path.join(td, 'm.json')
            write_json(mf, mapping)
            try:
                source_from_mapping(mf)
            except SystemExit as e:
                return bool(str(e))
            return False
        good = {'hd_manifest.json': mk('hd_manifest.json'), 'models/A/model.json': mk('models/A/model.json')}
        mf = os.path.join(td, 'm.json')
        write_json(mf, good)
        assert os.path.normcase(source_from_mapping(mf)) == os.path.normcase(os.path.join(td, 'in')), 'root'
        assert refused({'../x': mk('x')}), 'escape'
        assert refused({'models/../x': mk('x')}), 'dotdot'
        assert refused({'a/b.json': mk('c/b.json')}), 'copy not at its relative path'
        assert refused(dict(good, **{'z.json': mk('z.json', os.path.join(td, 'other'))})), 'two roots'
        assert refused({'q.json': os.path.join(td, 'in', 'missing.json')}), 'missing copy'
    # Record folders: what the converter does not ship is refused by name; nested/other-drive folders.
    rec = {'meshes': 'a.glb', 'textures': {'albedo': 'a.png'}}
    assert not unshipped('F', ['a.glb', 'a.png', 'model.json'], rec), 'good record'
    assert any('light.json' in b for b in unshipped('F', ['a.glb', 'a.png', 'model.json', 'light.json'], rec)), 'stray file'
    assert any('xxi_light_meshes' in b for b in unshipped('F', [], dict(rec, xxi_light_meshes='l.json'))), 'light file'
    assert any('skin' in b for b in unshipped('F', [], dict(rec, skin='s.json'))), 'skin'
    assert any('no meshes' in b for b in unshipped('F', [], {'textures': {}})), 'no meshes (no KeyError)'
    assert nested('C:/a', 'C:/a/b') and nested('C:/a/b', 'C:/a') and not nested('C:/a', 'C:/b'), 'nested'
    assert not nested('C:/a', 'D:/a'), 'other drive'
    print('xxi_convert_units --check: ok (6 path cases, 7 record/nesting cases)')


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--src')
    ap.add_argument('--inputs-json', help='pack builder entry: JSON {relative path: path of a read-only copy}')
    ap.add_argument('--out')
    ap.add_argument('--light', action='store_true', help='also make the light kind (<= 8,000 triangles)')
    ap.add_argument('--check', action='store_true', help='run the builder-entry path checks (no Godot)')
    ap.add_argument('--compare', nargs=2, metavar=('A', 'B'))
    args = ap.parse_args()
    if args.check:
        check_mapping()
        return
    if args.compare:
        sys.exit(0 if compare(*args.compare) else 1)
    if args.inputs_json:
        if args.src or args.light or not args.out:
            ap.error('--inputs-json needs --out and excludes --src and --light')
        work = os.path.join(os.getcwd(), 'xxi_convert_work')
        os.makedirs(work, exist_ok=True)
        convert(source_from_mapping(args.inputs_json), args.out, False, work)
        return
    if not args.src or not args.out:
        ap.error('--src and --out are required (or --inputs-json and --out)')
    convert(args.src, args.out, args.light)


if __name__ == '__main__':
    main()
