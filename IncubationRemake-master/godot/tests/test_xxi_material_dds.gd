extends TestSuite

## Synthetic pack. A mission names a PNG across components, but only its mipmapped DDS ships.
func run(h: TestHarness) -> void:
	h.begin("xxi_material_dds", TestHarness.ORACLE_SPEC)
	var dir: String = "user://mat_dds_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var created: Error = DirAccess.make_dir_recursive_absolute(dir)
	h.check("fixture.directory", created == OK)
	if created != OK:
		return
	_exercise(h, dir)
	for leaf: String in ["n.dds", "n.png", "flat.dds", "single.dds"]:
		if FileAccess.file_exists(dir.path_join(leaf)):
			var _gone: Error = DirAccess.remove_absolute(dir.path_join(leaf))
	var _removed: Error = DirAccess.remove_absolute(dir)


func _exercise(h: TestHarness, dir: String) -> void:
	var raw: Image = Image.create_empty(16, 8, false, Image.FORMAT_RGB8)
	for y: int in 8:
		for x: int in 16:
			raw.set_pixel(x, y, Color8(100 + 5 * x, 80 + 7 * y, 230))
	var packed: Image = raw.duplicate()
	var ready: bool = packed.generate_mipmaps() == OK \
		and packed.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC) == OK \
		and packed.save_dds(dir.path_join("n.dds")) == OK
	h.check("fixture.compressed_with_mipmaps", ready)
	if not ready:
		return
	for ext: String in ["png", "jpg", "jpeg", "webp"]:
		var found: Image = XxiMaterials.load_map(dir, "n." + ext)
		h.check("resolve." + ext, found != null and found.has_mipmaps() and found.get_data() == packed.get_data())
	h.check("resolve.picture_names_only", XxiMaterials.load_map(dir, "n.json") == null \
		and XxiMaterials.load_map(dir, "missing.png") == null)
	var share: XxiMaterials.MapShare = XxiMaterials.MapShare.new()
	var entry: Dictionary = {"form": "scenery", "layers": {"page": {"files": {"normal": "../../../n.png"}}}}
	var missing: Array[String] = []
	var uniforms: Dictionary = XxiMaterials.uniforms_for(entry, dir.path_join("set/missions/M"), missing, PackedStringArray(), share)
	var held: XxiMaterials.MapEntry = XxiMaterials.map_texture(dir, "n.webp", Image.COMPRESS_SOURCE_GENERIC, true, share)
	h.check("descriptor.shares_resolved_bytes", missing.is_empty() and held != null and held.compressed \
		and is_same(uniforms.get("xxi_page_normal"), held.texture) and share.loads == 1 and share.hits == 1)
	if held != null:
		var uploaded: Image = held.texture.get_image()
		h.check("descriptor.upload_unchanged", uploaded != null and uploaded.get_format() == packed.get_format() \
			and uploaded.get_mipmap_count() == packed.get_mipmap_count() and uploaded.get_data() == packed.get_data())
		var decoded: Image = packed.duplicate()
		if decoded.decompress() == OK:
			var expected: Color = XxiMaterials.mean_colour(decoded)
			var bias: Vector2 = uniforms.get("xxi_page_normal_bias", Vector2(9, 9))
			h.check("descriptor.decoded_tilt", bias.is_equal_approx(Vector2(expected.r - 0.5, expected.g - 0.5)))
		else:
			h.check("fixture.decompress", false)
	var plain: XxiMaterials.MapEntry = XxiMaterials.map_texture(dir, "n.jpg", -1, false, null)
	h.check("resolve.uncompressed_use", plain != null and not plain.compressed and not plain.texture.get_image().is_compressed())
	var single: Image = raw.duplicate()
	h.check("reject.no_mips", single.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC) == OK \
		and single.save_dds(dir.path_join("single.dds")) == OK and XxiMaterials.load_map(dir, "single.png") == null)
	h.check("reject.uncompressed", raw.save_dds(dir.path_join("flat.dds")) == OK and XxiMaterials.load_map(dir, "flat.png") == null)
	raw.fill(Color.RED)
	var saved: Error = raw.save_png(dir.path_join("n.png"))
	var original: Image = XxiMaterials.load_map(dir, "n.png")
	h.check("resolve.original_wins", saved == OK and original != null and not original.is_compressed() \
		and original.has_mipmaps() and original.get_pixel(0, 0).is_equal_approx(Color.RED))
