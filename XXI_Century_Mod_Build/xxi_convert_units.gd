extends SceneTree

## Audit phase 3 unit-pack converter, the Godot half (driven by xxi_convert_units.py through qa/godot_bg.py; windowed,
## because the pages must go through the compressor route the game uses). Reads a source unit pack, writes the files
## of the converted one and a report; the record and manifest rewrite is the Python half's.
##   --src=<pack dir>   the source pack (its models/ folder), read only
##   --out=<pack dir>   where the converted pack's files go (must be empty or new)
##   --light=1          also make the `light` kind (LOD1, <= 8,000 triangles) of a record that has light meshes; default
##                      off: the 8,000-triangle body was measured at the mission camera (about 160 px per metre, where
##                      the loader's own switch keeps the light meshes on) and shows large shards, so the shipped
##                      records carry the capped full body only (LOD0, <= 20,000 triangles) and no light mesh
##   --report=<file>    JSON: per record folder {pages: {map: dds file}, stand_in_file, full/light/shadow triangles, ...}
## The file's `meshes_sha256` is the glTF's sha256 (the Python half writes it into the record as xxi_stand_in_meshes_sha256,
## which the loader checks), so a body file belongs to its record. `full_spanning` counts the capped triangles that cover
## more than one texture island (HdModels.Welded.spanning).
## Per record: each map -> HdModels.page_image at the unit limit -> DDS (one conversion per distinct (PNG sha256, map,
## limit)); the glTF -> HdModels.capped_body (one per distinct glTF sha256 and kinds) -> one stand-in file of the `full`,
## `light` and `shadow` kinds, parts in sorted order, so the same input gives the same bytes. Every output is read
## back with the loader's own readers and measured against the budgets (CLAUDE.md section 2: LOD0 <= 20,000, LOD1 <=
## 8,000 triangles, pages <= 2048); a miss prints `xxi_convert FAIL` and the run ends non-zero.
const UNIT_TEXTURE_LIMIT: int = 2048

var _args: PackedStringArray = OS.get_cmdline_user_args()
var _fails: int = 0


func _arg(name: String) -> String:
	for arg: String in _args:
		if arg.begins_with("--" + name + "="):
			return arg.substr(name.length() + 3)
	return ""


func _initialize() -> void:
	_run.call_deferred()


func _fail(what: String) -> void:
	_fails += 1
	print("xxi_convert FAIL %s" % what)


func _run() -> void:
	await process_frame
	var src: String = _arg("src").path_join("models")
	var out: String = _arg("out").path_join("models")
	var report_path: String = _arg("report")
	if src == "models" or out == "models" or report_path.is_empty():
		_fail("needs --src= --out= --report=")
		quit(2)
		return
	var folders: PackedStringArray = DirAccess.get_directories_at(src)
	folders.sort()
	var report: Dictionary = {}
	var pages: Dictionary = {}
	var bodies: Dictionary = {}
	var started: int = Time.get_ticks_msec()
	for folder: String in folders:
		if not FileAccess.file_exists(src.path_join(folder).path_join("model.json")):
			continue
		report[folder] = _record(src, out, folder, pages, bodies)
	var file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, " ", false) + "\n")
	file.close()
	print("xxi_convert records %d, %d distinct pages, %d distinct bodies, %d ms" % [report.size(), pages.size(),
		bodies.size(), Time.get_ticks_msec() - started])
	print("xxi_convert done, %d failures" % _fails)
	quit(1 if _fails > 0 else 0)


