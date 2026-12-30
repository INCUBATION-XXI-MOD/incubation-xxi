extends TestSuite

## Presentation contract only. Use the creators and the live pool wrapper,
## with a synthetic geometry table so this suite needs no mission or cache.

func run(h: TestHarness) -> void:
	h.begin("xxi_fx_set8", TestHarness.ORACLE_SPEC)
	var inputs: BlobPrograms.Inputs = _inputs()
	var models: BlobModels = BlobModels.new()
	models.setup({}, {}, inputs.models)
	var pool: BlobPool = _scene(inputs)
	h.equal("ambient.creators", pool.in_use(), 85, "50 tube, 20 landing, 3 fixtures, 8 crosses, 4 skulls")
	_gates(h, pool, models)
	_frames(h, pool, models)
	_short_fixture(h, models, inputs)
	_exclusions(h, models)
	models.free()


static func _inputs() -> BlobPrograms.Inputs:
	var inputs: BlobPrograms.Inputs = BlobPrograms.Inputs.new()
	inputs.tiles[Vector2i.ZERO] = {"object": Vector3i(6400, 6400, 0), "unit": {"type": 1, "height": 5600}}
	for model: String in BlobPrograms.TUBE_SMOKE_MODELS + BlobPrograms.CROSS_MODELS:
		inputs.models[model] = inputs.models.size()
	for model: String in [BlobPrograms.SKULL_MODEL, BlobPrograms.BGB_WARNING_MODEL,
			BlobPrograms.BGB_PANEL_MODEL, BlobPrograms.BGB_SPOT_MODEL]:
		inputs.models[model] = inputs.models.size()
	var trig: Array[int] = []
	var atn: Array[int] = []
	for i: int in Eng3dGeometry.TRIG_ENTRIES:
		trig.append(roundi(sin(TAU * float(i) / 4096.0) * 16384.0))
	for i: int in Eng3dGeometry.ATAN_ENTRIES:
		atn.append(roundi(atan(float(i) / 1024.0) * 4096.0 / TAU))
	inputs.geometry = Eng3dGeometry.from_document({"trig": trig, "atn": atn})
	return inputs


static func _scene(inputs: BlobPrograms.Inputs) -> BlobPool:
	var made: BlobPrograms.Pool = BlobPrograms.Pool.create(inputs)
	var draws: BlobPrograms.Draws = BlobPrograms.Draws.create(37.0)
	var at: Vector3i = Vector3i(0, 0, 3200)
	BlobPrograms.tube_smoke(made, draws, 0, 0, inputs)
	BlobPrograms.landing_dust(made, 0, 0, inputs)
	BlobPrograms.bgb_warning_light(made, draws, at)
	BlobPrograms.bgb_computer_light(made, at, 1024)
	BlobPrograms.bgb_spot(made, at)
	BlobPrograms.heal_flash(made, 0, 0, inputs)
	BlobPrograms.poison_flash(made, 0, 0, inputs)
	var pool: BlobPool = BlobPool.create(37.0)
	var hooks: BlobHooks = pool.hooks()
	hooks.model_index = inputs.models
	hooks.geometry = inputs.geometry
	var _count: int = BlobPrograms.spawn_into(pool, made.records)
	return pool


static func _layer(models: BlobModels, args: PackedStringArray) -> XxiFx:
	var fx: XxiFx = XxiFx.new()
	fx.setup(args)
	fx.bind(func(_x: int, _y: int) -> float: return 0.0, XxiFx.Colours.new(), Callable(), null, false, models)
	return fx


## The same mesh path as _process, without needing a viewport.
static func _draw(fx: XxiFx) -> int:
	fx._fx_mesh.clear_surfaces()
	fx._draw_particles(Basis(Vector3.RIGHT, -0.75))
	var vertices: int = 0
	for i: int in fx._fx_mesh.get_surface_count():
		vertices += fx._fx_mesh.surface_get_array_len(i)
	return vertices


static func _empty(fx: XxiFx, models: BlobModels) -> bool:
	return fx.set8.shown.is_empty() and fx.hidden_sprites().is_empty() and models.hidden_records.is_empty() \
		and fx._halo_gain.is_empty() and _draw(fx) == 0


func _gates(h: TestHarness, pool: BlobPool, models: BlobModels) -> void:
	var bare: XxiFx = _layer(models, PackedStringArray())
	bare.set_active(true)
	bare.observe(pool.blobs())
	h.check("ambient.no_flag", not bare.set8.enabled and _empty(bare, models), "even a manually created layer")
	bare.free()
	var off: XxiFx = _layer(models, PackedStringArray([XxiFx.FLAG, XxiFx.SET3_ON_ARG, "--xxi-off=fxreach, fxset8"]))
	off.set_active(true)
	off.observe(pool.blobs())
	h.check("ambient.off", not off.set8.enabled and off.set3 and _empty(off, models), "off list leaves set 3 alone")
	off.free()
	var fx: XxiFx = _layer(models, PackedStringArray([XxiFx.FLAG, "--xxi-off=fxset3"]))
	fx.set_active(false)
	fx.observe(pool.blobs())
	h.check("ambient.original", fx.set8.enabled and _empty(fx, models), "inactive leaves the pool picture alone")
	fx.set_active(true)
	fx.observe(pool.blobs())
	var counts: Array[int] = [0, 0, 0, 0, 0, 0, 0]
	for style: int in fx.set8.shown.values():
		counts[style] += 1
	h.equal("ambient.resync", counts, [6, 20, 1, 1, 1, 8, 4], "pre-existing fixtures and both flash circles")
	h.equal("ambient.omissions", [models.hidden_records.size(), fx.hidden_sprites().size(), fx._halo_gain.size()],
		[6, 20, 20], "only tube models and dust sprites with their halos")
	var vertices: int = _draw(fx)
	h.check("ambient.alone", vertices > 0 and fx._fx_mesh.get_surface_count() == 2,
		"ambient alone reaches both shared batches")
	fx.observe(pool.blobs())
	h.equal("ambient.no_replay", _draw(fx), vertices, "a repeated frame never stacks more quads")
	fx.set_active(false)
	h.check("ambient.disable", _empty(fx, models), "visibility handed back immediately")
	fx.free()


