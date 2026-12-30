extends TestSuite

## Specification-only tests. The real pool owns the clock, including the
## zero-life observation, in-place morph, child requests and early deletion.
func run(h: TestHarness) -> void:
	h.begin("xxi_fx_set4", TestHarness.ORACLE_SPEC)
	_gates(h)
	_recognition(h)
	_pool_frames(h)
	_switch_and_density(h)
	_lift_cases(h)


static func _layer(args: PackedStringArray, models: BlobModels = null, readable: bool = true) -> XxiFx:
	var fx: XxiFx = XxiFx.new()
	fx.setup(args)
	var colours: XxiFx.Colours = XxiFx.Colours.new()
	if readable:
		colours.fire = Color(0.71, 0.52, 0.22)
		colours.smoke = Color(0.16, 0.15, 0.14)
	fx.bind(func(_x: int, _y: int) -> float: return 0.0, colours, Callable(), null, false, models)
	return fx


## Mirror the host's mesh reset without a viewport. A fire-only frame must
## reach both existing surfaces even when the regular particle list is empty.
static func _vertices(fx: XxiFx) -> int:
	fx._fx_mesh.clear_surfaces()
	fx._draw_particles(Basis.IDENTITY)
	var total: int = 0
	for i: int in range(fx._fx_mesh.get_surface_count()):
		total += fx._fx_mesh.surface_get_array_len(i)
	return total


## The sum of the red channel over the additive surface (the mesh as the last draw left it).
static func _red_sum(fx: XxiFx) -> float:
	if fx._fx_mesh.get_surface_count() < 2:
		return 0.0
	var colours: PackedColorArray = fx._fx_mesh.surface_get_arrays(1)[Mesh.ARRAY_COLOR]
	var total: float = 0.0
	for i: int in range(0, colours.size(), 6):
		total += colours[i].r
	return total


static func _vent() -> Blob:
	return Blob.make({"class_id": 3, "kind": 58, "aux": 5, "life": 12, "z": 3200, "vz": 360})


func _gates(h: TestHarness) -> void:
	var records: Array[Blob] = [_vent()]
	for arg: String in ["", "--xxi-off=fxset4", "--xxi-off=fxblood,fxset4"]:
		var args: PackedStringArray = PackedStringArray()
		if not arg.is_empty():
			args.append(XxiFx.FLAG)
			args.append(arg)
		var off: XxiFx = _layer(args)
		off.set_active(true)
		off.observe(records)
		h.check("gate.absent_" + arg, off.set4 == null and off.hidden_sprites().is_empty()
			and off._halo_gain.is_empty() and _vertices(off) == 0, "no switch leakage " + arg)
		off.free()
	var fx: XxiFx = _layer(PackedStringArray([XxiFx.FLAG, "--xxi-off=fxexplo,fxset3"]))
	fx.observe(records)
	h.check("gate.original", not fx.active and fx.hidden_sprites().is_empty() and _vertices(fx) == 0)
	fx.set_active(true)
	fx.observe(records)
	h.check("gate.independent", fx.set4 != null and _vertices(fx) == 18 and fx._fx_mesh.get_surface_count() == 2)
	fx.set_active(false)
	h.check("gate.clear", fx.hidden_sprites().is_empty() and fx._halo_gain.is_empty()
		and fx._fx_mesh.get_surface_count() == 0 and _vertices(fx) == 0)
	fx.free()
	var missing: XxiFx = _layer(PackedStringArray([XxiFx.FLAG]), null, false)
	missing.set_active(true)
	missing.observe(records)
	h.check("gate.no_colours", missing._warned.has("set4") and missing.hidden_sprites().is_empty()
		and _vertices(missing) == 0)
	missing.free()