func _record(src: String, out: String, folder: String, pages: Dictionary, bodies: Dictionary) -> Dictionary:
	var at: String = src.path_join(folder)
	var to: String = out.path_join(folder)
	var _made: Error = DirAccess.make_dir_recursive_absolute(to)
	var record: Dictionary = DictRead.as_dict(JSON.parse_string(FileAccess.get_file_as_string(at.path_join("model.json"))))
	var answer: Dictionary = {"model": record.get("model", "")}
	if DictRead.as_string(record.get("schema", "")) != HdModels.SCHEMA:
		_fail("%s: schema %s is not %s (skinned records are not converted)" % [folder, record.get("schema", ""),
			HdModels.SCHEMA])
		return answer
	if not record.has("meshes") or typeof(record.get("textures")) != TYPE_DICTIONARY:
		_fail("%s: no meshes or textures to convert (already converted?)" % folder)
		return answer
	var limit: int = mini(UNIT_TEXTURE_LIMIT,
		int(DictRead.as_float(record.get("max_texture_size", float(HdModels.DEFAULT_MAX_TEXTURE)))))
	answer["max_texture_size"] = limit
	var maps: Dictionary = DictRead.as_dict(record["textures"])
	var dds_names: Dictionary = {}
	var sources: Dictionary = {}
	for key: String in maps:
		var png: String = at.path_join(DictRead.as_string(maps[key]))
		var png_sha: String = FileAccess.get_sha256(png)
		var dds_name: String = DictRead.as_string(maps[key]).get_basename() + ".dds"
		var address: String = "%s|%s|%d" % [png_sha, key, limit]
		var bytes: PackedByteArray
		if pages.has(address):
			bytes = pages[address]
		else:
			var page: Image = HdModels.page_image(png, limit, key)
			if page == null or not page.is_compressed() or not page.has_mipmaps():
				_fail("%s: %s page did not come out block-compressed with mipmaps" % [folder, key])
				continue
			var tmp: String = to.path_join(dds_name)
			var saved: Error = page.save_dds(tmp)
			if saved != OK:
				_fail("%s: %s save_dds error %d" % [folder, key, saved])
				continue
			bytes = FileAccess.get_file_as_bytes(tmp)
			pages[address] = bytes
			print("xxi_convert page %s %s %dx%d %d bytes" % [folder, key, page.get_width(), page.get_height(), bytes.size()])
		var written: FileAccess = FileAccess.open(to.path_join(dds_name), FileAccess.WRITE)
		var _stored: bool = written.store_buffer(bytes)
		written.close()
		dds_names[key] = dds_name
		sources[key] = png_sha
		var check: Array[String] = _check_page(to.path_join(dds_name), limit, key)
		for fault: String in check:
			_fail("%s: %s" % [folder, fault])
	answer["pages"] = dds_names
	answer["png_sha256"] = sources
	_body(at, to, folder, record, bodies, answer)
	return answer


## The record's capped body, written as <model>_body.bin.
func _body(at: String, to: String, folder: String, record: Dictionary, bodies: Dictionary, answer: Dictionary) -> void:
	var mesh_path: String = at.path_join(DictRead.as_string(record["meshes"]))
	var light: bool = _arg("light") == "1" and is_same(record.get(HdModels.LIGHT_FIELD, false), true)
	var shadow: bool = is_same(record.get(HdModels.STAND_IN_FIELD, false), true)
	var hidden: PackedStringArray = PackedStringArray()
	for name: Variant in DictRead.as_array(record.get("hidden", [])):
		hidden.append(DictRead.as_string(name))
	var glb_sha: String = FileAccess.get_sha256(mesh_path)
	var address: String = "%s|%s|%s|%s" % [glb_sha, light, shadow, ",".join(hidden)]
	var file_name: String = "%s_body.bin" % DictRead.as_string(record["model"]).to_lower()
	answer["glb_sha256"] = glb_sha
	answer["stand_in_file"] = file_name
	var made: Dictionary
	if bodies.has(address):
		made = bodies[address]
		print("xxi_convert body %s same as an earlier record's" % folder)
	else:
		var problems: PackedStringArray = PackedStringArray()
		var meshes: Dictionary[String, Mesh] = HdModels._read_meshes(mesh_path, problems)
		for name: String in hidden:
			if meshes.has(name):
				meshes[name] = null
		if not problems.is_empty():
			_fail("%s: %s" % [folder, "; ".join(problems)])
			return
		var started: int = Time.get_ticks_msec()
		made = HdModels.capped_body(meshes, light, shadow)
		var faults: PackedStringArray = made["problems"]
		if not faults.is_empty():
			_fail("%s: %s" % [folder, "; ".join(faults)])
			return
		made["source_triangles"] = _source_triangles(meshes)
		bodies[address] = made
		print("xxi_convert body %s %d -> full %d, light %d, shadow %d triangles, %d spanning islands (errors %.5f / %.5f, cells %.4f / %.4f), %d ms" % [folder,
			made["source_triangles"], made["full_triangles"], made["light_triangles"], made["shadow_triangles"], made["full_spanning"],
			made["full_error"], made["light_error"], made["full_cell"], made["light_cell"], Time.get_ticks_msec() - started])
	var kinds: Dictionary = _sorted(DictRead.as_dict(made["made"]))
	var bytes: PackedByteArray = HdModels.stand_in_bytes(kinds, glb_sha)
	var written: FileAccess = FileAccess.open(to.path_join(file_name), FileAccess.WRITE)
	var _stored: bool = written.store_buffer(bytes)
	written.close()
	answer["source_triangles"] = made["source_triangles"]
	answer["full_triangles"] = made["full_triangles"]
	answer["light_triangles"] = made["light_triangles"]
	answer["shadow_triangles"] = made["shadow_triangles"]
	answer["full_spanning"] = made["full_spanning"]
	_check_body(to.path_join(file_name), folder, light, shadow, answer)


