extends TestSuite

## Presentation contract. Use the actual constructors and the pool's tick,
## including the visible pose between the last dispatch and deletion.
func run(h: TestHarness) -> void:
	h.begin("xxi_fx_set7", TestHarness.ORACLE_SPEC)
	var inputs: BlobPrograms.Inputs = BlobPrograms.Inputs.new()
	inputs.source = Vector3i(3200, 3200, 6400)
	inputs.target = inputs.source + Vector3i(9600, 0, 0)
	var made: BlobPrograms.Pool = BlobPrograms.Pool.create(inputs)
	var draws: BlobPrograms.Draws = BlobPrograms.Draws.create(7.0)
	BlobPrograms.spore_cannon(made, inputs)
	BlobPrograms.spores(made, draws, inputs.source, 1)
	BlobPrograms.spore_sparks(made, draws, inputs.source, 1, 16)
	BlobPrograms.sting_sparks(made, inputs.source, 400, -250)
	BlobPrograms.spore_sparks(made, draws, inputs.source, 1, 5)
	h.equal("creators.records", made.records.size(), 6, "one cannon, one sac, two grains and a pair of barbs")
	if made.records.size() != 6:
		return
	var signatures: Array[Vector4i] = []
	for fields: Dictionary in made.records:
		var b: Blob = Blob.make(fields)
		signatures.append(Vector4i(b.kind, b.rot_x, b.delay, b.life))
	h.equal("creators.kind_row_delay_life", signatures, [Vector4i(22, 3, 0, 10), Vector4i(40, 3, 2, 8),
		Vector4i(23, 6, 2, 16), Vector4i(33, 3, 1, 8), Vector4i(33, 3, 1, 8),
		Vector4i(23, 6, 2, 5)] as Array[Vector4i], "constructor values, including the caller's spark life")
	_gates(h, made.records)
	_exclusions(h)
	var fx: XxiFx = _layer(PackedStringArray([XxiFx.FLAG]))
	fx.set_active(true)
	_follow(h, fx, "cannon", made.records[0], 3)
	_follow(h, fx, "spores", made.records[1], 2)
	_follow(h, fx, "spark", made.records[2], 1)
	_follow(h, fx, "sting_left", made.records[3], 2)
	_follow(h, fx, "sting_right", made.records[4], 2)
	_follow(h, fx, "short_spark", made.records[5], 1)
	_cut_short(h, fx, made.records[0])
	fx.free()


static func _layer(args: PackedStringArray, with_tiles: bool = true) -> XxiFx:
	var fx: XxiFx = XxiFx.new()
	var given: PackedStringArray = args.duplicate()
	if given.has(XxiFx.FLAG):
		given.append(XxiSpores.ON_ARG)
	fx.setup(given)
	var colours: XxiFx.Colours = XxiFx.Colours.new()
	if with_tiles:
		colours.anim_tiles.resize(BlobSprites.GRID * BlobSprites.GRID)
		colours.anim_tiles.fill(Color(0.32, 0.64, 0.21))
	fx.bind(func(_x: int, _y: int) -> float: return 0.0, colours)
	return fx


static func _vertices(fx: XxiFx) -> int:
	fx._fx_mesh.clear_surfaces()
	fx._draw_particles(Basis.IDENTITY)
	var count: int = 0
	for i: int in fx._fx_mesh.get_surface_count():
		count += fx._fx_mesh.surface_get_array_len(i)
	return count


