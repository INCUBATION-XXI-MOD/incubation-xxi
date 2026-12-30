extends TestSuite

## Oracle boundary: specification-only. The launcher's HD gate ([method Launcher.hd_problems]) tests the pack's manifest and
## the files it lists, not a `textures/` folder (owner decision 2026-12-21, variant C: the pack ships no image or sound derived
## from the 1997 game, so its manifest lists nothing):
## * **The empty variant.** `"files": []` with `"variant": "no-1997-derived"` is accepted, with or without `textures/`; the same
##   list without that variant (or with another, or one that is not a string) is refused as before.
## * **Layers.** `"layers"` must be an Array (anything else is refused as an invalid manifest). Its names are not interpreted: layers
##   named with no file (what `godot_hd_sync.py` can write) need nothing, and a file whose layer sits in an unusual folder
##   (`art/ui/x.png`, layer `ui`) is judged by its own path only. A folder that is gone shows as its files missing.
## * **Listed files.** A missing or empty file is refused with the same count text as before, an invalid path with its own.
## * **No manifest.** A folder without `hd_manifest.json` is refused: with the old `textures/` text when it has neither, with
##   the manifest text when it has only the folder. A manifest that is there but not parsable or not an object gets the manifest text
##   even without `textures/`.
## * **The old full manifest** (six layers, one file each) still passes, and loses a file the same way.
## * **The direct start.** [method SliceMain.hd_refusal_for] (what `main.gd` asks for `--hd=DIR`) is the same check, joined: the
##   same text for the same pack, empty for no folder (the flags-off path reads nothing); `main.gd` is read as text to see that
##   `_ready` asks it (the manual boot with `--hd=<empty-variant tree>` is the cover for the run itself).
## * **ORIGINAL** never carries `--hd`, so none of this is read for it.
##
## Everything is written to a scratch folder under `user://` and removed again; nothing in the pack is touched.

const SCRATCH: String = "user://test_launcher_hd"
const LauncherScript: GDScript = preload("res://game/launcher.gd")


func run(h: TestHarness) -> void:
	h.begin("launcher_hd", TestHarness.ORACLE_SPEC)
	var root: String = ProjectSettings.globalize_path(SCRATCH)
	_wipe(root)
	var made: Error = DirAccess.make_dir_recursive_absolute(root)
	if not h.check("scratch_made", made == OK, "cannot make %s" % root):
		return
	_empty_variant(h, root)
	_listed_layers(h, root)
	_listed_files(h, root)
	_no_manifest(h, root)
	_full_manifest(h, root)
	_direct_start(h, root)
	var original: PackedStringArray = LauncherScript.call("mode_args", "original", "/h", "")
	h.equal("original_reads_no_hd", CacheLoader.hd_dir(original), "")
	_wipe(root)


func _empty_variant(h: TestHarness, root: String) -> void:
	var dir: String = _pack(root, "empty_variant", {
		"files": [], "layers": [], "variant": "no-1997-derived"})
	h.equal("empty_variant_accepted", _problems(dir), PackedStringArray())
	# The folder's own `textures/` does not matter either way.
	_make(dir + "/textures")
	h.equal("empty_variant_with_textures_folder", _problems(dir), PackedStringArray())
	# Layer-less manifest (the `layers` key is optional).
	var bare: String = _pack(root, "empty_variant_bare", {
		"files": [], "variant": "no-1997-derived"})
	h.equal("empty_variant_without_layers_key", _problems(bare), PackedStringArray())
	for bad: Variant in [null, "", "other", "No-1997-Derived", 1, true, ["no-1997-derived"]]:
		var manifest: Dictionary = {"files": []}
		if bad != null:
			manifest["variant"] = bad
		var refused: PackedStringArray = _problems(_pack(root, "no_variant", manifest))
		h.check("empty_list_refused_without_variant_%s" % str(bad),
			refused.size() == 1 and refused[0].contains("missing or invalid hd_manifest.json"),
			"\n".join(refused))
	# `files` of the wrong type is refused even with the variant.
	for wrong: Variant in [{}, "x", 3, null]:
		var typed: PackedStringArray = _problems(_pack(root, "wrong_type", {
			"files": wrong, "variant": "no-1997-derived"}))
		h.check("files_type_refused_%s" % str(wrong), typed.size() == 1
			and typed[0].contains("missing or invalid hd_manifest.json"), "\n".join(typed))