func _source_triangles(meshes: Dictionary[String, Mesh]) -> int:
	var count: int = 0
	for name: String in meshes:
		var mesh: ArrayMesh = meshes[name] as ArrayMesh
		if mesh != null:
			count += HdModels.triangles_of(mesh)
	return count


## Kind -> part -> arrays with every level in sorted key order: the file's bytes do not depend on read order.
func _sorted(kinds: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var order: Array = kinds.keys()
	order.sort()
	for kind: Variant in order:
		var set: Dictionary = DictRead.as_dict(kinds[kind])
		var names: Array = set.keys()
		names.sort()
		var sorted: Dictionary = {}
		for name: Variant in names:
			sorted[name] = set[name]
		out[kind] = sorted
	return out


## A DDS written here, read by the loader's own reader: block-compressed, mipmapped, within *limit*.
func _check_page(path: String, limit: int, key: String) -> Array[String]:
	var faults: Array[String] = []
	var problems: PackedStringArray = PackedStringArray()
	var summary: PackedStringArray = PackedStringArray()
	var texture: ImageTexture = HdModels._read_dds(path, limit, key, problems, summary)
	if texture == null or not problems.is_empty():
		faults.append("%s does not read back: %s" % [path.get_file(), "; ".join(problems)])
	elif maxi(texture.get_width(), texture.get_height()) > UNIT_TEXTURE_LIMIT:
		faults.append("%s is %dx%d, over %d" % [path.get_file(), texture.get_width(), texture.get_height(),
			UNIT_TEXTURE_LIMIT])
	return faults


## The written stand-in file, read back and counted on its own: LOD0 <= 20,000, LOD1 <= 8,000 (parts without a light
## mesh drawn at their full count), kinds as the record asks.
func _check_body(path: String, folder: String, light: bool, shadow: bool, answer: Dictionary) -> void:
	var problems: PackedStringArray = PackedStringArray()
	var data: Dictionary = HdModels._stand_in_file_data(path, problems, HdModels.Share.new())
	if data.is_empty():
		_fail("%s: the stand-in file does not read back: %s" % [folder, "; ".join(problems)])
		return
	if DictRead.as_string(data["meshes_sha256"]) != DictRead.as_string(answer["glb_sha256"]):
		_fail("%s: the file's meshes_sha256 is not the glTF's" % folder)
	var kinds: Dictionary = DictRead.as_dict(data["kinds"])
	var full: Dictionary = DictRead.as_dict(kinds.get("full", {}))
	var small: Dictionary = DictRead.as_dict(kinds.get("light", {}))
	var full_count: int = 0
	var small_count: int = 0
	for name: Variant in full:
		var mesh: ArrayMesh = full[name]
		var count: int = HdModels.triangles_of(mesh)
		full_count += count
		var lesser: ArrayMesh = small.get(name)
		small_count += HdModels.triangles_of(lesser) if lesser != null else count
	if full_count > HdModels.BODY_TRIANGLES or full_count <= 0:
		_fail("%s: full body %d triangles, budget %d" % [folder, full_count, HdModels.BODY_TRIANGLES])
	if light and small_count > HdModels.LIGHT_TRIANGLES:
		_fail("%s: light body %d triangles, budget %d" % [folder, small_count, HdModels.LIGHT_TRIANGLES])
	if light != kinds.has("light") or shadow != kinds.has("shadow"):
		_fail("%s: kinds %s do not match the record (light %s, shadow %s)" % [folder, kinds.keys(), light, shadow])
	if full_count != DictRead.as_int(answer["full_triangles"]) \
			or (light and small_count != DictRead.as_int(answer["light_triangles"])):
		_fail("%s: read back %d / %d triangles, made %d / %d" % [folder, full_count, small_count,
			DictRead.as_int(answer["full_triangles"]), DictRead.as_int(answer["light_triangles"])])
	answer["read_full_triangles"] = full_count
	answer["read_light_triangles"] = small_count