func _frames(h: TestHarness, pool: BlobPool, models: BlobModels) -> void:
	var fx: XxiFx = _layer(models, PackedStringArray([XxiFx.FLAG]))
	fx.set_active(true)
	fx.observe([] as Array[Blob])
	var exact: bool = true
	var untouched: bool = true
	var last_frame: bool = false
	var early_exit: bool = false
	var delayed: Blob = pool.at(49)
	var grit: Blob = pool.at(50)
	if delayed == null or grit == null:
		h.check("ambient.fixture", false, "the delayed tube and dust must have spawned")
		fx.free()
		return
	for tick: int in range(43):
		if tick == 9:
			fx.set_active(false)
			fx.set_active(true)
		var digest: String = pool.trace_digest()
		var seed_before: float = pool.hooks().rng.seed
		var live: Array[Blob] = pool.blobs()
		fx.observe(live)
		var count: int = 0
		var quads: int = 0
		for b: Blob in live:
			var visible: bool = b.delay == 0
			exact = exact and fx.set8.shown.has(b) == visible
			if not visible:
				continue
			count += 1
			match b.kind:
				31:
					quads += 2
					if b.slot_tag % 3 == 0 and b.life > 0:
						quads += 1
				9:
					quads += 2
				41, 42:
					quads += 3
				55:
					quads += 4
				37:
					quads += 2 if models.name_of(b) == BlobPrograms.SKULL_MODEL else 1
		var vertices: int = _draw(fx)
		exact = exact and fx.set8.shown.size() == count and vertices == quads * 6
		untouched = untouched and digest == pool.trace_digest() and seed_before == pool.hooks().rng.seed
		if delayed.alive and delayed.life == 0 and fx.set8.shown.has(delayed):
			last_frame = true
		if not grit.alive and grit.life > 0 and not fx.set8.shown.has(grit):
			early_exit = true
		var _results: Array[BlobKinds.TickResult] = pool.tick_all()
	h.check("ambient.every_frame", exact, "one drawing per visible record, including the mid-flight rebind")
	h.check("ambient.zero", last_frame, "delay 8, then the tube still draws at life zero")
	h.check("ambient.below_ground", early_exit, "dust can leave the pool before its life runs out")
	h.check("ambient.pure", untouched, "pool digest and pool generator unchanged by observe and draw")
	h.equal("ambient.immortal", [fx.set8.shown.size(), models.hidden_records.size(), fx.hidden_sprites().size()],
		[3, 0, 0], "only the three BGB fixtures remain")
	pool.clear()
	fx.observe(pool.blobs())
	h.check("ambient.clear", _empty(fx, models), "a cleared pool cannot leave a fixture or tail")
	fx.free()


## A deliberately finite test double for the normally permanent spot.
## Any renderer assuming 255, or starting its own clock, fails this case.
func _short_fixture(h: TestHarness, models: BlobModels, inputs: BlobPrograms.Inputs) -> void:
	var pool: BlobPool = BlobPool.create()
	var hooks: BlobHooks = pool.hooks()
	hooks.model_index = inputs.models
	var _slot: int = pool.create_blob({"model_name": BlobPrograms.BGB_SPOT_MODEL,
		"class_id": 1, "kind": 55, "life": 2, "delay": 1})
	var fx: XxiFx = _layer(models, PackedStringArray([XxiFx.FLAG]))
	fx.set_active(true)
	var vertices: Array[int] = []
	for _i: int in 5:
		fx.observe(pool.blobs())
		vertices.append(_draw(fx))
		var _results: Array[BlobKinds.TickResult] = pool.tick_all()
	h.equal("ambient.finite_spot", vertices, [0, 24, 24, 24, 0], "delay, ready, life one, life zero, deleted")
	fx.free()


func _exclusions(h: TestHarness, models: BlobModels) -> void:
	var fx: XxiFx = _layer(models, PackedStringArray([XxiFx.FLAG]))
	var others: Array[Blob] = [
		Blob.make({"class_id": 2, "kind": 10, "rot_x": 4, "aux": 10, "life": 20}),
		Blob.make({"class_id": 2, "kind": 9, "rot_x": 5, "aux": 10, "life": 10}),
		Blob.make({"class_id": 0, "model": 0, "kind": 36, "life": 15}),
		Blob.make({"class_id": 0, "model": 0, "kind": 37, "life": 40}),
		Blob.make({"class_id": 1, "model": 0, "kind": 41, "life": 255}),
		Blob.make({"class_id": 0, "model": -1, "kind": 31, "life": 5}),
	]
	fx.set_active(true)
	fx.observe(others)
	h.check("ambient.neighbours", _empty(fx, models), "tube puffs, other rows, fire wheel, wrong or missing models")
	fx.free()