func _listed_layers(h: TestHarness, root: String) -> void:
	# Layers requested but with no file in them (godot_hd_sync.py can write that) need nothing.
	var requested: String = _pack(root, "layers_requested", {
		"files": [], "layers": ["textures", "ui", "audio"], "variant": "no-1997-derived"})
	h.equal("requested_layers_without_files_accepted", _problems(requested), PackedStringArray())
	# The layer name does not pick the folder: only the listed path counts.
	var odd: String = _pack(root, "layer_odd_folder", {
		"files": [{"path": "art/ui/x.png", "layer": "ui"}], "layers": ["ui"]})
	var odd_gone: PackedStringArray = _problems(odd)
	h.check("layer_name_does_not_pick_the_folder", odd_gone.size() == 1
		and odd_gone[0] == "HD files incomplete: 1 of 1 missing, empty or unreadable in %s" % odd, "\n".join(odd_gone))
	_put(odd + "/art/ui/x.png", "x")
	h.equal("layer_in_unusual_folder_accepted", _problems(odd), PackedStringArray())
	# A folder that is gone shows as its files missing (the count is the whole refusal).
	var nested: String = _pack(root, "layer_nested", {"files": [
		{"path": "textures/E/fx.png", "layer": "effects"},
		{"path": "art/plates/p.png", "layer": "plates"},
		{"path": "art/briefing/b.png", "layer": "briefing"}]})
	var nested_refused: PackedStringArray = _problems(nested)
	h.check("gone_folders_show_as_missing_files", nested_refused.size() == 1
		and nested_refused[0].contains("3 of 3 missing"), "\n".join(nested_refused))
	# Layer names are not interpreted at all (a `models` layer, a number, none).
	var unknown: String = _pack(root, "layer_unknown", {
		"files": [{"path": "models/m.glb", "layer": "models"}, {"path": "models/n.glb", "layer": 7},
			{"path": "models/o.glb"}],
		"layers": ["models", 7]})
	for rel: String in ["models/m.glb", "models/n.glb", "models/o.glb"]:
		_put(unknown + "/" + rel, "x")
	h.equal("unknown_layers_not_interpreted", _problems(unknown), PackedStringArray())
	var no_key: String = _pack(root, "layer_no_key", {"files": [{"path": "models/m.glb"}]})
	_put(no_key + "/models/m.glb", "x")
	h.equal("missing_layers_key_accepted", _problems(no_key), PackedStringArray())
	# `layers` that is not an Array is an invalid manifest, whatever else it holds.
	for wrong: Variant in ["textures", {}, 3, true, null]:
		for files: Array in [[], [{"path": "ui/u.png"}]]:
			var typed: PackedStringArray = _problems(_pack(root, "layers_type", {
				"files": files, "layers": wrong, "variant": "no-1997-derived"}))
			h.check("layers_type_refused_%s_%d" % [str(wrong), files.size()], typed.size() == 1
				and typed[0] == "HD files unusable: missing or invalid hd_manifest.json in %s" % (root + "/layers_type"),
				"\n".join(typed))


func _listed_files(h: TestHarness, root: String) -> void:
	var dir: String = _pack(root, "files", {
		"files": [{"path": "textures/T00/wall.png"}], "layers": ["textures"]})
	var absent: PackedStringArray = _problems(dir)
	h.check("missing_listed_file_refused", absent.size() == 1
		and absent[0].begins_with("HD files incomplete: 1 of 1 missing, empty or unreadable in "),
		"\n".join(absent))
	_put(dir + "/textures/T00/wall.png", "")
	var empty: PackedStringArray = _problems(dir)
	h.check("empty_listed_file_refused", empty.size() == 1
		and empty[0].contains("1 of 1 missing"), "\n".join(empty))
	_put(dir + "/textures/T00/wall.png", "png")
	h.equal("listed_file_present_accepted", _problems(dir), PackedStringArray())
	# The variant does not excuse a file the manifest lists.
	var both: String = _pack(root, "files_variant", {
		"files": [{"path": "textures/T00/gone.png"}], "layers": ["textures"],
		"variant": "no-1997-derived"})
	_make(both + "/textures")
	var gone: PackedStringArray = _problems(both)
	h.check("variant_does_not_excuse_missing_file", gone.size() == 1
		and gone[0].contains("1 of 1 missing"), "\n".join(gone))
	for bad: Variant in [{}, null, {"path": 1}, {"path": ""}, {"path": "  "}]:
		var invalid: PackedStringArray = _problems(_pack(root, "invalid_path", {
			"files": [bad]}))
		h.check("invalid_path_refused_%s" % str(bad), invalid.size() == 1
			and invalid[0].contains("invalid path in"), "\n".join(invalid))


func _no_manifest(h: TestHarness, root: String) -> void:
	var nothing: String = root + "/nothing"
	_make(nothing)
	var neither: PackedStringArray = _problems(nothing)
	h.check("no_manifest_no_textures_old_text", neither.size() == 1
		and neither[0] == "HD files not found: %s has no textures/ folder" % nothing,
		"\n".join(neither))
	var missing_dir: PackedStringArray = _problems(root + "/no_such_folder")
	h.check("missing_folder_refused", missing_dir.size() == 1
		and missing_dir[0].contains("has no textures/ folder"), "\n".join(missing_dir))
	var folder_only: String = root + "/folder_only"
	_make(folder_only + "/textures")
	var only: PackedStringArray = _problems(folder_only)
	h.check("no_manifest_with_textures_refused", only.size() == 1
		and only[0] == "HD files unusable: missing or invalid hd_manifest.json in %s" % folder_only,
		"\n".join(only))
	# A manifest that is there but broken or not an object, in a folder WITHOUT textures/, is the manifest's problem.
	var broken_bare: String = root + "/broken_bare"
	_make(broken_bare)
	for text: String in ["{ not json", "[]"]:
		_put(broken_bare + "/hd_manifest.json", text)
		var named: PackedStringArray = _problems(broken_bare)
		h.check("broken_manifest_without_textures_%s" % text, named.size() == 1
			and named[0] == "HD files unusable: missing or invalid hd_manifest.json in %s" % broken_bare,
			"\n".join(named))
	# A manifest that is not an object is the same refusal.
	var broken: String = root + "/broken"
	_make(broken + "/textures")
	for text: String in ["[]", "3", "\"x\""]:
		_put(broken + "/hd_manifest.json", text)
		h.check("non_object_manifest_refused_%s" % text, _problems(broken).size() == 1)