func _recognition(h: TestHarness) -> void:
	var names: Array[String] = ["A_EXPL03.3DI", "A_EXPL04", "A_FIRE3.3DI", "A_SPOTL.3DI", "A_FIRE30.3DI"]
	var lookup: Callable = func(b: Blob) -> String: return names[b.model]
	var spoke: Blob = Blob.make({"class_id": 0, "kind": 36, "model": 0})
	var hearth: Blob = Blob.make({"class_id": 1, "kind": 54, "model": 2})
	h.check("models.both_fires", XxiFire.matches(spoke, lookup, false) and XxiFire.matches(hearth, lookup, false))
	spoke.model = 1
	h.check("models.fourth_spoke", XxiFire.matches(spoke, lookup, false))
	spoke.kind = 31
	hearth.model = 4
	h.check("models.tube_and_prefix", not XxiFire.matches(spoke, lookup, false)
		and not XxiFire.matches(hearth, lookup, false))
	spoke.kind = 36
	spoke.model = 3
	hearth.model = 3
	h.check("models.wrong", not XxiFire.matches(spoke, lookup, false) and not XxiFire.matches(hearth, lookup, false))
	var stray: Blob = Blob.make({"class_id": 2, "kind": 7, "life": 6, "aux": 8})
	var other: Blob = _vent()
	other.class_id = 2
	h.check("sprites.unrelated", not XxiFire.matches(stray, lookup, false) and not XxiFire.matches(other, lookup, false))


## Three real programs. Wheel and circle need the engine's trig tables, so
## supply representative constructor records and run their real update arms.
func _pool_frames(h: TestHarness) -> void:
	var inputs: BlobPrograms.Inputs = BlobPrograms.Inputs.new()
	inputs.source = Vector3i(6400, 6400, 4800)
	inputs.target = Vector3i(14400, 6400, 4000)
	inputs.models["A_EXPL04.3DI"] = 1
	inputs.models["A_FIRE3.3DI"] = 2
	var program: BlobPrograms.Pool = BlobPrograms.Pool.create(inputs)
	var draws: BlobPrograms.Draws = BlobPrograms.Draws.create(11.0)
	BlobPrograms.flame_stream(program, draws, inputs, 4)
	BlobPrograms.main_map_fire(program, draws, inputs.source)
	BlobPrograms.bgb_fire3(program, inputs.source)
	program.spawn("", 2, 6400, 6400, 4800, 0, 0, 0, 44, 16, 11, -5, 820, 10, 14)
	program.spawn("A_EXPL04.3DI", 0, 6400, 6400, 8000, 0, 0, 0, 36, 15, 640, 0, 0, 0, 10)
	program.spawn("", 2, 9600, 6400, 1600, 1, 0, 0, 67, 6, 0, 0, 0, 20, 18)
	var pool: BlobPool = BlobPool.create(7.0)
	var hooks: BlobHooks = pool.hooks()
	hooks.model_index = inputs.models
	var models: BlobModels = BlobModels.new()
	models.setup({}, {}, inputs.models)
	h.equal("pool.accepted", BlobPrograms.spawn_into(pool, program.records), 25)
	var fx: XxiFx = _layer(PackedStringArray([XxiFx.FLAG]), models)
	fx.set_active(true)
	var mismatch: Array[int] = []
	var changed: Array[int] = []
	var seen: Dictionary[int, bool] = {}
	var zero_live: bool = false
	for frame: int in range(33):
		var records: Array[Blob] = pool.blobs()
		var sprites: Dictionary = {}
		var pieces: Dictionary = {}
		for b: Blob in records:
			if b.delay != 0 or (b.is_sprite() and b.aux == 0):
				continue
			seen[b.kind] = true
			zero_live = zero_live or b.life == 0
			if b.is_sprite():
				sprites[b.get_instance_id()] = true
			else:
				pieces[b.get_instance_id()] = true
		var digest: String = pool.trace_digest()
		var seed_before: float = pool.hooks().rng.seed
		var calls: int = pool.hooks().spawn_calls.size()
		fx.observe(records)
		var vertices: int = _vertices(fx)
		fx.observe(records)
		if fx.hidden_sprites() != sprites or models.hidden_records != pieces \
				or vertices != (sprites.size() + pieces.size()) * 18 or _vertices(fx) != vertices:
			mismatch.append(frame)
		if pool.trace_digest() != digest or pool.hooks().rng.seed != seed_before \
				or pool.hooks().spawn_calls.size() != calls:
			changed.append(frame)
		pool.tick_all()
	h.equal("pool.frames_and_duplicates", mismatch, [] as Array[int], "masks and geometry on every observed tick")
	h.equal("pool.read_only", changed, [] as Array[int], "digest, generator and requests unchanged by drawing")
	h.check("pool.all_arms", seen.size() == 7 and seen.has(49) and seen.has(7) and zero_live)
	h.check("pool.hearth_only", pool.in_use() == 1 and models.hidden_records.size() == 1 and _vertices(fx) == 18)
	fx.set_active(false)
	h.check("pool.models_restored", models.hidden_records.is_empty() and _vertices(fx) == 0)
	fx.set_active(true)
	fx.observe(pool.blobs())
	h.check("pool.hearth_resync", models.hidden_records.size() == 1 and _vertices(fx) == 18)
	pool.clear()
	fx.observe(pool.blobs())
	h.check("pool.no_tail", models.hidden_records.is_empty() and fx.hidden_sprites().is_empty()
		and fx._halo_gain.is_empty() and _vertices(fx) == 0)
	fx.free()
	models.free()