func _gates(h: TestHarness, records: Array[Dictionary]) -> void:
	var blobs: Array[Blob] = []
	for fields: Dictionary in records:
		var b: Blob = Blob.make(fields)
		b.delay = 0
		blobs.append(b)
	var cases: Array[PackedStringArray] = [PackedStringArray(),
		PackedStringArray([XxiFx.FLAG, "--xxi-off=fxset7"]),
		PackedStringArray([XxiFx.FLAG, "--xxi-off=fxset3,fxset7"])]
	for i: int in cases.size():
		var off: XxiFx = _layer(cases[i])
		off.set_active(true)
		off.observe(blobs)
		h.equal("gates.off_%d" % i, [off.set7 == null, off.hidden_sprites().size(), off._halo_gain.size(),
			_vertices(off)], [true, 0, 0, 0], "unrequested or disabled leaves all sprites and halos alone")
		off.free()
	var parked: XxiFx = XxiFx.new()
	parked.setup(PackedStringArray([XxiFx.FLAG]))
	h.check("gates.parked_default_off", parked.set7 == null, "set 7 is parked: the layer alone does not follow its records")
	parked.free()
	var asked: XxiFx = XxiFx.new()
	asked.setup(PackedStringArray([XxiFx.FLAG, XxiSpores.ON_ARG]))
	h.check("gates.flag_turns_on", asked.set7 != null, "--xxi-fxset7 turns it on")
	asked.free()
	var missing: XxiFx = _layer(PackedStringArray([XxiFx.FLAG]), false)
	missing.set_active(true)
	missing.observe(blobs)
	h.equal("gates.no_atlas", [missing.hidden_sprites().size(), _vertices(missing)], [0, 0], "retain the originals")
	missing.free()
	var fx: XxiFx = _layer(PackedStringArray([XxiFx.FLAG, "--xxi-off=fxset3"]))
	fx.observe(blobs)
	h.equal("gates.inactive", [fx.hidden_sprites().size(), _vertices(fx)], [0, 0], "ORIGINAL stays untouched")
	fx.set_active(true)
	fx.observe(blobs)
	var first: int = _vertices(fx)
	fx.observe(blobs)
	h.equal("gates.enhanced", [fx.hidden_sprites().size(), fx._halo_gain.size(), first, _vertices(fx)],
		[6, 6, 66, 66], "already alive on entry, exactly eleven quads on every observation")
	var partial: XxiFx.Colours = XxiFx.Colours.new()
	partial.anim_tiles.resize(BlobSprites.GRID * BlobSprites.GRID)
	partial.anim_tiles.fill(Color.TRANSPARENT)
	partial.anim_tiles[3 * BlobSprites.GRID] = Color(0.32, 0.64, 0.21)
	fx.bind(func(_x: int, _y: int) -> float: return 0.0, partial)
	fx.observe(blobs)
	h.equal("gates.row_lost", [fx.hidden_sprites().size(), fx._halo_gain.size(), _vertices(fx)],
		[4, 4, 54], "on rebind both row-six sparks return to the atlas, row three keeps drawing")
	fx.set_active(false)
	h.equal("gates.back_to_original", [fx.hidden_sprites().size(), fx._halo_gain.size(), _vertices(fx)],
		[0, 0, 0], "no hidden sprite, halo override or geometry after switching back")
	fx.free()


func _exclusions(h: TestHarness) -> void:
	var others: Array[Blob] = [
		Blob.make({"class_id": 0, "kind": 23, "rot_x": 6, "aux": 3, "life": 16}),
		Blob.make({"class_id": 2, "kind": 23, "rot_x": 3, "aux": 3, "life": 16}),
		Blob.make({"class_id": 2, "kind": 22, "rot_x": 3, "aux": 3, "life": 8}),
		Blob.make({"class_id": 2, "kind": 33, "rot_x": 3, "aux": 5, "life": 8, "vz": 1}),
		Blob.make({"class_id": 2, "kind": 47, "rot_x": 3, "aux": 10, "life": 16})]
	var taken: int = 0
	for b: Blob in others:
		if XxiSpores.matches(b):
			taken += 1
	h.equal("signature.exclusions", taken, 0, "model plasma, wrong row, size, vertical speed and ring parent")


func _follow(h: TestHarness, fx: XxiFx, label: String, fields: Dictionary, quads: int) -> void:
	var pool: BlobPool = BlobPool.create(7.0, 1)
	var slot: int = pool.create_blob(fields)
	h.equal(label + ".created", slot, 0, "one real pool record")
	if slot != 0:
		return
	var b: Blob = pool.at(slot)
	var id: int = b.get_instance_id()
	var life: int = b.life
	var delay: int = b.delay
	var frames: int = 0
	var correct: bool = true
	var untouched: bool = true
	for tick: int in range(delay + life + 2):
		var before: String = pool.trace_digest()
		var seed_before: float = pool.hooks().rng.seed
		fx.observe(pool.blobs())
		var count: int = _vertices(fx)
		var shown: bool = b.alive and b.delay == 0
		if shown:
			frames += 1
		if fx.hidden_sprites().has(id) != shown or fx._halo_gain.has(id) != shown:
			correct = false
		if count != (quads * 6 if shown else 0):
			correct = false
		if shown and count > 0:
			var vertices: PackedVector3Array = fx._fx_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			# The cannon's second quad is the body. All other first quads are centred.
			var start: int = 6 if b.kind == 22 else 0
			if vertices.size() < start + 3:
				correct = false
			else:
				var centre: Vector3 = (vertices[start] + vertices[start + 2]) * 0.5
				if not centre.is_equal_approx(WorldSpace.to_godot(b.x, b.y, b.z)):
					correct = false
		if pool.trace_digest() != before or pool.hooks().rng.seed != seed_before:
			untouched = false
		if tick <= delay + life:
			pool.tick_all()
	h.equal(label + ".lifetime", [frames, correct, b.alive], [life + 1, true, false],
		"delay through first pose, every dispatch including zero, then no sprite replacement")
	h.check(label + ".read_only", untouched, "draw and observe preserve the pool digest and seed")


func _cut_short(h: TestHarness, fx: XxiFx, fields: Dictionary) -> void:
	var b: Blob = Blob.make(fields)
	b.life = 0xFF
	b.z = -1
	fx.observe([b] as Array[Blob])
	var before: int = _vertices(fx)
	BlobKinds.tick(b, BlobPool.create().hooks())
	var after: int = _vertices(fx)
	fx.observe([])
	h.equal("cannon.early_release", [before, b.alive, after, fx.hidden_sprites().size()],
		[18, false, 0, 0], "a wrapped life byte cannot keep a released blob on screen")