func _full_manifest(h: TestHarness, root: String) -> void:
	var rows: Array = []
	var layers: Array = ["audio", "briefing", "effects", "plates", "textures", "ui"]
	var paths: Array = ["audio/a.wav", "art/briefing/b.png", "textures/E/fx.png",
		"art/plates/p.png", "textures/T00/wall.png", "ui/u.png"]
	for i: int in range(layers.size()):
		rows.append({"path": paths[i], "layer": layers[i], "sha256": "0", "width": 4, "height": 4,
			"native": [1, 1]})
	var dir: String = _pack(root, "full", {"schema": "xxi.hd_overrides/1", "layers": layers,
		"excluded": ["anim"], "files": rows, "audio_skipped": []})
	for rel: Variant in paths:
		_put(dir + "/" + DictRead.as_string(rel), "x")
	h.equal("full_manifest_accepted", _problems(dir), PackedStringArray())
	# One file lost: the same count text as before.
	var _gone: Error = DirAccess.remove_absolute(dir + "/ui/u.png")
	var lost: PackedStringArray = _problems(dir)
	h.check("full_manifest_loses_a_file", lost.size() == 1
		and lost[0] == "HD files incomplete: 1 of 6 missing, empty or unreadable in %s" % dir,
		"\n".join(lost))


## [method SliceMain.hd_refusal_for]: the direct start's gate is the launcher's check, joined, and inert without a folder.
func _direct_start(h: TestHarness, root: String) -> void:
	h.equal("direct_no_folder_reads_nothing", SliceMain.hd_refusal_for(""), "")
	var variant: String = _pack(root, "direct_variant", {
		"files": [], "layers": [], "variant": "no-1997-derived"})
	h.equal("direct_empty_variant_accepted", SliceMain.hd_refusal_for(variant), "")
	# first_run.py makes an empty textures/ for the zip; it changes nothing.
	_make(variant + "/textures")
	h.equal("direct_empty_textures_folder_harmless", SliceMain.hd_refusal_for(variant), "")
	var absent: String = _pack(root, "direct_missing_file", {
		"files": [{"path": "textures/T00/wall.png", "layer": "textures"}], "layers": ["textures"]})
	h.equal("direct_same_text_as_launcher", SliceMain.hd_refusal_for(absent),
		"\n".join(_problems(absent)))
	h.check("direct_missing_file_refused", SliceMain.hd_refusal_for(absent).contains("1 of 1 missing"))
	var bare: String = root + "/direct_bare"
	_make(bare)
	h.equal("direct_no_manifest_refused", SliceMain.hd_refusal_for(bare),
		"HD files not found: %s has no textures/ folder" % bare)
	_make(bare + "/textures")
	h.equal("direct_manifest_missing_refused", SliceMain.hd_refusal_for(bare),
		"HD files unusable: missing or invalid hd_manifest.json in %s" % bare)
	h.check("direct_refusal_is_not_the_old_text", not SliceMain.hd_refusal_for(bare).contains("holds no textures"))
	# `_ready` really asks it: main.gd is read as text (an export without the .gd source skips this one).
	var source: String = FileAccess.get_file_as_string("res://game/main.gd")
	h.check("main_ready_calls_hd_refusal_for", source.is_empty() or (source.contains("hd_refusal_for(_hd_dir)")
		and source.contains("_fail(hd_refusal)") and not source.contains("holds no textures/ folder")))


func _problems(dir: String) -> PackedStringArray:
	return LauncherScript.call("hd_problems", dir)


## A pack folder *name* under *root* with *manifest* as its `hd_manifest.json`; returns the folder.
func _pack(root: String, name: String, manifest: Dictionary) -> String:
	var dir: String = root + "/" + name
	_wipe(dir)
	_make(dir)
	_put(dir + "/hd_manifest.json", JSON.stringify(manifest))
	return dir


func _make(dir: String) -> void:
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)


func _put(path: String, text: String) -> void:
	_make(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir + "/" + sub)
	for file: String in DirAccess.get_files_at(dir):
		var _removed: Error = DirAccess.remove_absolute(dir + "/" + file)
	var _gone: Error = DirAccess.remove_absolute(dir)