func _switch_and_density(h: TestHarness) -> void:
	var fx: XxiFx = _layer(PackedStringArray([XxiFx.FLAG]))
	fx.set_active(true)
	var one: Blob = _vent()
	one.life = 2
	var records: Array[Blob] = [one]
	fx.observe(records)
	h.equal("live.shortened", _vertices(fx), 18, "recognition does not require the original birth life")
	var single: float = _red_sum(fx)
	var first: PackedVector3Array = PackedVector3Array()
	if fx._fx_mesh.get_surface_count() > 0:
		first = fx._fx_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	fx._step(8.0)
	var same_count: bool = _vertices(fx) == 18
	var again: PackedVector3Array = fx._fx_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	h.check("live.no_wall_clock", same_count and not first.is_empty() and again == first)
	one.alive = false
	fx.observe(records)
	h.check("live.early_delete", _vertices(fx) == 0 and fx.hidden_sprites().is_empty())
	records.clear()
	for i: int in range(30):
		var b: Blob = _vent()
		b.slot_tag = i
		records.append(b)
	fx.observe(records)
	h.equal("live.no_eviction", _vertices(fx), 30 * 18)
	if fx._fx_mesh.get_surface_count() == 2:
		var total: float = _red_sum(fx)
		h.check("live.shared_gain", total > 0.0 and single > 0.0 and total < single * 1.5,
			"30 overlapping jets add no more light than one (%.2f against %.2f)" % [total, single])
	fx.set_active(false)
	fx.set_active(true)
	fx.observe(records)
	h.equal("live.resync", _vertices(fx), 30 * 18, "one current view, no extra births")
	fx.free()


## The circle starts one field below its object: a floor above the record lifts it by exactly the gap, once.
func _lift_cases(h: TestHarness) -> void:
	var circle: Blob = Blob.make({"class_id": 2, "kind": 67, "x": 6400, "y": 6400, "z": 1600})
	var base: float = WorldSpace.to_godot(circle.x, circle.y, circle.z).y
	var high: Callable = func(_x: int, _y: int) -> float: return base + 1.25
	var lifted: float = XxiFire._lift(circle, high)
	h.check("lift.above_lifts", is_equal_approx(lifted, 1.25), "floor 1.25 m above the root: %.3f" % lifted)
	var low: Callable = func(_x: int, _y: int) -> float: return base - 3.0
	h.equal("lift.below_stays", XxiFire._lift(circle, low), 0.0, "never lowered")
	var hole: Callable = func(_x: int, _y: int) -> float: return NAN
	h.equal("lift.outside_map", XxiFire._lift(circle, hole), 0.0, "NAN floor: no lift")
	h.equal("lift.no_callable", XxiFire._lift(circle, Callable()), 0.0, "unbound: no lift")
	var fx: XxiFx = _layer(PackedStringArray([XxiFx.FLAG]))
	fx._floor_of = high
	fx.set_active(true)
	var records: Array[Blob] = [circle]
	circle.life = 5
	circle.aux = 8
	fx.observe(records)
	var stored: float = -1.0
	if fx.set4 != null and fx.set4._live.size() == 1:
		var flame: XxiFire.Flame = fx.set4._live.values()[0]
		stored = flame.lift
	h.check("lift.recorded_in_flame", is_equal_approx(stored, 1.25), "observe stores the lift once: %.3f" % stored)
	fx.free()
