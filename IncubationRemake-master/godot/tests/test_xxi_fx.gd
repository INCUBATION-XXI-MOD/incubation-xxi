extends TestSuite

## Oracle boundary: specification-only. The `--xxi-fx` prototype ([XxiFx]) is the remake's own presentation.
##
## What is claimed, and checked, is the contract that lets it ship dark:
## * **Off is off.** Without the flag [BlobSprites] makes no [XxiFx], draws what it always drew, and no node
##   processes; with it the node exists but is on only under the ENHANCED sampling.
## * **It only watches.** The births it recognises are a pure function of the records, per target; playing them
##   leaves the pool, its generator and its digest as they were, and switching it off and on again never
##   replays what is already alive.
## * **Never the gameplay generator, never saved.** Its randomness is a private [RandomNumberGenerator] drawn
##   only when an event is played -- stepping never touches it -- and nothing in `core/` mentions it.
## * **Same events, same look**, whatever the frame rate; budgets hold; a colour or floor it cannot read is
##   refused by name.

const SCRATCH: String = "user://tests/xxi_fx"


func run(h: TestHarness) -> void:
	h.begin("xxi_fx", TestHarness.ORACLE_SPEC)
	_flag_off(h)
	_gating(h)
	_recognition(h)
	_watching(h)
	_isolation(h)
	_playing(h)
	_frame(h)
	_budgets(h)
	_refusals(h)
	_colours_from_cache(h)
	_casings(h)
	_pulses_and_mute(h)
	_warm_hand_over(h)
	_ageing(h)
	_floor_pools(h)
	_casing_pulse(h)
	_pool_top(h)
	_casing_flight(h)
	_skins(h)
	_uv_rect(h)
	_case_colour_region(h)
	_host_accessors(h)
	_sprint67(h)
	_sprint68(h)
	_sprint80(h)
	_sprint81(h)
	_sprint301(h)
	_sprint305(h)
	_sprint330(h)


## Sprint 330: the other explosions -- what is recognised, the gate, and a lifetime no longer than the record's.
func _sprint330(h: TestHarness) -> void:
	var names: Array[String] = ["A_DEBRIS.3DI"]
	var name_of: Callable = func(_blob_arg: Blob) -> String: return names[0]
	var debris: Array[Blob] = []
	for i: int in 15:
		var piece: Blob = _blob(0, XxiBursts.TUMBLE_KIND, 0, XxiBursts.TUMBLE_LIFE)
		piece.vz = 600 + i * 40
		debris.append(piece)
	var found: Array[XxiBursts.Burst] = XxiBursts.classify(debris, name_of)
	h.equal("s330.debris_is_one_burst", [found.size(), found[0].type, found[0].records.size(), found[0].ticks()],
		[1, XxiBursts.DEBRIS, 15, XxiBursts.TUMBLE_LIFE], "Explosion2's records, for the 1997 record's life")
	h.equal("s330.covered_by_a_fire_explosion", XxiBursts.classify(debris, name_of,
		[Vector3(float(debris[0].x), float(debris[0].y), 0.0)] as Array[Vector3]).size(), 0, "sprint 301 tells it")
	names[0] = "A_BDEBI0.3DI"
	h.equal("s330.barrel", XxiBursts.classify(debris, name_of)[0].type, XxiBursts.BARREL, "barrel_burst")
	names[0] = "A_DEBRIS.3DI"
	var shards: Array[Blob] = []
	for i: int in 3:
		shards.append(_blob(0, XxiBursts.SHRAPNEL_KIND, 0, XxiBursts.SHRAPNEL_LIFE))
		shards[i].x = debris[0].x
		shards[i].y = debris[0].y
	var both: Array[XxiBursts.Burst] = XxiBursts.classify(debris + shards, name_of)
	h.equal("s330.one_flash_for_debris_and_shrapnel", [both.size(), both[0].lit, both[1].lit], [2, true, false],
		"one light on the spot")
	h.check("s330.shrapnel_alone_is_lit", XxiBursts.classify(shards, name_of)[0].lit, "it keeps its own")
	names[0] = "A_LASER.3DI"
	h.equal("s330.other_models_are_none", XxiBursts.classify(debris, name_of).size(), 0, "kind and life alone")
	var plume: Array[Blob] = []
	for life: int in XxiBursts.PLUME_RISE:
		var puff: Blob = _blob(2, XxiBursts.PLUME_KIND, 0, life)
		puff.vz = XxiBursts.PLUME_RISE[life]
		plume.append(puff)
	var mine: Array[XxiBursts.Burst] = XxiBursts.classify(plume, name_of)
	h.equal("s330.mine_plume", [mine.size(), mine[0].type, mine[0].ticks()], [1, XxiBursts.MINE, 10], "three puffs")
	# A mine's plume and Explosion2's debris on one spot are one explosion: the debris's light and fireball.
	names[0] = "A_DEBRIS.3DI"
	for piece: Blob in plume:
		piece.x = debris[0].x
		piece.y = debris[0].y
	var blast: Array[XxiBursts.Burst] = XxiBursts.classify(plume + debris, name_of)
	var kinds: Array = []
	for one: XxiBursts.Burst in blast:
		kinds.append([one.type, one.lit, one.fire])
	h.equal("s330.mine_and_debris_are_one_fireball", kinds, [[XxiBursts.MINE, false, false], [XxiBursts.DEBRIS, true, true]],
		"one light and one fireball on the spot")
	var off: XxiFx = XxiFx.new()
	off.setup(PackedStringArray(["--xxi-off=fxset3"]))
	h.check("s330.off_part", not off.set3 and off.explosions, "--xxi-off=fxset3 leaves sprint 301 on")
	off.free()
	# s337 (code-auditor follow-up of c5f5b8d): set 3 is parked, so the default leaves it off and only its own flag turns it on.
	var plain: XxiFx = XxiFx.new()
	plain.setup(PackedStringArray())
	h.check("s337.set3_default_off", not plain.set3 and plain.set3_played == PackedInt32Array([0, 0, 0, 0, 0]),
		"no flag: set 3 is off and nothing was played")
	plain.free()
	var asked: XxiFx = XxiFx.new()
	asked.setup(PackedStringArray([XxiFx.SET3_ON_ARG]))
	h.check("s337.set3_flag_on", asked.set3, "--xxi-fxset3 turns set 3 on")
	asked.free()
	var asked_off: XxiFx = XxiFx.new()
	asked_off.setup(PackedStringArray([XxiFx.SET3_ON_ARG, "--xxi-off=fxset3"]))
	h.check("s337.set3_off_wins", not asked_off.set3, "--xxi-off=fxset3 beats the flag")
	asked_off.free()
	var smoke: XxiBlast = XxiBlast.new()
	var loaded: bool = smoke.setup()
	h.check("s330.blast_loads", loaded, "the pop step needs the shader")
	if loaded:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		smoke.pop(Vector3.ZERO, 1.0, 16, 0.5, rng)
		h.check("s330.pop_throws", smoke.puffs.size() > 0, "there is something to outlive")
		# Just past the seconds given: a delay added on top of them would still be alive.
		smoke.step(0.501)
		h.equal("s330.pop_ends_with_the_record", smoke.puffs.size(), 0, "nothing outlives the seconds given")
	smoke.free()


func _flag_off(h: TestHarness) -> void:
	h.check("off.flag_not_given", not XxiFx.requested(), "the suites run without %s" % XxiFx.FLAG)
	var sprites: BlobSprites = _sprites(PackedStringArray())
	h.equal("off.no_child_node", sprites.get_child_count(), 0, "without the flag the sprite cloud makes no XxiFx")
	var blob: Blob = _blob(2, 50, 0, 8)
	var drawn: int = sprites.rebuild([blob] as Array[Blob], Basis.IDENTITY)
	var verts: PackedVector3Array = sprites.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	h.equal("off.rebuild_draws_as_before", [drawn, verts.size()], [1, 6],
		"one sprite in, one quad (six vertices) out")
	sprites.set_sampling(GraphicsMode.SAMPLING_MIPMAPPED)
	h.check("off.nothing_wakes_under_enhanced", sprites.get_child_count() == 0 and not sprites.is_processing(),
		"ENHANCED without the flag still makes and processes nothing")
	sprites.free()


func _gating(h: TestHarness) -> void:
	var sprites: BlobSprites = _sprites(PackedStringArray([XxiFx.FLAG]))
	var fx: XxiFx = sprites.get_node_or_null("XxiFx") as XxiFx
	h.check("gate.flag_makes_the_node", fx != null, "with the flag the cloud has an XxiFx, off until told otherwise")
	if fx == null:
		sprites.free()
		return
	h.check("gate.starts_off", not fx.active and not fx.is_processing() and not fx.visible,
		"made, but neither active nor processing")
	for preset: int in [GraphicsMode.ORIGINAL, GraphicsMode.SMOOTH]:
		sprites.set_sampling(GraphicsMode.sampling(preset))
		h.check("gate.off_under_preset_%d" % preset, not fx.active and not fx.is_processing(),
			"ORIGINAL and SMOOTH never switch it on")
	sprites.set_sampling(GraphicsMode.sampling(GraphicsMode.ENHANCED))
	h.check("gate.on_under_enhanced", fx.active and fx.is_processing() and fx.visible, "ENHANCED switches it on")
	sprites.set_sampling(GraphicsMode.sampling(GraphicsMode.SMOOTH))
	h.check("gate.off_again", not fx.active and not fx.is_processing(), "and back to SMOOTH switches it off")
	sprites.free()


func _recognition(h: TestHarness) -> void:
	h.equal("signature.twelve_slow_cards_are_a_hit",
		_types(XxiFx.classify(_cards(12, 8, 0, 110))), [XxiFx.HIT_BLOOD] as Array[int],
		"BloodFlood mode 0 writes twelve slow A_BLUT4 records")
	h.equal("signature.fifteen_fast_cards_are_a_death",
		_types(XxiFx.classify(_cards(15, 8, 0, 400))), [XxiFx.DEATH_BLOOD] as Array[int], "BloodFlood mode 1")
	var mode2: Array[XxiFx.Event] = XxiFx.classify(_cards(35, 8, 0, 400))
	h.equal("signature.thirty_five_is_one_bigger_death", [_types(mode2), mode2[0].scale],
		[[XxiFx.DEATH_BLOOD] as Array[int], 1.3], "BloodFlood mode 2")
	h.equal("signature.thirty_long_lived_cards_are_a_death",
		_types(XxiFx.classify(_cards(30, 15, 0, 400))), [XxiFx.DEATH_BLOOD] as Array[int],
		"death_blood_burst writes fifteen pairs of life 15")
	h.equal("signature.twelve_slow_puffs_are_an_armour_hit",
		_types(XxiFx.classify(_puffs(12, 0, 110))), [XxiFx.HIT_ARMOUR] as Array[int], "the bloodless mode 0")
	h.equal("signature.fifteen_fast_puffs_are_an_armour_death",
		_types(XxiFx.classify(_puffs(15, 0, 400))), [XxiFx.DEATH_ARMOUR] as Array[int], "the bloodless mode 1")
	var large: Array[Blob] = []
	for i: int in range(4):
		large.append(Blob.make({"class_id": 2, "kind": 50, "rot_x": 1, "life": 8, "vz": 150, "x": i * 10}))
	var large_events: Array[XxiFx.Event] = XxiFx.classify(large)
	h.equal("signature.four_slow_row_one_sprites_are_a_large_hit",
		[_types(large_events), large_events[0].large], [[XxiFx.HIT_BLOOD] as Array[int], true],
		"0x00421360 mode 0")
	var single: Array[Blob] = [_blob(2, 59, 1, 20)]
	h.equal("signature.the_death_puff_is_an_armour_death",
		_types(XxiFx.classify(single)), [XxiFx.DEATH_ARMOUR] as Array[int], "death_puff")
	var both: Array[Blob] = _puffs(35, 0, 400)
	both.append(_blob(2, 59, 1, 20))
	h.equal("signature.one_death_is_one_event", _types(XxiFx.classify(both)),
		[XxiFx.DEATH_ARMOUR] as Array[int], "a mode-2 spray and the puff for the same marine")
	# Two targets hit in one frame: twenty-four slow records, one run after the other, whether the units are
	# a field apart or ten. Each is its own hit, placed at its own first record -- not one death.
	for gap: int in [1, 10]:
		var two: Array[Blob] = _cards(12, 8, 0, 110)
		two.append_array(_cards(12, 8, gap, 110))
		var events: Array[XxiFx.Event] = XxiFx.classify(two)
		h.equal("signature.two_hits_%d_fields_apart_are_two_hits" % gap, _types(events),
			[XxiFx.HIT_BLOOD, XxiFx.HIT_BLOOD] as Array[int], "a multi-target shot, 12 records each")
		h.check("signature.each_hit_at_its_own_first_record_%d" % gap,
			events.size() == 2 and events[0].pos.x == 0.0 and events[1].pos.x == float(gap * 3200),
			"positions %s" % [[events[0].pos.x, events[1].pos.x] if events.size() == 2 else []])
	var mixed: Array[Blob] = _cards(15, 8, 5, 400)
	mixed.append_array(_cards(12, 8, 0, 110))
	h.equal("signature.a_death_and_a_hit_in_one_frame", _types(XxiFx.classify(mixed)),
		[XxiFx.HIT_BLOOD, XxiFx.DEATH_BLOOD] as Array[int], "told apart by the vertical speed")
	var bursts: Array[Blob] = _cards(30, 15, 0, 400)
	bursts.append_array(_cards(30, 15, 40, 400))
	h.equal("signature.two_bursts_are_two_deaths", XxiFx.classify(bursts).size(), 2, "30 records each")
	var other: Array[Blob] = [_blob(0, 14, 0, 15), _blob(2, 50, 0, 8), _blob(2, 40, 3, 8)]
	h.equal("signature.other_effects_mean_nothing", XxiFx.classify(other).size(), 0,
		"a muzzle arrow, a fire explosion, a flame are not wounds")
	# A tracer's end leaves a zoom bob of kind 50, row 1 -- the large spray's kind and row -- standing still. Found
	# on _C_141 (Sprint 20): iteration 1 played each as a large creature's death.
	var bobs: Array[Blob] = []
	for i: int in range(4):
		bobs.append(Blob.make({"class_id": 2, "kind": 50, "rot_x": 1, "life": 8, "x": i * 10}))
	h.equal("signature.a_tracers_zoom_bob_is_no_wound", [XxiFx.classify(bobs.slice(0, 1)).size(),
		XxiFx.classify(bobs).size()], [0, 0], "one, or four in a frame: they do not move, the spray always rises")
	var low: Array[Blob] = []
	for i: int in range(4):
		low.append(Blob.make({"class_id": 2, "kind": 50, "rot_x": 1, "life": 8, "vx": 30, "vz": -40, "x": i * 10}))
	h.equal("signature.a_large_hit_from_below_still_counts", _types(XxiFx.classify(low)),
		[XxiFx.HIT_BLOOD] as Array[int], "a target a storey up: vz under 0, but the records move (audit 3)")
	var two_deaths: Array[Blob] = _cards(15, 8, 0, 400)
	two_deaths.append(_blob(2, 59, 1, 20))
	h.equal("signature.a_creature_and_a_marine_dying_together", _types(XxiFx.classify(two_deaths)),
		[XxiFx.DEATH_BLOOD, XxiFx.DEATH_ARMOUR] as Array[int], "one death per family, not one for both (audit 1)")
	var puff_death: Array[XxiFx.Event] = XxiFx.classify(both)
	h.equal("signature.only_white_puffs_are_muted", puff_death[0].mute_ids.size(), 35,
		"the 35 row-5 puffs of the spray; the death puff keeps its own look (audit 1)")
	var case_blob: Blob = Blob.make({"class_id": 0, "kind": XxiFx.CASE_KIND, "life": XxiFx.CASE_LIFE, "x": 3200,
		"y": 6400, "z": 1800, "vx": 80, "vy": -40, "vz": 400, "delay": 3})
	var cased: Array[XxiFx.Event] = XxiFx.classify([case_blob, _blob(0, XxiFx.CASE_KIND, 0, 19)])
	h.equal("signature.a_thrown_case_is_a_casing", [_types(cased), cased[0].vel, cased[0].delay],
		[[XxiFx.CASING] as Array[int], Vector3(80, -40, 400), 3],
		"kind 11 of life 20 is the burst's ejected case, with its own velocity and wait; another life is not")


func _watching(h: TestHarness) -> void:
	var pool: BlobPool = BlobPool.create(7.0)
	_fill_puffs(pool, 12, 3)
	var fx: XxiFx = _fx()
	fx.set_active(true)
	# The first look after switching on only learns what is already there.
	fx.observe(pool.blobs())
	h.equal("watch.switching_on_replays_nothing", fx.played, PackedInt32Array([0, 0, 0, 0, 0]),
		"twelve puffs were alive before it was switched on: not births")
	fx.observe(pool.blobs())
	h.equal("watch.the_same_records_are_not_new", fx.played, PackedInt32Array([0, 0, 0, 0, 0]),
		"a second look at the same records is a dedupe, not a replay")
	_fill_puffs(pool, 12, 9)
	var before: float = pool.hooks().rng.seed
	var digest: String = pool.trace_digest()
	fx.observe(pool.blobs())
	h.equal("watch.a_new_run_is_one_hit", fx.played[XxiFx.HIT_ARMOUR], 1, "twelve new puffs, one armour hit")
	fx.observe(pool.blobs())
	h.equal("watch.and_only_once", fx.played[XxiFx.HIT_ARMOUR], 1, "seen again, not played again")
	h.equal("watch.pool_generator_untouched", pool.hooks().rng.seed, before,
		"observing and playing draw nothing from the effect pool's generator")
	h.equal("watch.pool_records_untouched", pool.trace_digest(), digest, "not one field of one record changed")
	fx.set_active(false)
	h.equal("watch.off_drops_the_air", fx.counts().y, 0, "switching off drops what is in the air")
	fx.set_active(true)
	fx.observe(pool.blobs())
	h.equal("watch.preset_switch_replays_nothing", fx.played[XxiFx.HIT_ARMOUR], 1,
		"off and on again with every record still alive: no new birth")
	var idle: XxiFx = _fx()
	idle.observe(pool.blobs())
	h.equal("watch.inactive_sees_nothing", idle.counts(), Vector2i.ZERO,
		"a node that is not active (any preset but ENHANCED) neither watches nor plays")
	idle.free()
	fx.free()


func _isolation(h: TestHarness) -> void:
	var code: PackedStringArray = PackedStringArray()
	for line: String in FileAccess.get_file_as_string("res://game/fx/xxi_fx.gd").split("\n"):
		if not line.strip_edges().begins_with("#"):
			code.append(line)
	var source: String = "\n".join(code)
	h.check("isolation.private_generator", source.contains("RandomNumberGenerator.new()"), "its own generator")
	for banned: String in ["IncRandom", "World.rng", ".rng.draw(", "randomize_seed", "hooks()", "save_codec",
			"SaveCodec", "canonical_hash", "get_cmdline_args"]:
		h.check("isolation.never_mentions_" + banned, not source.contains(banned),
			"%s would reach the gameplay stream, the hash, a save or a global" % banned)
	var users: Array[String] = []
	_scan("res://core", users)
	h.equal("isolation.core_never_mentions_it", users, [] as Array[String],
		"nothing the simulation, the hash or a save can reach names XxiFx")
	var game_users: Array[String] = []
	_scan("res://game", game_users)
	game_users.sort()
	h.equal("isolation.only_the_hook_and_the_node", game_users,
		["res://game/fx/blob_sprites.gd", "res://game/fx/xxi_fx.gd"] as Array[String],
		"the smallest hook: one file beside the node")


func _playing(h: TestHarness) -> void:
	var first: XxiFx = _fx()
	var second: XxiFx = _fx()
	for fx: XxiFx in [first, second]:
		fx.set_active(true)
		for type: int in range(4):
			fx.play(_event(type, Vector3(32000.0, 16000.0, 2000.0)))
	h.check("play.makes_particles_and_marks", first.counts().x >= 4 and first.counts().y > 40,
		"four events leave marks and particles: %s" % first.counts())
	h.equal("play.counted", first.played, PackedInt32Array([1, 1, 1, 1, 0]), "each event once")
	h.equal("play.same_events_same_look", second.look(), first.look(),
		"a private seed and every draw at spawn: the same events come out the same, value for value")
	first.free()
	second.free()


func _frame(h: TestHarness) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var camera: Camera3D = Camera3D.new()
	tree.root.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(10.0, 12.0, 10.0), Vector3.ZERO)
	var fast: XxiFx = _fx()
	var slow: XxiFx = _fx()
	tree.root.add_child(fast)
	tree.root.add_child(slow)
	for fx: XxiFx in [fast, slow]:
		fx.set_active(true)
		fx.play(_event(XxiFx.DEATH_BLOOD, Vector3(0.0, 0.0, 2400.0)))
		fx.play(_event(XxiFx.HIT_ARMOUR, Vector3(6400.0, 0.0, 2400.0)))
	var committed: Array[float] = _speck_seeds(fast)
	var state: int = int(fast._rng.state)
	fast._process(1.0 / 60.0)
	# The suite runs inside SceneTree._initialize, where the root is not yet in the tree and a global transform
	# cannot be read; the camera's parent is the root, whose transform is the identity, so local is global.
	fast._draw_particles(camera.transform.basis)
	h.check("frame.process_builds_both_meshes", fast._mark_mesh.get_surface_count() == 1
		and fast._fx_mesh.get_surface_count() >= 1,
		"marks %d, particles %d surfaces" % [fast._mark_mesh.get_surface_count(), fast._fx_mesh.get_surface_count()])
	h.equal("frame.mark_mesh_has_six_vertices_a_mark", fast._mark_mesh.surface_get_array_len(0),
		6 * fast.counts().x, "two triangles per quad")
	for _i: int in range(180):
		fast._process(1.0 / 60.0)
	for _i: int in range(60):
		slow._process(1.0 / 20.0)
	h.equal("frame.stepping_draws_no_random_number", int(fast._rng.state), state,
		"landing and animating never touch the generator: the frame rate cannot change the look")
	h.equal("frame.the_air_clears", [fast.counts().y, slow.counts().y], [0, 0], "droplets landed or expired")
	var landed: Array[float] = _speck_seeds(fast)
	var all_known: bool = true
	for seed_value: float in landed:
		all_known = all_known and committed.has(seed_value)
	h.check("frame.every_speck_was_decided_at_spawn", all_known and landed.size() > 0,
		"%d specks landed, all from values drawn when the event began" % landed.size())
	var fast_set: Array[float] = landed.duplicate()
	var slow_set: Array[float] = _speck_seeds(slow)
	fast_set.sort()
	slow_set.sort()
	# The same droplets either way, bar the odd one whose life ends in the step it would have landed.
	h.check("frame.frame_rate_changes_which_land_by_at_most_a_few",
		absf(float(fast_set.size() - slow_set.size())) <= 4.0,
		"60 fps landed %d, 20 fps landed %d" % [fast_set.size(), slow_set.size()])
	fast.queue_free()
	slow.queue_free()
	camera.queue_free()
	tree.root.remove_child(fast)
	tree.root.remove_child(slow)
	tree.root.remove_child(camera)
	fast.free()
	slow.free()
	camera.free()


func _budgets(h: TestHarness) -> void:
	var fx: XxiFx = _fx()
	fx.set_active(true)
	for i: int in range(XxiFx.MAX_MARKS + 30):
		fx.play(_event(XxiFx.HIT_ARMOUR, Vector3(float(i % 30) * 3200.0, float(i / 30) * 3200.0, 2400.0)))
	h.equal("budget.pools_are_capped", fx.living().x, XxiFx.MAX_MARKS,
		"the floor keeps at most %d pools, splats and scorches alive" % XxiFx.MAX_MARKS)
	h.check("budget.the_evicted_are_still_fading", fx.counts().x > XxiFx.MAX_MARKS,
		"an evicted mark stays in the mesh until it has faded: %d on the floor" % fx.counts().x)
	var pools_alive: int = fx.living().x
	for i: int in range(XxiFx.MAX_SPECKS + 30):
		fx._add_mark(fx._new_mark(Vector3(float(i), 0.0, 0.0), 0.0, 0.1, 0.1, Color.BLACK, 1, 0.5, true))
	h.equal("budget.specks_have_their_own", [fx.living().x, fx.living().y], [pools_alive, XxiFx.MAX_SPECKS],
		"a hundred and fifty specks never push a pool off the floor")
	fx._clock = 100.0
	fx._prune()
	h.equal("budget.faded_marks_are_dropped", fx.counts().x, XxiFx.MAX_MARKS + XxiFx.MAX_SPECKS,
		"after %.0f s the evicted are gone" % XxiFx.FADE_OUT)
	h.check("budget.particles_are_capped", fx.counts().y <= XxiFx.MAX_PARTICLES, "bounded")
	fx.free()


func _refusals(h: TestHarness) -> void:
	var blind: XxiFx = _fx()
	blind.bind(func(_x: int, _y: int) -> float: return 0.0, XxiFx.Colours.new())
	blind.set_active(true)
	blind.play(_event(XxiFx.HIT_BLOOD, Vector3(3200.0, 3200.0, 2000.0)))
	blind.play(_event(XxiFx.HIT_ARMOUR, Vector3(3200.0, 3200.0, 2000.0)))
	h.check("refuse.unreadable_colours_skip_the_effect_and_say_so",
		blind.counts() == Vector2i.ZERO and blind._warned.has("blood") and blind._warned.has("armour"),
		"no stand-in colour: nothing drawn, one named warning each")
	blind.free()
	var flat: XxiFx = _fx()
	flat.bind(func(_x: int, _y: int) -> float: return NAN, _colours())
	flat.set_active(true)
	flat.play(_event(XxiFx.HIT_ARMOUR, Vector3(3200.0, 3200.0, 2000.0)))
	h.check("refuse.no_floor_skips_the_event_and_says_so", flat.counts() == Vector2i.ZERO and flat._warned.has("ground"),
		"no guessed height")
	flat.free()
	var unbound: XxiFx = XxiFx.new()
	unbound.setup()
	unbound.set_active(true)
	unbound.observe([_blob(2, 59, 1, 20)] as Array[Blob])
	h.equal("refuse.an_unbound_node_watches_nothing", unbound.counts(), Vector2i.ZERO,
		"no map and no colours handed over: nothing happens")
	# Sprint 34: the materials the look's shader warm-up shows (none before setup): six and the selection arrow's.
	h.equal("warm.materials_six_after_setup", unbound.warm_materials().size(), 7)
	unbound.free()
	var fresh: XxiFx = XxiFx.new()
	h.equal("warm.materials_none_before_setup", fresh.warm_materials().size(), 0)
	fresh.free()


func _colours_from_cache(h: TestHarness) -> void:
	DirAccess.make_dir_recursive_absolute(SCRATCH)
	var anim: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	anim.fill_rect(Rect2i(3 * 32, 0, 32, 32), Color8(170, 136, 60))
	anim.fill_rect(Rect2i(0, 4 * 32, 32, 32), Color8(42, 42, 42))
	anim.fill_rect(Rect2i(0, 1 * 32, 32, 32), Color8(102, 67, 40))
	var blood: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
	blood.fill(Color8(96, 25, 14))
	var anim_path: String = SCRATCH + "/anim.png"
	var blood_path: String = SCRATCH + "/blood.png"
	var saved: bool = anim.save_png(anim_path) == OK and blood.save_png(blood_path) == OK
	h.check("cache.pages_written", saved, "the scratch pages")
	var brass: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
	brass.fill(Color8(150, 120, 50))
	var brass_path: String = SCRATCH + "/brass.png"
	saved = saved and brass.save_png(brass_path) == OK
	var textures: Dictionary = {MeshBuilder.ATLAS_SOURCE: anim_path, MeshBuilder.SOURCES: {7: blood_path,
		8: brass_path}}
	var geometry: Dictionary = {"prototypes": {XxiFx.BLOOD_MODEL: {"faces": [{"texture": 7}]},
		XxiFx.CASE_MODEL: {"faces": [{"texture": 8}]}}}
	var read: XxiFx.Colours = XxiFx.read_colours(geometry, textures)
	h.check("cache.blood_is_the_pages_own_colour", is_equal_approx(read.blood.r, 96.0 / 255.0)
		and is_equal_approx(read.blood.g, 25.0 / 255.0) and read.blood.a > 0.0,
		"read from the cache page, not stood in: %s" % read.blood)
	h.check("cache.anim_tiles", is_equal_approx(read.fire.r, 170.0 / 255.0) and is_equal_approx(read.smoke.g, 42.0 / 255.0)
		and is_equal_approx(read.large.b, 40.0 / 255.0), "fire, smoke and the large spray from their tiles")
	h.check("cache.brass_is_the_case_pages_own_colour", is_equal_approx(read.brass.r, 150.0 / 255.0)
		and read.brass.a > 0.0, "the casings' colour from A_CASE's page: %s" % read.brass)


## A case flies as the pool's own kind 11 does, in whole ticks, and lies where it lands, for a while.
func _casings(h: TestHarness) -> void:
	var fx: XxiFx = _fx()
	fx.draw_cases = true
	fx.set_active(true)
	var event: XxiFx.Event = XxiFx.Event.new()
	event.type = XxiFx.CASING
	event.pos = Vector3(3200.0, 6400.0, 1600.0)
	event.vel = Vector3(100.0, 0.0, 400.0)
	event.delay = 2
	fx.play(event)
	# The record rises 400, 300, ... units a tick (falling 100 a tick, every tick): back at 1600 after 9 ticks and
	# through the floor (0) on the 12th.
	var marks: Array[XxiFx.Mark] = fx._marks
	var mark: XxiFx.Mark = marks[0] if marks.size() == 1 else null
	h.check("casing.lands_where_the_record_would", mark != null and mark.kind == XxiFx.M_CASING
		and mark.pos.is_equal_approx(WorldSpace.to_godot(3200 + 12 * 100, 6400, 0)),
		"twelve ticks of 100 units: %s" % [mark.pos if mark != null else "none"])
	h.check("casing.appears_when_it_lands", mark != null and is_equal_approx(mark.birth, 14.0 / 20.0)
		and is_equal_approx(mark.evicted_at, mark.birth + XxiFx.CASING_SECONDS),
		"two ticks of wait and twelve of flight, then it lies %.0f s" % XxiFx.CASING_SECONDS)
	h.equal("casing.counted", fx.played[XxiFx.CASING], 1)
	for i: int in range(XxiFx.MAX_CASINGS + 6):
		fx.play(event)
	var lying: int = 0
	for m: XxiFx.Mark in fx._marks:
		if m.kind == XxiFx.M_CASING and fx._counts_as_living(m):
			lying += 1
	h.equal("casing.capped", lying, XxiFx.MAX_CASINGS, "at most %d lie at once" % XxiFx.MAX_CASINGS)
	var plain: XxiFx = _fx()
	plain.bind(func(_x: int, _y: int) -> float: return 0.0, XxiFx.Colours.new())
	plain.set_active(true)
	plain.play(event)
	h.check("casing.no_colour_no_casing", plain.counts() == Vector2i.ZERO and plain._warned.has("casing"),
		"the brass is A_CASE's page or nothing")
	plain.free()
	fx.free()


## A hit's light pulse goes to the effect lights ahead of the pool's, short; a marine hit's white puffs are drawn
## dimmed and give up their light; without the layer the effect lights' table is exactly the pool's.
func _pulses_and_mute(h: TestHarness) -> void:
	var atlas: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	atlas.fill_rect(Rect2i(0, 5 * 32, 32, 32), Color8(200, 190, 190))
	var lights: EffectLights = EffectLights.new()
	lights.setup(atlas, {})
	lights.lights_enabled = true
	var pool: BlobPool = BlobPool.create(7.0)
	_fill_puffs(pool, 12, 3)
	var before: Array = []
	var _n0: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	before = lights.describe(16)
	lights.set_extra([] as Array[EffectLights.Source], {})
	var _n1: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	h.equal("lights.nothing_extra_is_the_pools_table", lights.describe(16), before,
		"with nothing handed over the table is what it always was")
	var fx: XxiFx = _fx()
	fx.bind(func(x: int, y: int) -> float: return 0.0 if x >= 0 and y >= 0 and x < 40 and y < 40 else NAN,
		_colours(), Callable(), lights)
	fx.set_active(true)
	fx.observe(pool.blobs())
	_fill_puffs(pool, 12, 9)
	fx.observe(pool.blobs())
	var lit: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	h.equal("mute.the_hits_puffs", fx.muted().size(), 12, "the twelve white puffs of the armour hit")
	var first: Array = DictRead.as_array(lights.describe(1)[0]) if lights.lit() > 0 else []
	var at: Vector3 = WorldSpace.to_godot(9 * 3200, 3200 * 5, 800)
	h.check("pulse.first_in_the_table", fx.pulses() == 1 and first.size() == 7
		and absf(DictRead.as_float(first[0]) - at.x) < 0.02 and absf(DictRead.as_float(first[2]) - at.z) < 0.02,
		"the hit's own light, where the hit is: %s (%d lit)" % [first, lit])
	h.equal("pulse.replaces_the_puffs_light", lights.lit(), 1 + 12,
		"the earlier hit's twelve puffs still light; the new twelve gave theirs to the pulse")
	fx._clock += 1.0
	fx.observe(pool.blobs())
	var _n2: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	h.equal("pulse.is_short", fx.pulses(), 0, "a second later it is gone")
	h.check("pulse.level", is_equal_approx(XxiFx.pulse_level(0.0, 0.1), 0.5)
		and is_equal_approx(XxiFx.pulse_level(XxiFx.PULSE_ATTACK, 0.1), 1.0)
		and XxiFx.pulse_level(0.5, 0.1) < 0.02, "half at once, full in %.3f s, then down" % XxiFx.PULSE_ATTACK)
	var empty: Array[Blob] = []
	fx.observe(empty)
	h.equal("mute.ends_with_the_records", fx.muted().size(), 0, "dead records are forgotten")
	fx.set_active(false)
	var _n3: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	h.equal("pulse.off_hands_back_the_table", [fx.pulses(), fx.muted().size(), lights.lit()],
		[0, 0, EffectLights.LIMIT], "switched off: no pulse, nothing muted, all 24 puffs rank again (16 the limit)")
	fx.free()
	lights.free()
	# The cloud draws muted records on a child of their own, dimmed, and leaves none out.
	var sprites: BlobSprites = _sprites(PackedStringArray([XxiFx.FLAG]))
	sprites.set_sampling(GraphicsMode.sampling(GraphicsMode.ENHANCED))
	var cloud: XxiFx = sprites.get_node_or_null("XxiFx") as XxiFx
	var puffs: BlobPool = BlobPool.create(7.0)
	var _seen: int = sprites.rebuild(puffs.blobs(), Basis.IDENTITY)
	_fill_puffs(puffs, 12, 4)
	var drawn: int = sprites.rebuild(puffs.blobs(), Basis.IDENTITY)
	var quiet: MeshInstance3D = sprites.get_node_or_null("XxiQuiet") as MeshInstance3D
	h.check("mute.drawn_dimmed_not_dropped", cloud != null and cloud.muted().size() == 12 and drawn == 12
		and quiet != null and (quiet.mesh as ImmediateMesh).get_surface_count() == 1
		and sprites.mesh.get_surface_count() == 0
		and is_equal_approx((quiet.material_override as StandardMaterial3D).albedo_color.r, XxiFx.MUTE),
		"twelve drawn, all on the dimmed child at %.2f" % XxiFx.MUTE)
	sprites.free()


## Marks age with the game's turns: each change of the counter is a step of [constant XxiFx.TURN_SECONDS].
func _ageing(h: TestHarness) -> void:
	var turn: Array[int] = [5]
	var fx: XxiFx = XxiFx.new()
	fx.setup()
	fx.bind(func(x: int, y: int) -> float: return 0.0 if x >= 0 and y >= 0 and x < 40 and y < 40 else NAN,
		_colours(), func() -> int: return turn[0])
	fx.set_active(true)
	var empty: Array[Blob] = []
	fx.observe(empty)
	fx.play(_event(XxiFx.DEATH_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	var start: float = fx._age_clock()
	for t: int in range(10):
		turn[0] += 1
		fx.observe(empty)
	h.check("age.ten_turns_age_the_floor", fx._turns == 10
		and is_equal_approx(fx._age_clock() - start, 10.0 * XxiFx.TURN_SECONDS),
		"ten turns, %.0f s of age" % (fx._age_clock() - start))
	fx.observe(empty)
	h.equal("age.no_turn_no_step", fx._turns, 10, "the same counter again is no turn")
	fx.free()


## Sprint 25: with a floor that takes them, a death's pool and splats go into the floor's table and not into the
## marks' mesh; without one they are marks, as in iteration 2; the table is bounded and newest first.
func _floor_pools(h: TestHarness) -> void:
	var lying_fx: XxiFx = _fx_with(true)
	lying_fx.set_active(true)
	h.equal("pools.none_before_an_event", lying_fx.floor_pools(), 0, "nothing lies in the floor yet")
	lying_fx.play(_event(XxiFx.DEATH_BLOOD, Vector3(32000.0, 16000.0, 2000.0)))
	lying_fx._rebuild_marks()
	lying_fx._publish_pools()
	var in_floor: int = 0
	var in_mesh: int = 0
	for mark: XxiFx.Mark in lying_fx._marks:
		if lying_fx._in_floor(mark):
			in_floor += 1
		else:
			in_mesh += 1
	h.check("pools.a_death_puts_its_pool_and_splats_in_the_floor",
		in_floor >= 2 and lying_fx.floor_pools() == mini(in_floor, XxiFx.MAX_POOLS),
		"%d pools and splats, table holds %d" % [in_floor, lying_fx.floor_pools()])
	h.equal("pools.and_not_in_the_marks_mesh", _mark_vertices(lying_fx), 6 * in_mesh,
		"the mesh holds six vertices for each of the %d marks that are not in the floor" % in_mesh)
	lying_fx.set_active(false)
	h.equal("pools.off_empties_the_table", lying_fx.floor_pools(), 0, "switched off: the floor draws as before")
	lying_fx.free()
	var marks_fx: XxiFx = _fx_with(false)
	marks_fx.set_active(true)
	marks_fx.play(_event(XxiFx.DEATH_BLOOD, Vector3(32000.0, 16000.0, 2000.0)))
	marks_fx._rebuild_marks()
	marks_fx._publish_pools()
	h.check("pools.without_a_pool_floor_they_are_marks", marks_fx.floor_pools() == 0 and marks_fx.counts().x >= 2
		and _mark_vertices(marks_fx) == 6 * marks_fx.counts().x,
		"table %d, %d marks, %d vertices" % [marks_fx.floor_pools(), marks_fx.counts().x, _mark_vertices(marks_fx)])
	marks_fx.set_active(false)
	marks_fx.free()
	# The budget: more pools than the table holds keep MAX_POOLS alive, the table MAX_POOLS rows, newest first.
	var extra: int = 10
	var fx: XxiFx = _fx_with(true)
	fx.set_active(true)
	var births: Array[float] = []
	for i: int in range(XxiFx.MAX_POOLS + extra):
		fx._clock = float(i) * 0.1
		fx._add_mark(fx._new_mark(Vector3(float(i), 0.0, 0.0), 0.0, 1.0, 1.0, Color.BLACK, XxiFx.M_POOL,
			0.5, false))
		births.append(fx._age_clock())
	fx._publish_pools()
	var living: int = 0
	for mark: XxiFx.Mark in fx._marks:
		if XxiFx._budget_of(mark) == 3 and fx._counts_as_living(mark):
			living += 1
	h.equal("pools.at_most_max_pools_live", living, XxiFx.MAX_POOLS,
		"%d pools added, the oldest %d fade out" % [XxiFx.MAX_POOLS + extra, extra])
	var rows: int = mini(XxiFx.MAX_POOLS + extra, XxiFx.POOL_TABLE)
	h.equal("pools.the_table_keeps_the_fading_rows", [fx.floor_pools(), fx.counts().x],
		[rows, XxiFx.MAX_POOLS + extra],
		"the %d evicted still fade in the floor (table %d wide, %d living)" % [extra, XxiFx.POOL_TABLE, XxiFx.MAX_POOLS])
	var newest: float = fx._pool_image.get_pixel(0, 2).a
	var last_row: float = fx._pool_image.get_pixel(rows - 1, 2).a
	var oldest_kept: float = births[births.size() - rows]
	h.check("pools.newest_first", is_equal_approx(newest, births[births.size() - 1])
		and is_equal_approx(last_row, oldest_kept),
		"row 0 born %.2f (the newest, %.2f), the last row %.2f (wanted %.2f)" % [newest, births[births.size() - 1],
		last_row, oldest_kept])
	fx.set_active(false)
	fx.free()


## A cartridge case's round lights the muzzle when the case starts to fly: a pulse born in the future, kept while it
## waits, not lit before then.
func _casing_pulse(h: TestHarness) -> void:
	var lights: EffectLights = EffectLights.new()
	lights.setup(Image.create_empty(256, 256, false, Image.FORMAT_RGB8), {})
	lights.lights_enabled = true
	var fx: XxiFx = _fx_with(false, lights)
	fx.set_active(true)
	var event: XxiFx.Event = XxiFx.Event.new()
	event.type = XxiFx.CASING
	event.pos = Vector3(3200.0, 6400.0, 1600.0)
	event.vel = Vector3(100.0, 0.0, 400.0)
	event.delay = 6
	fx.play(event)
	var layer_cases: int = 0
	for p: XxiFx.Particle in fx._particles:
		if p.kind == XxiFx.P_CASE or p.kind == XxiFx.P_GLINT:
			layer_cases += 1
	h.equal("casing.layer_cases_off_by_default", [fx.draw_cases, fx.counts().x, layer_cases,
		fx.played[XxiFx.CASING]], [false, 0, 0, 1],
		"sprint 25: no case of the layer's own, the round counted and its muzzle lit (sprint 67: its flash is no case)")
	var bare: XxiFx = _fx_with(false, lights)
	bare.muzzle_flash = false
	# Sprint 80's floor light at the muzzle (`fxglow`) is a particle too: off, as in iteration 3.
	_sprint80_off(bare)
	bare.set_active(true)
	bare.play(event)
	h.equal("casing.no_flash_nothing_in_the_air", [bare.counts(), bare.pulses()], [Vector2i.ZERO, 1],
		"with --xxi-off=fxmuzzle a round is only its light, as in iteration 3")
	bare.set_active(false)
	bare.free()
	var pulse: XxiFx.Pulse = fx._pulses[0] if fx._pulses.size() == 1 else null
	var wait: float = float(event.delay) / XxiFx.TICKS_PER_SECOND
	h.check("muzzle.a_casing_makes_a_pulse_born_in_the_future", pulse != null
		and is_equal_approx(pulse.birth, fx._clock + wait) and pulse.birth > fx._clock,
		"6 ticks of wait: born %.3f s from now" % [pulse.birth - fx._clock if pulse != null else -1.0])
	var none: Array[Blob] = []
	fx._hand_lights()
	var _n0: int = lights.rebuild(none, Basis.IDENTITY)
	h.equal("muzzle.kept_while_it_waits", [fx.pulses(), lights.lit()], [1, 0],
		"still pending, not handed to the lights yet")
	if pulse != null:
		h.equal("muzzle.level_is_zero_before_birth", XxiFx.pulse_level(fx._clock - pulse.birth, pulse.decay), 0.0,
			"no light before its birth")
	fx._clock += wait + 0.01
	fx._hand_lights()
	var _n1: int = lights.rebuild(none, Basis.IDENTITY)
	h.equal("muzzle.lit_once_born", [fx.pulses(), lights.lit()], [1, 1], "born: one light in the table")
	fx._clock += 5.0
	fx._hand_lights()
	h.equal("muzzle.spent_is_dropped", fx.pulses(), 0, "five seconds on, it is gone")
	fx.set_active(false)
	fx.free()
	lights.free()


## [method EffectLights.pool_top] is the pool's own brightest light: the table's first without extras, past the
## extras with them, nothing with the lights off or only extras in the table.
func _pool_top(h: TestHarness) -> void:
	var atlas: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	atlas.fill_rect(Rect2i(0, 5 * 32, 32, 32), Color8(200, 190, 190))
	var lights: EffectLights = EffectLights.new()
	lights.setup(atlas, {})
	lights.lights_enabled = true
	var pool: BlobPool = BlobPool.create(7.0)
	_fill_puffs(pool, 12, 3)
	var none: Array[Blob] = []
	var _n0: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	var top: Array = DictRead.as_array(lights.describe(1)[0]) if lights.lit() > 0 else []
	h.check("pooltop.without_extras_is_the_first_entry", not top.is_empty() and lights.pool_top() == top,
		"%s against %s" % [lights.pool_top(), top])
	var source: EffectLights.Source = EffectLights.Source.new()
	source.position = Vector3(50.0, 1.0, 50.0)
	source.radius = 4.0
	source.half = 1.0
	source.colour = Color(1.0, 1.0, 1.0, 1.0)
	source.weight = 1.0
	var extras: Array[EffectLights.Source] = [source]
	lights.set_extra(extras, {})
	var _n1: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	var first: Array = DictRead.as_array(lights.describe(1)[0])
	h.check("pooltop.past_the_extras", lights.lit() > 1 and absf(DictRead.as_float(first[0]) - 50.0) < 0.02
		and lights.pool_top() == top and lights.pool_top() != first,
		"table's first %s, pool's top %s" % [first, lights.pool_top()])
	# Sprint 25: an extra's body share rides in the table's row-1 alpha; the pool's own lights carry exactly 1.
	source.body = XxiFx.PULSE_BODY
	lights.set_extra(extras, {})
	var _n4: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	var table: Image = lights._table
	h.check("pulse.body_share_in_the_table", is_equal_approx(table.get_pixel(0, 1).a, XxiFx.PULSE_BODY)
		and table.get_pixel(1, 1).a == 1.0, "extra %.3f, the pool's first %.3f" % [table.get_pixel(0, 1).a,
		table.get_pixel(1, 1).a])
	lights.set_extra(extras, {})
	var _n2: int = lights.rebuild(none, Basis.IDENTITY)
	h.equal("pooltop.only_extras_is_empty", lights.pool_top(), [] as Array, "no pool light in the table")
	lights.set_extra([] as Array[EffectLights.Source], {})
	lights.lights_enabled = false
	var _n3: int = lights.rebuild(pool.blobs(), Basis.IDENTITY)
	h.equal("pooltop.lights_off_is_empty", lights.pool_top(), [] as Array, "no table, no top")
	lights.free()


## A case flies the exact parabola to its mark: at the end of its life it is on the mark (and a little above it),
## at any frame rate, with no random number drawn on the way.
func _casing_flight(h: TestHarness) -> void:
	for delay: int in [0, 2]:
		var ends: Array[Vector3] = []
		for fps: int in [60, 20]:
			var tag: String = "delay_%d_at_%d_fps" % [delay, fps]
			var fx: XxiFx = _fx()
			fx.draw_cases = true
			fx.set_active(true)
			var event: XxiFx.Event = XxiFx.Event.new()
			event.type = XxiFx.CASING
			event.pos = Vector3(3200.0, 6400.0, 1600.0)
			event.vel = Vector3(100.0, 0.0, 400.0)
			event.delay = delay
			fx.play(event)
			var flight: XxiFx.Particle = null
			for p: XxiFx.Particle in fx._particles:
				if p.kind == XxiFx.P_CASE:
					flight = p
			var mark: XxiFx.Mark = null
			for m: XxiFx.Mark in fx._marks:
				if m.kind == XxiFx.M_CASING:
					mark = m
			if flight == null or mark == null:
				h.check("flight.has_a_case_and_a_mark_" + tag, false, "particle %s, mark %s" % [flight, mark])
				fx.free()
				continue
			var state: int = int(fx._rng.state)
			var dt: float = 1.0 / float(fps)
			var steps: int = 0
			# Frame by frame until the next frame would end it, then to 1 ms before its end.
			while flight.age + dt < flight.life - 0.002 and steps < 1000:
				fx._step(dt)
				steps += 1
			fx._step(maxf(flight.life - 0.001 - flight.age, 0.0))
			var target: Vector3 = mark.pos + Vector3(0.0, XxiFx.MARK_LIFT, 0.0)
			var alive: bool = fx._particles.has(flight)
			h.check("flight.reaches_its_mark_" + tag, alive and flight.pos.distance_to(target) < 0.03,
				"%.3f m from the mark after %d frames (alive %s)" % [flight.pos.distance_to(target), steps, alive])
			h.equal("flight.draws_no_random_number_" + tag, int(fx._rng.state), state,
				"stepping never touches the generator")
			ends.append(flight.pos)
			fx._step(0.01)
			h.check("flight.gone_after_its_life_" + tag, not fx._particles.has(flight), "the case ends with its flight")
			fx.free()
		h.check("flight.same_end_at_any_frame_rate_delay_%d" % delay, ends.size() == 2
			and ends[0].distance_to(ends[1]) < 0.001, "the position is a function of age, not of the step")


## The effect models' skin and hidden shards follow the layer: on, the case is brass and the death debris is out of
## the picture; off, everything is the game's own again; no brass colour read, no case skin.
func _skins(h: TestHarness) -> void:
	var models: BlobModels = BlobModels.new()
	models.setup({}, {}, {} as Dictionary[String, int])
	var fx: XxiFx = _fx_with(false, null, models)
	h.check("skin.nothing_before_it_is_on", fx.skins().is_empty() and not models.is_hidden("A_SPLAT1.3DI")
		and models.skin_of("A_CASE.3DI") == null, "bound, but off: the game's own look")
	fx.set_active(true)
	var skins: Dictionary[String, Material] = fx.skins()
	var tint: Vector3 = fx._brass_material.get_shader_parameter(&"tint")
	var brass: Color = _colours().brass
	var graded: Color = XxiFx.brass_grade(brass)
	h.check("skin.on_the_case_is_brass", skins.has(XxiFx.CASE_PREFIX) and skins.has(XxiFx.ARROW_PREFIX) and skins.size() == 2
		and models.skin_of("A_CASE.3DI") == skins[XxiFx.CASE_PREFIX]
		and tint.is_equal_approx(Vector3(graded.r, graded.g, graded.b)),
		"%d skins, tint %s, wanted %s" % [skins.size(), tint, Vector3(graded.r, graded.g, graded.b)])
	# The grade keeps the page colour's value and only warms its hue.
	h.check("skin.brass_grade_keeps_the_value_and_warms", is_equal_approx(maxf(graded.r, maxf(graded.g, graded.b)),
		maxf(brass.r, maxf(brass.g, brass.b))) and graded.r >= graded.g and graded.g >= graded.b
		and XxiFx.brass_grade(Color(0.47, 0.5, 0.07, 1.0)).r > XxiFx.brass_grade(Color(0.47, 0.5, 0.07, 1.0)).g,
		"lime (0.47, 0.50, 0.07) comes out warm: %s" % XxiFx.brass_grade(Color(0.47, 0.5, 0.07, 1.0)))
	h.check("skin.on_the_debris_is_hidden", models.is_hidden("A_SPLAT1.3DI") and models.is_hidden("A_51A.3DI")
		and models.is_hidden("A_50B.3DI") and models.is_hidden("A_56C.3DI") and models.is_hidden("A_BLUT4.3DI")
		and models.is_hidden("A_BLUT5.3DI") and models.is_hidden("A_BLUT6.3DI") and not models.is_hidden("A_BLUT1.3DI")
		and not models.is_hidden("A_BLUT3.3DI") and not models.is_hidden("A_CASE.3DI"),
		"the shards go, the case and the debris's trailing cards stay; sprint 67: the creators' cards are the layer's")
	fx.set_active(false)
	h.check("skin.off_gives_everything_back", fx.skins().is_empty() and not models.is_hidden("A_SPLAT1.3DI")
		and not models.is_hidden("A_51A.3DI") and not models.is_hidden("A_BLUT4.3DI")
		and models.skin_of("A_CASE.3DI") == null, "no skin, nothing hidden")
	# Sprint 67: `--xxi-off=fxblood` leaves the cards to the game, as iteration 3 did.
	fx.blood_cards = false
	fx.set_active(true)
	h.check("skin.fxblood_off_keeps_the_cards", models.is_hidden("A_SPLAT1.3DI") and not models.is_hidden("A_BLUT4.3DI"),
		"the shards go, the blood cards stay")
	fx.set_active(false)
	fx.free()
	var blind_colours: XxiFx.Colours = _colours()
	blind_colours.brass = Color(0.0, 0.0, 0.0, 0.0)
	var blind: XxiFx = _fx_with(false, null, models, blind_colours)
	blind.set_active(true)
	h.check("skin.no_brass_colour_no_case_skin", not blind.skins().has(XxiFx.CASE_PREFIX)
		and models.skin_of("A_CASE.3DI") == null and models.is_hidden("A_SPLAT1.3DI"),
		"the case keeps its own materials, the debris is still hidden")
	blind.set_active(false)
	blind.free()
	models.free()


## [method XxiFx.uv_rect]: the union of the faces' texture coordinates (8.7 fixed point, 1/32768 of the page).
func _uv_rect(h: TestHarness) -> void:
	var faces: Array = [
		{"uvs": [[8192, 16384], [16384, 16384], [16384, 24576]]},
		{"uvs": [[24576, 8192]]},
		{"uvs": [[1], []]},
	]
	var rect: Rect2 = XxiFx.uv_rect(faces)
	h.check("uv.union_of_the_faces", rect.is_equal_approx(Rect2(0.25, 0.25, 0.5, 0.5)),
		"%s, wanted the 0.25..0.75 square" % rect)
	var full: Rect2 = XxiFx.uv_rect([{"uvs": [[0, 0], [16384, 8192]]}, {"uvs": [[8192, 24576], [32768, 16384]]}])
	h.check("uv.the_whole_page", full.is_equal_approx(Rect2(0.0, 0.0, 1.0, 0.75)), "%s" % full)
	h.check("uv.no_faces_no_rect", XxiFx.uv_rect([]) == Rect2() and not XxiFx.uv_rect([]).has_area(),
		"nothing to take a region from")
	h.check("uv.faces_without_coordinates_no_rect", XxiFx.uv_rect([{"texture": 3}, {"uvs": []}]) == Rect2(),
		"faces that name no coordinates give an empty rectangle")


## The brass is read from the part of the page the case is drawn from, not from the whole page.
func _case_colour_region(h: TestHarness) -> void:
	var atlas: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	atlas.fill_rect(Rect2i(3 * 32, 0, 32, 32), Color8(170, 136, 60))
	var blood: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
	blood.fill(Color8(96, 25, 14))
	var page: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGB8)
	page.fill_rect(Rect2i(0, 0, 16, 32), Color8(200, 40, 40))
	page.fill_rect(Rect2i(16, 0, 16, 32), Color8(40, 40, 200))
	var left: XxiFx.Colours = XxiFx.colours_from(atlas, blood, page, Rect2(0.0, 0.0, 0.5, 1.0))
	var right: XxiFx.Colours = XxiFx.colours_from(atlas, blood, page, Rect2(0.5, 0.0, 0.5, 1.0))
	var whole: XxiFx.Colours = XxiFx.colours_from(atlas, blood, page)
	h.check("casecolour.the_region_over_one_colour", is_equal_approx(left.brass.r, 200.0 / 255.0)
		and is_equal_approx(left.brass.b, 40.0 / 255.0) and left.brass.a > 0.0,
		"left half: %s" % left.brass)
	h.check("casecolour.and_over_the_other", is_equal_approx(right.brass.r, 40.0 / 255.0)
		and is_equal_approx(right.brass.b, 200.0 / 255.0) and right.brass.a > 0.0,
		"right half: %s" % right.brass)
	h.check("casecolour.no_rect_is_the_whole_page", is_equal_approx(whole.brass.r, 120.0 / 255.0)
		and is_equal_approx(whole.brass.b, 120.0 / 255.0), "the mean of both: %s" % whole.brass)
	h.check("casecolour.the_other_colours_are_unchanged", is_equal_approx(left.blood.r, 96.0 / 255.0)
		and is_equal_approx(left.fire.r, 170.0 / 255.0), "blood %s, fire %s" % [left.blood, left.fire])


## The host's side is public and read-only: the layer asks `main.gd` through named accessors, never its fields.
func _host_accessors(h: TestHarness) -> void:
	var main_script: GDScript = load("res://game/main.gd") as GDScript
	var names: Array[String] = []
	for method: Dictionary in main_script.get_script_method_list():
		names.append(DictRead.as_string(method.get("name", "")))
	var wanted: Array[String] = ["floor_metres", "shown_turn", "effect_atlas", "prototype_page",
		"is_mission_cloud", "mission_effect_lights", "prototype_faces", "floor_takes_pools", "mission_effect_models"]
	var missing: Array[String] = []
	for name: String in wanted:
		if not names.has(name):
			missing.append(name)
	h.equal("host.accessors_exist", missing, [] as Array[String], "the read-only accessors the layer binds to")
	var source: String = FileAccess.get_file_as_string("res://game/fx/xxi_fx.gd")
	h.check("host.no_private_reach_in", not source.contains("get(&\"_") and not source.contains("get(\"_"),
		"no `host.get(&\"_field\")` left")


## Sprint 35: the materials the shader warm-up shows for the effects (sprint 34): the cloud's own, the layer's six
## when it is on, the halos'; and the hand-over `main.gd` makes. Each would fail on an empty array or a dropped hand-over.
func _warm_hand_over(h: TestHarness) -> void:
	var plain: BlobSprites = _sprites(PackedStringArray())
	var plain_list: Array[Material] = plain.warm_materials()
	h.check("warm.sprites_own_material", plain_list.size() == 1 and plain_list[0] is StandardMaterial3D
		and plain_list[0] == plain.material_override, str(plain_list.size()))
	var layered: BlobSprites = _sprites(PackedStringArray([XxiFx.FLAG]))
	var layered_list: Array[Material] = layered.warm_materials()
	h.equal("warm.sprites_with_the_layer", layered_list.size(), 8)
	var shaders: int = 0
	for material: Material in layered_list:
		if material is ShaderMaterial and (material as ShaderMaterial).shader != null:
			shaders += 1
	h.equal("warm.layer_materials_have_shaders", shaders, 7)
	var lights: EffectLights = EffectLights.new()
	lights.setup(Image.create_empty(256, 256, false, Image.FORMAT_RGB8), {})
	var halo: Array[Material] = lights.warm_materials()
	h.check("warm.halo_material", halo.size() == 1 and halo[0] is ShaderMaterial
		and (halo[0] as ShaderMaterial).shader != null and halo[0] == lights.material_override)
	# The hand-over: all of them reach the look's list while its warm-up is pending, none once it is over or left out.
	var look: XxiLighting = XxiLighting.new()
	look.warm_effects(layered, lights)
	h.equal("warm.hand_over_ignored_without_a_warm_up", look._warm_extra.size(), 0)
	look._warm_scenery = Node.new()
	look.warm_effects(layered, lights)
	h.equal("warm.hand_over_reaches_the_look", look._warm_extra.size(), 9)
	look.warm_effects(null, null)
	h.equal("warm.hand_over_takes_nulls", look._warm_extra.size(), 9)
	# The shader-material path of the board: the layer's six shaders each get a speck, the cloud's material one.
	var board: Node3D = look._warm_build()
	var warmed: Dictionary = {}
	for child: Node in board.get_children():
		var speck: MeshInstance3D = child as MeshInstance3D
		if speck != null and speck.material_override != null:
			warmed[speck.material_override] = true
	var missing: int = 0
	for material: Material in layered_list + halo:
		if not warmed.has(material):
			missing += 1
	h.equal("warm.every_effect_material_has_a_speck", missing, 0)
	board.free()
	# Dropping the warm-up lets go of them.
	var scenery: Node = look._warm_scenery
	look._warm_drop()
	h.equal("warm.drop_clears_the_extras", look._warm_extra.size(), 0)
	scenery.free()
	look.free()
	lights.free()
	layered.free()
	plain.free()
	h.check("warm.main_makes_the_hand_over",
		FileAccess.get_file_as_string("res://game/main.gd").contains("_xxi.warm_effects(_sprites, _lights)"))


# --- helpers -----------------------------------------------------------------------------------------------

func _sprites(args: PackedStringArray) -> BlobSprites:
	var sprites: BlobSprites = BlobSprites.new()
	sprites.xxi_args = args
	sprites.setup(ImageTexture.create_from_image(Image.create_empty(256, 256, false, Image.FORMAT_RGB8)), {})
	var fx: XxiFx = sprites.get_node_or_null("XxiFx") as XxiFx
	if fx != null:
		fx.bind(func(_x: int, _y: int) -> float: return 0.0, _colours())
	return sprites


## The same node on the same floor, with iteration 3's hand-overs: whether the floor takes the pools, the effect
## lights the pulses go to and the effect models whose debris the layer re-skins.
func _fx_with(floor_pools: bool, lights: EffectLights = null, models: BlobModels = null,
		colours: XxiFx.Colours = null) -> XxiFx:
	var fx: XxiFx = XxiFx.new()
	fx.setup()
	fx.bind(func(x: int, y: int) -> float: return 0.0 if x >= 0 and y >= 0 and x < 40 and y < 40 else NAN,
		colours if colours != null else _colours(), Callable(), lights, floor_pools, models)
	return fx


## The vertices in the marks' mesh (none when it has no surface).
static func _mark_vertices(fx: XxiFx) -> int:
	return fx._mark_mesh.surface_get_array_len(0) if fx._mark_mesh.get_surface_count() > 0 else 0


static func _colours() -> XxiFx.Colours:
	var out: XxiFx.Colours = XxiFx.Colours.new()
	out.blood = Color(96.0 / 255.0, 25.0 / 255.0, 14.0 / 255.0, 1.0)
	out.large = Color(102.0 / 255.0, 67.0 / 255.0, 40.0 / 255.0, 1.0)
	out.fire = Color(170.0 / 255.0, 136.0 / 255.0, 60.0 / 255.0, 1.0)
	out.smoke = Color(42.0 / 255.0, 42.0 / 255.0, 42.0 / 255.0, 1.0)
	out.brass = Color(150.0 / 255.0, 120.0 / 255.0, 50.0 / 255.0, 1.0)
	return out


## A node on a flat floor in a 40-field map, with the game's colours.
func _fx() -> XxiFx:
	var fx: XxiFx = XxiFx.new()
	fx.setup()
	fx.bind(func(x: int, y: int) -> float: return 0.0 if x >= 0 and y >= 0 and x < 40 and y < 40 else NAN,
		_colours())
	return fx


static func _event(type: int, pos: Vector3) -> XxiFx.Event:
	var event: XxiFx.Event = XxiFx.Event.new()
	event.type = type
	event.n = 12 if type < 2 else 30
	event.pos = pos
	return event


static func _blob(class_id: int, kind: int, row: int, life: int) -> Blob:
	return Blob.make({"class_id": class_id, "kind": kind, "rot_x": row, "life": life})


## `count` blood cards of one creator call, from the middle of field `cell` along x.
static func _cards(count: int, life: int, cell: int, vz: int) -> Array[Blob]:
	var out: Array[Blob] = []
	for i: int in range(count):
		out.append(Blob.make({"class_id": 0, "kind": 17, "life": life, "x": cell * 3200 + i * 20,
			"y": 3200, "z": 900, "vz": vz}))
	return out


static func _puffs(count: int, cell: int, vz: int) -> Array[Blob]:
	var out: Array[Blob] = []
	for i: int in range(count):
		out.append(Blob.make({"class_id": 2, "kind": 60, "rot_x": 5, "life": 8, "x": cell * 3200 + i * 20,
			"y": 3200, "z": 900, "vz": vz}))
	return out


static func _fill_puffs(pool: BlobPool, count: int, cell: int) -> void:
	for i: int in range(count):
		var slot: int = pool.create_blob({"class_id": 2, "kind": 60, "rot_x": 5, "life": 8, "vz": 100,
			"x": cell * 3200 + i * 10, "y": 3200 * 5, "z": 800})
		assert(slot >= 0)


## Sprint 301: nine rings of standing fire records are one explosion; a burst's muzzle puffs are none.
func _sprint301(h: TestHarness) -> void:
	var fire: Array[Blob] = _fire_records()
	h.equal("signature.explosion", _types(XxiFx.classify(fire)), [XxiFx.EXPLOSION] as Array[int],
		"27 records of BlobPrograms.fire_explosion")
	h.equal("signature.muzzle_puffs_are_no_explosion", _types(XxiFx.classify(fire.slice(0, 10))), [] as Array[int],
		"fewer than the least a blast throws")


## The 27 records of `BlobPrograms.fire_explosion` about cell (1, 1).
static func _fire_records() -> Array[Blob]:
	var out: Array[Blob] = []
	for i: int in range(XxiFx.BLAST_RECORDS):
		var ring: int = floori(float(i) / 3.0)
		out.append(Blob.make({"class_id": 2, "kind": 50, "rot_x": 0 if ring < 5 else 2, "life": 8, "delay": ring,
			"x": 3200 + i * 20, "y": 3200, "z": 900 + ring * 0x3C0 + (i % 3) * 700}))
	return out


## Sprint 305: what is and is not an explosion, what it leaves and evicts, and its volumes.
func _sprint305(h: TestHarness) -> void:
	# A squad volley: every tracer's zoom bob has the fire record's kind, row and life, and no delay.
	var bobs: Array[Blob] = []
	for i: int in range(XxiFx.BLAST_RECORDS):
		bobs.append(Blob.make({"class_id": 2, "kind": 50, "rot_x": 0, "life": 8, "aux": 10, "delay": 0,
			"x": 3200 + i * 20, "y": 3200, "z": 900}))
	h.equal("s305.tracer_bobs_are_no_explosion", _types(XxiFx.classify(bobs)), [] as Array[int], "a volley")
	var both: Array[Blob] = []
	both.append_array(bobs)
	both.append_array(_fire_records())
	both.append_array(_fire_records())
	h.equal("s305.two_blasts_behind_a_volley", _types(XxiFx.classify(both)),
		[XxiFx.EXPLOSION, XxiFx.EXPLOSION] as Array[int], "each its own")
	h.equal("s305.a_full_pool_cuts_the_tail", _types(XxiFx.classify(_fire_records().slice(0, XxiFx.BLAST_LEAST))),
		[XxiFx.EXPLOSION] as Array[int], "the least taken for one")
	# `fxexplo`.
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=fxexplo"]))
	var off_names: PackedStringArray = parsed["off"]
	h.check("s305.off_name_known", off_names.has(XxiFx.OFF_EXPLOSION) and XxiLighting.OFF_PARTS.has(XxiFx.OFF_EXPLOSION),
		"--xxi-off=fxexplo")
	var named: XxiFx = XxiFx.new()
	named.setup(PackedStringArray(["--xxi-off=fxexplo"]))
	h.check("s305.explosions_false_when_off", not named.explosions and named._blast == null, "no volumes built")
	named.free()
	var fx: XxiFx = _fx()
	fx.set_active(true)
	var scorched: int = 8
	for i: int in range(XxiFx.MAX_MARKS - scorched):
		fx._add_mark(fx._new_mark(Vector3(float(i), 0.0, 0.0), 0.0, 0.1, 0.1, Color.BLACK, XxiFx.M_BLAST, 0.5, false))
	for i: int in range(4):
		fx.play(XxiFx.classify(_fire_records())[0])
	var held: Array[int] = [0, 0]
	var evicted: int = 0
	for mark: XxiFx.Mark in fx._marks:
		if XxiFx._budget_of(mark) == 0:
			held[0] += 1
			evicted += 0 if fx._counts_as_living(mark) else 1
		elif XxiFx._budget_of(mark) == 4 and fx._counts_as_living(mark):
			held[1] += 1
	h.equal("s305.blasts_played", fx.blasts_played, 4)
	h.equal("s305.a_blast_costs_one_scorch", [held[0], evicted], [XxiFx.MAX_MARKS - scorched + 4, 0],
		"four blasts evict no earlier mark")
	h.equal("s305.fragments_have_their_own", held[1], XxiFx.MAX_BLAST_LUMPS, "capped among themselves")
	h.check("s305.four_blasts_fit", fx._blast.puffs.size() <= XxiBlast.MAX_PUFFS and fx._blast.puffs.size() == 4 * 107,
		"%d puffs" % fx._blast.puffs.size())
	# Only the debris beside a drawn explosion is left out.
	var models: BlobModels = BlobModels.new()
	models._names = {7: "A_DEBRIS.3DI"} as Dictionary[int, String]
	fx._models = models
	var near: Blob = Blob.make({"class_id": 0, "model": 7, "x": 3400, "y": 3200})
	var far: Blob = Blob.make({"class_id": 0, "model": 7, "x": 32000, "y": 3200})
	fx._leave_out_debris(XxiFx.classify(_fire_records())[0], [near, far] as Array[Blob])
	h.equal("s305.debris_beside_the_blast_only",
		[fx._debris_hidden.has(near.get_instance_id()), fx._debris_hidden.has(far.get_instance_id())], [true, false])
	fx._models = null
	models.free()
	fx.set_active(false)
	h.equal("s305.off_clears", [fx._blast.puffs.size(), fx._debris_hidden.size()], [0, 0])
	fx.free()
	# The volumes alone: delay, cap and determinism.
	var one: XxiBlast = XxiBlast.new()
	var two: XxiBlast = XxiBlast.new()
	var records: Array[Vector4] = [Vector4(0.5, 0.5, 0.0, 0.0), Vector4(0.5, 1.5, 0.0, 0.4)]
	for blast: XxiBlast in [one, two] as Array[XxiBlast]:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = XxiFx.SEED_301
		blast.burst(Vector3.ZERO, records, rng)
	h.check("s305.a_record_waits_its_delay", one.puffs[1].age < 0.0 and one.puffs[0].age == 0.0, "0.4 s")
	for blast: XxiBlast in [one, two] as Array[XxiBlast]:
		blast.step(0.1)
		blast.step(0.1)
	var same: bool = one.puffs.size() == two.puffs.size()
	for i: int in range(mini(one.puffs.size(), two.puffs.size())):
		same = same and one.puffs[i].pos == two.puffs[i].pos and one.puffs[i].age == two.puffs[i].age
	h.check("s305.same_seed_same_volumes", same, "%d puffs" % one.puffs.size())
	var many: RandomNumberGenerator = RandomNumberGenerator.new()
	for i: int in range(8):
		one.burst(Vector3.ZERO, records, many)
	h.equal("s305.puffs_are_capped", one.puffs.size(), XxiBlast.MAX_PUFFS)
	one.step(10.0)
	h.equal("s305.puffs_die", one.puffs.size(), 0)
	two.clear()
	h.equal("s305.clear_empties", two.puffs.size(), 0)
	one.free()
	two.free()


static func _types(events: Array[XxiFx.Event]) -> Array[int]:
	var out: Array[int] = []
	for event: XxiFx.Event in events:
		out.append(event.type)
	return out


## The seeds of every speck a node holds, thrown or landed.
static func _speck_seeds(fx: XxiFx) -> Array[float]:
	var out: Array[float] = []
	for p: XxiFx.Particle in fx._particles:
		if p.speck != null:
			out.append(p.speck.seed_value)
		# Sprint 81 (`fxrest`): a chunk's fragment is decided when it is thrown too.
		if p.rest != null:
			out.append(p.rest.seed_value)
	for mark: XxiFx.Mark in fx._marks:
		if mark.is_speck:
			out.append(mark.seed_value)
	return out


## Every `.gd` under `path` that names XxiFx, tests excluded.
static func _scan(path: String, found: Array[String]) -> void:
	for sub: String in DirAccess.get_directories_at(path):
		_scan(path + "/" + sub, found)
	for file: String in DirAccess.get_files_at(path):
		if file.ends_with(".gd") and FileAccess.get_file_as_string(path + "/" + file).contains("XxiFx"):
			found.append(path + "/" + file)


## Sprint 67: the two new parts. `fxmuzzle`: a round's flash, sparks and smoke at the case's own delay, heading
## along the round (square to the case's throw), from their own generator; `fxblood`: the game's live blood
## cards followed and drawn by the layer for exactly their records' lives, a droplet falling on when a record
## dies; both off with `--xxi-off=`, leaving iteration 3's draws value for value.
func _sprint67(h: TestHarness) -> void:
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=fxblood,fxmuzzle"]))
	var off_names: PackedStringArray = parsed["off"]
	h.check("s67.off_names_known", off_names.has(XxiFx.OFF_BLOOD_CARDS) and off_names.has(XxiFx.OFF_MUZZLE)
		and XxiLighting.OFF_PARTS.has(XxiFx.OFF_BLOOD_CARDS) and XxiLighting.OFF_PARTS.has(XxiFx.OFF_MUZZLE),
		"--xxi-off=fxblood,fxmuzzle")
	var on: XxiFx = _fx()
	var off: XxiFx = _fx()
	var named: XxiFx = XxiFx.new()
	named.setup(PackedStringArray(["--xxi-off=fxblood"]))
	var unnamed: XxiFx = XxiFx.new()
	unnamed.setup(PackedStringArray())
	h.check("s67.parts_read_from_the_arguments", unnamed.blood_cards and unnamed.muzzle_flash and not named.blood_cards
		and named.muzzle_flash, "on unless --xxi-off= names them")
	named.free()
	unnamed.free()
	off.blood_cards = false
	off.muzzle_flash = false
	_sprint68_off(off)
	# Sprint 81: the round below is fired from beside the creature, and `fxblank` lays a splat of its own when it is
	# played: off here, so the marks counted are iteration 3's (its own checks are [method _sprint81]'s).
	_sprint81_off(on)
	var event: XxiFx.Event = XxiFx.Event.new()
	event.type = XxiFx.CASING
	event.pos = Vector3(3200.0, 6400.0, 1600.0)
	event.vel = Vector3(100.0, 0.0, 400.0)
	event.delay = 4
	for fx: XxiFx in [on, off]:
		fx.set_active(true)
		fx.play(event)
		fx.play(_event(XxiFx.HIT_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	var flashes: Array[XxiFx.Particle] = []
	var sparks: int = 0
	var smoke: int = 0
	for p: XxiFx.Particle in on._particles:
		if p.kind == XxiFx.P_MUZZLE:
			flashes.append(p)
		elif p.kind == XxiFx.P_SPARK and is_equal_approx(p.delay, 4.0 / 20.0):
			sparks += 1
		elif p.kind == XxiFx.P_SMOKE and is_equal_approx(p.delay, 4.0 / 20.0):
			smoke += 1
	var flash: XxiFx.Particle = flashes[0] if flashes.size() == 1 else null
	# The case flies +x (engine) at 100 a tick: the round heads engine +y, Godot -z; the muzzle is ahead of the case.
	var case_at: Vector3 = WorldSpace.to_godot(3200, 6400, 1600)
	h.check("s67.muzzle_one_flash_a_round_at_its_delay", flash != null and is_equal_approx(flash.delay, 0.2)
		and flash.age < 0.0 and is_equal_approx(flash.life, XxiFx.MUZZLE_SECONDS)
		and flash.dir.is_equal_approx(Vector3(0.0, 0.0, -1.0))
		and flash.pos.is_equal_approx(case_at + Vector3(0.0, 0.0, -XxiFx.MUZZLE_AHEAD)),
		"%s" % [[flash.delay, flash.dir, flash.pos] if flash != null else flashes.size()])
	h.check("s67.muzzle_sparks_and_smoke", sparks >= 2 and sparks <= 3 and smoke == 1, "%d sparks, %d smoke" % [sparks, smoke])
	var ref: XxiFx = _fx_after(event)
	h.equal("s67.off_leaves_iteration_3_alone", [off.look(), off._rng.get_state(), on._rng.get_state(),
		on.counts().x], [ref.look(), ref._rng.get_state(), ref._rng.get_state(), ref.counts().x],
		"the iteration-3 generator draws the same values with the new parts on or off")
	ref.free()
	var parts: int = 0
	for p: XxiFx.Particle in off._particles:
		if p.kind == XxiFx.P_MUZZLE:
			parts += 1
	h.equal("s67.muzzle_off_draws_none", parts, 0, "--xxi-off=fxmuzzle")
	# The flash is drawn once born (and only then may it go, whatever the frame time).
	on._step(0.2 + 0.08)
	on._fx_mesh.clear_surfaces()
	on._draw_particles(Basis.IDENTITY)
	h.check("s67.muzzle_drawn_once_even_past_its_tick", flash != null and on._particles.has(flash) and flash.bounced,
		"a 80 ms frame past its birth: still drawn once")
	on._step(0.02)
	h.check("s67.muzzle_then_goes", flash != null and not on._particles.has(flash), "drawn, then dropped")
	on.free()
	# The game's muzzle puffs born with a round's case are drawn dimmed and keep their light.
	var dim: XxiFx = _fx()
	var plain: XxiFx = _fx()
	plain.muzzle_flash = false
	var burst: Array[Blob] = [Blob.make({"class_id": 0, "kind": XxiFx.CASE_KIND, "life": XxiFx.CASE_LIFE,
		"x": 3200, "y": 6400, "z": 1600, "vx": 100, "vz": 300})]
	for i: int in range(3):
		burst.append(Blob.make({"class_id": 2, "kind": XxiFx.LARGE_KIND, "rot_x": XxiFx.MUZZLE_BOB_ROW,
			"aux": XxiFx.MUZZLE_BOB_AUX, "life": 8, "x": 3200 + i * 30, "y": 6400, "z": 1600}))
	var stray: Array[Blob] = [Blob.make({"class_id": 2, "kind": XxiFx.LARGE_KIND, "rot_x": XxiFx.MUZZLE_BOB_ROW,
		"aux": XxiFx.MUZZLE_BOB_AUX, "life": 8, "x": 9600, "y": 6400, "z": 1600})]
	var none: Array[Blob] = []
	for fx3: XxiFx in [dim, plain]:
		fx3.set_active(true)
		fx3.observe(none)
		fx3.observe(burst)
	h.check("s67.muzzle_puffs_dimmed_light_kept", dim.muted().size() == 3 and dim._replaced.is_empty()
		and plain.muted().is_empty(), "%d dimmed, %d lights taken over" % [dim.muted().size(), dim._replaced.size()])
	dim.observe(stray)
	h.check("s67.a_puff_without_a_case_is_not_ours", dim.muted().is_empty(), "another creator's zoom bob")
	dim.set_active(false)
	plain.set_active(false)
	dim.free()
	plain.free()
	off.free()
	# The blood cards: followed while their records live, drawn, and let fall when a record dies.
	var models: BlobModels = BlobModels.new()
	models.setup({}, {}, {} as Dictionary[String, int])
	var fx2: XxiFx = _fx_with(false, null, models)
	fx2.set_active(true)
	# A pool cannot make a class-0 record without a model page, so the records are made by hand (as _cards does).
	var cards: Array[Blob] = _cards(12, 8, 2, 110)
	var empty: Array[Blob] = []
	fx2.observe(empty)
	fx2.observe(cards)
	h.check("s67.cards_followed_and_hidden", fx2._cards.size() == 12 and models.is_hidden("A_BLUT4.3DI")
		and fx2.played[XxiFx.HIT_BLOOD] == 1, "%d cards followed" % fx2._cards.size())
	var batch: XxiFx.Batch = XxiFx.Batch.new()
	fx2._draw_cards(batch, Vector3.RIGHT, Vector3.UP, Vector3.FORWARD)
	h.equal("s67.cards_drawn", batch.verts.size(), 12 * (2 + XxiFx.CARD_SATELLITES) * 6,
		"each card: its mist, its droplet and its satellites")
	var fields: Array = []
	for card_blob: Blob in cards:
		fields.append([card_blob.x, card_blob.y, card_blob.z, card_blob.vx, card_blob.vz, card_blob.life])
	var first_card: Array = fields[0]
	var last_card: Array = fields[11]
	h.check("s67.cards_records_untouched", first_card == [6400, 3200, 900, 0, 110, 8]
		and DictRead.as_int(last_card[0]) == 6620, "read, never written: %s" % [first_card])
	var before: int = fx2.counts().y
	fx2.observe(empty)
	h.check("s67.dead_record_lets_its_droplet_fall", fx2._cards.is_empty() and fx2.counts().y == before + 12,
		"%d -> %d particles" % [before, fx2.counts().y])
	fx2.observe(cards)
	fx2.set_active(false)
	h.check("s67.off_forgets_the_cards", fx2._cards.is_empty() and fx2._replaced.is_empty(), "switched off")
	fx2.set_active(false)
	fx2.free()
	var off2: XxiFx = _fx_with(false, null, models)
	off2.blood_cards = false
	off2.set_active(true)
	off2.observe(empty)
	off2.observe(cards)
	h.check("s67.fxblood_off_follows_nothing", off2._cards.is_empty() and not models.is_hidden("A_BLUT4.3DI"),
		"--xxi-off=fxblood: the game draws its own cards")
	off2.set_active(false)
	off2.free()
	models.free()


## Sprint 68: the four new parts. `fxtracer`: the game's tracer left out of the models and drawn by the layer for
## exactly its record's life from its delay; `fximpact`: the impact puff the tracer leaves left out of the sprites
## with its halo, its light kept, drawn as a core on the round's heading, and a creature hit's spray; `fxdeath`: a
## death's matter, mist and stain; `fxclose`: the close-range level. All off with `--xxi-off=`, leaving the two
## earlier generators' draws as they were.
func _sprint68(h: TestHarness) -> void:
	var names: PackedStringArray = PackedStringArray([XxiFx.OFF_IMPACT, XxiFx.OFF_DEATH, XxiFx.OFF_CLOSE,
		XxiFx.OFF_TRACER])
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=" + ",".join(names)]))
	var off_names: PackedStringArray = parsed["off"]
	var known: bool = true
	for name: String in names:
		known = known and off_names.has(name) and XxiLighting.OFF_PARTS.has(name)
	h.check("s68.off_names_known", known, "--xxi-off=%s" % ",".join(names))
	var unnamed: XxiFx = XxiFx.new()
	unnamed.setup(PackedStringArray())
	var named: XxiFx = XxiFx.new()
	named.setup(PackedStringArray(["--xxi-off=" + ",".join(names)]))
	h.check("s68.parts_read_from_the_arguments", unnamed.impacts and unnamed.death_burst and unnamed.close_limit
		and unnamed.tracers and not named.impacts and not named.death_burst and not named.close_limit
		and not named.tracers and named.blood_cards and named.muzzle_flash, "on unless --xxi-off= names them")
	unnamed.free()
	named.free()
	# A tracer two fields out: born with a two-tick delay, one tick of life, moving -2240 along x a tick.
	var models: BlobModels = BlobModels.new()
	models.setup({}, {}, {} as Dictionary[String, int])
	var fx: XxiFx = _fx_with(false, null, models)
	fx.set_active(true)
	h.check("s68.tracer_model_left_out", models.is_hidden("A_LINE5.3DI") and not models.is_hidden("A_LINE6.3DI"),
		"the layer draws the tracer")
	var none: Array[Blob] = []
	fx.observe(none)
	var tracer: Blob = Blob.make({"class_id": 0, "kind": XxiFx.TRACER_KIND, "life": 1, "delay": 2, "x": 16000,
		"y": 6400, "z": 1600, "vx": -2240})
	var shot: Array[Blob] = [tracer]
	fx.observe(shot)
	var drawn: Array[XxiFx.Particle] = []
	for p: XxiFx.Particle in fx._particles:
		if p.kind == XxiFx.P_TRACER:
			drawn.append(p)
	var line: XxiFx.Particle = drawn[0] if drawn.size() == 1 else null
	h.check("s68.tracer_over_its_records_life", line != null and is_equal_approx(line.delay, 0.1)
		and is_equal_approx(line.flight, 0.05) and is_equal_approx(line.life, 0.05 + XxiFx.TRACER_FADE)
		and line.dir.is_equal_approx(Vector3(-1.0, 0.0, 0.0)) and fx._shots.size() == 1,
		"%s" % [[line.delay, line.flight, line.dir] if line != null else drawn.size()])
	fx._step(0.1 + 0.05)
	h.check("s68.tracer_head_at_the_records_end", line != null
		and line.pos.is_equal_approx(WorldSpace.to_godot(16000 - 2240, 6400, 1600)), "%s" % [line.pos if line else null])
	fx._fx_mesh.clear_surfaces()
	fx._draw_particles(Basis.IDENTITY)
	h.check("s68.tracer_drawn", fx._fx_mesh.get_surface_count() > 0, "a glow surface")
	h.check("s68.tracer_record_untouched", tracer.x == 16000 and tracer.vx == -2240 and tracer.life == 1,
		"read, never written")
	# The impact puff it leaves where it ends: left out with its halo, its light kept, a core drawn instead.
	var puff: Blob = Blob.make({"class_id": 2, "kind": XxiFx.LARGE_KIND, "rot_x": XxiFx.IMPACT_ROW, "aux": 10,
		"life": 8, "x": 16000 - 2240, "y": 6400, "z": 1600})
	var before: int = fx.counts().y
	var landed: Array[Blob] = [puff]
	fx.observe(landed)
	var id: int = puff.get_instance_id()
	var sparks_forward: bool = true
	var sparks: int = 0
	for p: XxiFx.Particle in fx._particles:
		if p.kind == XxiFx.P_SPARK:
			sparks += 1
			sparks_forward = sparks_forward and p.vel.x < 0.0
	h.check("s68.impact_puff_left_out_light_kept", fx.hidden_sprites().has(id) and fx._halo_gain.has(id)
		and DictRead.as_float(fx._halo_gain[id]) == 0.0 and not fx._replaced.has(id) and not fx.muted().has(id),
		"hidden %s, halo %s" % [fx.hidden_sprites().has(id), fx._halo_gain.get(id, -1.0)])
	h.check("s68.impact_core_and_sparks_on_the_rounds_heading", fx.counts().y > before and sparks >= 2
		and sparks_forward, "%d sparks, forward %s" % [sparks, sparks_forward])
	fx.observe(none)
	h.check("s68.impact_puff_forgotten_with_its_record", fx.hidden_sprites().is_empty() and fx._halo_gain.is_empty(),
		"the record is gone")
	fx.set_active(false)
	h.check("s68.off_clears", fx._shots.is_empty() and fx.hidden_sprites().is_empty() and fx.quiet_gain() == 1.0
		and not models.is_hidden("A_LINE5.3DI"), "switched off")
	fx.free()
	# With the parts off: nothing followed, nothing hidden.
	var plain: XxiFx = _fx_with(false, null, models)
	plain.impacts = false
	plain.tracers = false
	plain.set_active(true)
	plain.observe(none)
	plain.observe(shot)
	plain.observe(landed)
	h.check("s68.parts_off_leave_the_game_alone", plain.counts().y == 0 and plain.hidden_sprites().is_empty()
		and plain._halo_gain.is_empty() and not models.is_hidden("A_LINE5.3DI"), "%d particles" % plain.counts().y)
	plain.set_active(false)
	plain.free()
	models.free()
	# A creature hit and a death: more drawn with the parts on, the earlier generators untouched.
	var on: XxiFx = _fx()
	var bare: XxiFx = _fx()
	for f: XxiFx in [bare]:
		f.impacts = false
		f.death_burst = false
	for f: XxiFx in [on, bare]:
		f.set_active(true)
		f.play(_event(XxiFx.HIT_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	var spurts: int = 0
	for p: XxiFx.Particle in on._particles:
		if p.kind == XxiFx.P_SPURT:
			spurts += 1
	h.check("s68.hit_spray", on.counts().y > bare.counts().y + 10 and spurts == 2, "%d against %d particles, %d spurts"
		% [on.counts().y, bare.counts().y, spurts])
	for f: XxiFx in [on, bare]:
		f.play(_event(XxiFx.DEATH_BLOOD, Vector3(9600.0, 6400.0, 2000.0)))
	var gibs: int = 0
	var mists: int = 0
	for p: XxiFx.Particle in on._particles:
		if p.kind == XxiFx.P_GIB:
			gibs += 1
		elif p.kind == XxiFx.P_DMIST:
			mists += 1
	h.check("s68.death_matter_mist_and_stain", gibs >= 8 and mists == 3 and on.counts().x == bare.counts().x + 1,
		"%d fragments, %d mists, %d against %d marks" % [gibs, mists, on.counts().x, bare.counts().x])
	h.equal("s68.earlier_generators_untouched", [on._rng.get_state(), on._rng2.get_state()],
		[bare._rng.get_state(), bare._rng2.get_state()], "iteration 3 and sprint 67 draw what they drew")
	# The fragments land and stain; the mist thins away.
	for _i: int in range(150):
		on._step(1.0 / 60.0)
	var left: int = 0
	for p: XxiFx.Particle in on._particles:
		if p.kind == XxiFx.P_GIB or p.kind == XxiFx.P_DMIST:
			left += 1
	h.check("s68.death_settles", left == 0 and on.living().y > bare.living().y, "%d left in the air, %d specks"
		% [left, on.living().y])
	on.set_active(false)
	bare.set_active(false)
	on.free()
	bare.free()
	# Close range: the level rises from the floor to all of it.
	h.check("s68.close_level", XxiFx.close_level(1.0, 0.3) == 0.3 and XxiFx.close_level(XxiFx.CLOSE_NEAR, 0.3) == 0.3
		and XxiFx.close_level(XxiFx.CLOSE_FAR, 0.3) == 1.0 and XxiFx.close_level(30.0, 0.3) == 1.0
		and is_equal_approx(XxiFx.close_level((XxiFx.CLOSE_NEAR + XxiFx.CLOSE_FAR) * 0.5, 0.3), 0.65),
		"0.3 near, 1 at the game camera")
	# EffectLights: a halo at the layer's share, the light in the table untouched.
	var atlas: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	atlas.fill_rect(Rect2i(0, 1 * 32, 32, 32), Color8(220, 160, 90))
	var lights: EffectLights = EffectLights.new()
	lights.setup(atlas, {})
	lights.lights_enabled = true
	lights.halos_enabled = true
	var bob: Blob = Blob.make({"class_id": 2, "kind": 50, "rot_x": 1, "aux": 10, "life": 8, "x": 3200, "y": 3200,
		"z": 1600})
	var bobs: Array[Blob] = [bob]
	var _a: int = lights.rebuild(bobs, Basis.IDENTITY)
	var plain_halo: Color = (lights.mesh as ImmediateMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR][0]
	var table_before: Array = lights.describe(1)
	lights.set_extra([] as Array[EffectLights.Source], {}, {bob.get_instance_id(): 0.0})
	var _b: int = lights.rebuild(bobs, Basis.IDENTITY)
	var gone_halo: Color = (lights.mesh as ImmediateMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR][0]
	h.check("s68.halo_taken_down_light_kept", plain_halo.r > 0.0 and gone_halo == Color(0.0, 0.0, 0.0)
		and lights.describe(1) == table_before, "halo %s -> %s, table %s" % [plain_halo, gone_halo, table_before])
	lights.free()
	_sprint68_close(h)
	_sprint68_parts_off(h)


## Sprint 68: the four new parts off on `fx` (the sprint 67 picture); sprint 80's with them.
static func _sprint68_off(fx: XxiFx) -> void:
	fx.impacts = false
	fx.death_burst = false
	fx.close_limit = false
	fx.tracers = false
	_sprint80_off(fx)


## Sprint 80: the five new parts off on `fx` (the sprint 68 picture).
static func _sprint80_off(fx: XxiFx) -> void:
	fx.reach_scale = false
	fx.floor_glow = false
	fx.hit_burst = false
	fx.tracer_trail = false
	fx.near_flash = false
	_sprint81_off(fx)


## Sprint 81: the three new parts off on `fx` (the sprint 80 picture).
static func _sprint81_off(fx: XxiFx) -> void:
	fx.point_blank = false
	fx.peak_cap = false
	fx.rest_form = false


## Sprint 68 (`fxclose`): a burst's muzzle puffs fade near the camera (their halos with them) on a child of their
## own, nothing changes at the game camera's distance, the layer's flash is held down near the camera, and a
## round's impact puff the layer took over is not drawn by the sprite cloud.
func _sprint68_close(h: TestHarness) -> void:
	var fx: XxiFx = _fx()
	# Sprint 80's `fxnear` takes the near puffs to nothing (checked in _sprint80): here sprint 68's own level.
	fx.near_flash = false
	fx.set_active(true)
	var none: Array[Blob] = []
	var burst: Array[Blob] = [Blob.make({"class_id": 0, "kind": XxiFx.CASE_KIND, "life": XxiFx.CASE_LIFE,
		"x": 3200, "y": 6400, "z": 1600, "vx": 100, "vz": 300})]
	for i: int in range(3):
		burst.append(Blob.make({"class_id": 2, "kind": XxiFx.LARGE_KIND, "rot_x": XxiFx.MUZZLE_BOB_ROW,
			"aux": XxiFx.MUZZLE_BOB_AUX, "life": 8, "x": 3200 + i * 30, "y": 6400, "z": 1600}))
	fx.observe(none)
	fx.observe(burst)
	var at: Vector3 = WorldSpace.to_godot(3200, 6400, 1600)
	fx._close_gain(burst, at + Vector3(0.0, 30.0, 0.0))
	h.check("s68.close_far_changes_nothing", fx.quiet_gain() == 1.0 and fx._halo_gain.is_empty()
		and fx.close_faded().is_empty() and fx._muzzle_ids.size() == 3, "gain %.2f at 30 m" % fx.quiet_gain())
	fx._close_gain(burst, at + Vector3(0.0, 3.0, 0.0))
	var halos: bool = fx._halo_gain.size() == 3
	for id: int in fx._halo_gain.keys():
		halos = halos and is_equal_approx(DictRead.as_float(fx._halo_gain[id]), XxiFx.CLOSE_MIN)
	h.check("s68.close_near_fades_puffs_and_halos", is_equal_approx(fx.quiet_gain(), XxiFx.CLOSE_MIN) and halos
		and fx.close_faded().size() == 3, "gain %.2f at 3 m" % fx.quiet_gain())
	fx.observe(none)
	h.check("s68.close_forgets_gone_puffs", fx._muzzle_ids.is_empty() and fx._halo_gain.is_empty()
		and fx.quiet_gain() == 1.0, "the records are gone")
	# The layer's own flash: held down near the camera, its peak and its size.
	var flash: XxiFx.Particle = XxiFx.Particle.new()
	flash.kind = XxiFx.P_MUZZLE
	flash.size = 1.0
	flash.colour = Color(0.9, 0.7, 0.3)
	flash.dir = Vector3.RIGHT
	flash.life = XxiFx.MUZZLE_SECONDS
	var full: XxiFx.Batch = XxiFx.Batch.new()
	var held: XxiFx.Batch = XxiFx.Batch.new()
	fx._draw_muzzle(full, flash, 0.0, Vector3.RIGHT, Vector3.FORWARD)
	fx._draw_muzzle(held, flash, 0.0, Vector3.RIGHT, Vector3.FORWARD, 0.6)
	h.check("s68.close_flash_held_down", held.colours[0].r < full.colours[0].r
		and held.verts[1].distance_to(held.verts[0]) < full.verts[1].distance_to(full.verts[0]),
		"%.2f against %.2f" % [held.colours[0].r, full.colours[0].r])
	fx.set_active(false)
	fx.free()
	# The sprite cloud: a hidden record is not drawn; the near muzzle puffs on their own child at the faded level.
	var sprites: BlobSprites = _sprites(PackedStringArray([XxiFx.FLAG]))
	sprites.set_sampling(GraphicsMode.SAMPLING_MIPMAPPED)
	var layer: XxiFx = sprites.get_node("XxiFx") as XxiFx
	var shown: Blob = _blob(2, 50, 1, 8)
	var gone: Blob = _blob(2, 50, 1, 8)
	var near: Blob = _blob(2, 50, 0, 8)
	var cloud: Array[Blob] = [shown, gone, near]
	var _first: int = sprites.rebuild(cloud, Basis.IDENTITY)
	layer._hidden[gone.get_instance_id()] = true
	layer._muted[near.get_instance_id()] = true
	layer._muzzle_ids[near.get_instance_id()] = true
	layer._quiet_gain = 0.5
	# rebuild() lets the layer observe first, which recomputes the gain: the cloud's split is checked by hand.
	var quiet_list: Array[Blob] = [near]
	sprites._draw_quiet(quiet_list, Vector3.RIGHT, Vector3.UP, "XxiQuietNear", XxiFx.MUTE * layer.quiet_gain())
	var child: MeshInstance3D = sprites.get_node_or_null("XxiQuietNear") as MeshInstance3D
	var level: Color = (child.material_override as StandardMaterial3D).albedo_color if child != null else Color.BLACK
	h.check("s68.cloud_near_puffs_child", child != null and is_equal_approx(level.r, XxiFx.MUTE * 0.5),
		"%s" % [level])
	layer._quiet_gain = 1.0
	layer._muzzle_ids.clear()
	layer._muted.clear()
	var drawn: int = sprites.rebuild(cloud, Basis.IDENTITY)
	h.check("s68.cloud_leaves_hidden_out", drawn == 2 and layer.hidden_sprites().has(gone.get_instance_id()),
		"%d of 3 drawn" % drawn)
	sprites.set_sampling(GraphicsMode.SAMPLING_NEAREST)
	sprites.free()


## Sprint 68: with the four new parts off, a node draws nothing of theirs and its third generator never moves.
func _sprint68_parts_off(h: TestHarness) -> void:
	var fx: XxiFx = _fx()
	_sprint68_off(fx)
	var models: BlobModels = BlobModels.new()
	models.setup({}, {}, {} as Dictionary[String, int])
	fx._models = models
	fx.set_active(true)
	var state: int = fx._rng3.get_state()
	fx.play(_event(XxiFx.HIT_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	fx.play(_event(XxiFx.DEATH_BLOOD, Vector3(9600.0, 6400.0, 2000.0)))
	var none: Array[Blob] = []
	fx.observe(none)
	var born: Array[Blob] = [Blob.make({"class_id": 0, "kind": XxiFx.TRACER_KIND, "life": 1, "x": 16000,
		"y": 6400, "z": 1600, "vx": -2240})]
	fx.observe(born)
	var ours: int = 0
	for p: XxiFx.Particle in fx._particles:
		if p.kind >= XxiFx.P_TRACER:
			ours += 1
	h.check("s68.parts_off_draw_nothing_of_theirs", ours == 0 and fx._rng3.get_state() == state
		and fx._shots.is_empty() and fx._wounds.is_empty() and fx.hidden_sprites().is_empty()
		and not models.is_hidden("A_LINE5.3DI"), "%d particles of theirs" % ours)
	fx.set_active(false)
	fx.free()
	models.free()


## A node with both sprint 67 parts off that has played `event` and one creature hit (the iteration-3 reference).
func _fx_after(event: XxiFx.Event) -> XxiFx:
	var fx: XxiFx = _fx()
	fx.blood_cards = false
	fx.muzzle_flash = false
	_sprint68_off(fx)
	fx.set_active(true)
	fx.play(event)
	fx.play(_event(XxiFx.HIT_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	return fx


## Sprint 80: the five new parts (qa/sprint80/NOTES.md). `fxreach`: the drawn size of the sparks, cores, drops and
## tracer grows with the camera's distance (1 near, bounded far); `fxglow`: a light on the floor at a round's muzzle,
## a round's impact, a hit and a death, and the creature events' pulses stronger and on the bodies; `fxburst`: a hit's
## jets thrown away from the shooter, a death's flash, chunks and stain; `fxtrail`: a tracer's afterglow along its
## whole path once its head is home; `fxnear`: the game's muzzle puffs gone at the closest zoom, the layer's flash
## fuller there. All off with `--xxi-off=`, leaving sprint 68's draws value for value.
func _sprint80(h: TestHarness) -> void:
	var names: PackedStringArray = PackedStringArray([XxiFx.OFF_REACH, XxiFx.OFF_GLOW, XxiFx.OFF_BURST,
		XxiFx.OFF_TRAIL, XxiFx.OFF_NEAR])
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=" + ",".join(names)]))
	var off_names: PackedStringArray = parsed["off"]
	var known: bool = true
	for name: String in names:
		known = known and off_names.has(name) and XxiLighting.OFF_PARTS.has(name)
	h.check("s80.off_names_known", known, "--xxi-off=%s" % ",".join(names))
	var unnamed: XxiFx = XxiFx.new()
	unnamed.setup(PackedStringArray())
	var named: XxiFx = XxiFx.new()
	named.setup(PackedStringArray(["--xxi-off=" + ",".join(names)]))
	h.check("s80.parts_read_from_the_arguments", unnamed.reach_scale and unnamed.floor_glow and unnamed.hit_burst
		and unnamed.tracer_trail and unnamed.near_flash and not named.reach_scale and not named.floor_glow
		and not named.hit_burst and not named.tracer_trail and not named.near_flash and named.impacts
		and named.tracers and named.muzzle_flash, "on unless --xxi-off= names them")
	unnamed.free()
	named.free()
	# fxreach: 1 up to REACH_NEAR metres from the camera, REACH_MAX from REACH_FAR, rising between.
	h.check("s80.reach_level", XxiFx.reach_level(2.0) == 1.0 and XxiFx.reach_level(XxiFx.REACH_NEAR) == 1.0
		and is_equal_approx(XxiFx.reach_level(XxiFx.REACH_FAR), XxiFx.REACH_MAX)
		and is_equal_approx(XxiFx.reach_level(100.0), XxiFx.REACH_MAX)
		and XxiFx.reach_level((XxiFx.REACH_NEAR + XxiFx.REACH_FAR) * 0.5) > 1.0, "1 near, bounded far")
	var grows: XxiFx = _fx()
	var fixed: XxiFx = _fx()
	fixed.reach_scale = false
	var near_w: float = _flash_width(grows, 3.0)
	var far_w: float = _flash_width(grows, 40.0)
	h.check("s80.reach_drawn_far_larger_near_the_same", near_w > 0.0
		and is_equal_approx(near_w, _flash_width(fixed, 3.0)) and is_equal_approx(far_w, near_w * sqrt(XxiFx.REACH_MAX))
		and is_equal_approx(_flash_width(fixed, 40.0), near_w), "%.3f m near, %.3f m far" % [near_w, far_w])
	grows.free()
	fixed.free()
	# fxreach near the camera changes nothing: a hit and a death (drops, sparks, cores, spurts, jets, fragments,
	# mists) drawn from 3 m with the part on and off, vertex for vertex.
	var reach_on: XxiFx = _fx()
	var reach_off: XxiFx = _fx()
	reach_off.reach_scale = false
	var drawn: Array[Array] = []
	for f: XxiFx in [reach_on, reach_off]:
		f.set_active(true)
		f.play(_event(XxiFx.HIT_BLOOD, Vector3(7200.0, 6400.0, 2000.0)))
		f.play(_event(XxiFx.DEATH_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
		f._step(0.05)
		f._fx_mesh.clear_surfaces()
		f._draw_particles(Basis.IDENTITY, WorldSpace.to_godot(6400, 6400, 2000) + Vector3(0.0, 3.0, 0.0))
		var verts: Array = []
		for i: int in range(f._fx_mesh.get_surface_count()):
			verts.append(f._fx_mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		drawn.append(verts)
	var near_on: Array = drawn[0]
	var near_off: Array = drawn[1]
	h.check("s80.reach_near_draws_exactly_as_off", near_on == near_off and not near_on.is_empty(),
		"%d surfaces" % near_on.size())
	reach_on.free()
	reach_off.free()
	# fxglow and fxburst: a round, a hit and a death, against a node with sprint 80's parts off.
	var atlas: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	var lights_on: EffectLights = EffectLights.new()
	lights_on.setup(atlas, {})
	var lights_off: EffectLights = EffectLights.new()
	lights_off.setup(atlas, {})
	var on: XxiFx = _fx_with(false, lights_on)
	var bare: XxiFx = _fx_with(false, lights_off)
	# Sprint 81's parts off on both: these checks are sprint 80's own (see [method _sprint81]).
	_sprint81_off(on)
	_sprint80_off(bare)
	var casing: XxiFx.Event = XxiFx.Event.new()
	casing.type = XxiFx.CASING
	casing.pos = Vector3(12800.0, 6400.0, 1600.0)
	casing.vel = Vector3(100.0, 0.0, 400.0)
	casing.delay = 4
	# The round leaves from engine x 12800 and the hit lies at 7200: the shooter is on +x, its jets leave towards -x
	# (the muzzle gives the side, [method XxiFx._from_shooter]).
	for f: XxiFx in [on, bare]:
		f.set_active(true)
		f.play(casing)
		f.play(_event(XxiFx.HIT_BLOOD, Vector3(7200.0, 6400.0, 2000.0)))
	var grounds: Array[XxiFx.Particle] = []
	var jets: Array[XxiFx.Particle] = []
	for p: XxiFx.Particle in on._particles:
		if p.kind == XxiFx.P_GROUND:
			grounds.append(p)
		elif p.kind == XxiFx.P_JET:
			jets.append(p)
	var muzzle_lit: bool = false
	var hit_lit: bool = false
	for g: XxiFx.Particle in grounds:
		muzzle_lit = muzzle_lit or (is_equal_approx(g.delay, 0.2) and is_equal_approx(g.pos.y, 0.0))
		hit_lit = hit_lit or (g.delay == 0.0 and is_equal_approx(g.pos.y, 0.0) and g.size >= XxiFx.GLOW_HIT.x)
	h.check("s80.glow_on_the_floor_at_the_muzzle_and_the_hit", grounds.size() == 2 and muzzle_lit and hit_lit,
		"%d floor lights" % grounds.size())
	var on_last: XxiFx.Pulse = on._pulses[on._pulses.size() - 1] if not on._pulses.is_empty() else null
	var bare_last: XxiFx.Pulse = bare._pulses[bare._pulses.size() - 1] if not bare._pulses.is_empty() else null
	h.check("s80.glow_hit_pulse_stronger_and_on_the_bodies", on_last != null and bare_last != null
		and is_equal_approx(on_last.body, XxiFx.GLOW_PULSE_BODY) and is_equal_approx(bare_last.body, XxiFx.PULSE_BODY)
		and on_last.colour.r > bare_last.colour.r, "%s" % [[on_last.body, bare_last.body, on_last.colour.r,
		bare_last.colour.r] if on_last != null and bare_last != null else "no pulse"])
	var away: bool = jets.size() == XxiFx.JET_COUNT
	for j: XxiFx.Particle in jets:
		away = away and j.vel.x < 0.0 and Vector2(j.vel.x, j.vel.z).length() > 6.0
	h.check("s80.burst_jets_away_from_the_shooter", away, "%d jets" % jets.size())
	var marks_before: Array[int] = [on.counts().x, bare.counts().x]
	for f: XxiFx in [on, bare]:
		f.play(_event(XxiFx.DEATH_BLOOD, Vector3(9600.0, 6400.0, 2000.0)))
	var death_lights: int = 0
	var flashes: int = 0
	for p: XxiFx.Particle in on._particles:
		if p.kind == XxiFx.P_GROUND and p.size >= XxiFx.GLOW_DEATH.x:
			death_lights += 1
		elif p.kind == XxiFx.P_FLASH and is_equal_approx(p.size, XxiFx.BURST_FLASH):
			flashes += 1
	h.check("s80.burst_death_flash_light_and_stain", death_lights == 1 and flashes == 1
		and on.counts().x - marks_before[0] == bare.counts().x - marks_before[1] + 1,
		"%d death lights, %d flashes, marks +%d against +%d" % [death_lights, flashes, on.counts().x - marks_before[0],
		bare.counts().x - marks_before[1]])
	# Sprint 68's draws may differ in number: `fxburst` hands its spray the shooter's side from the muzzle, and a
	# death with no side draws one more value there. Iteration 3 and sprint 67 draw exactly what they drew.
	h.equal("s80.earlier_generators_untouched", [on._rng.get_state(), on._rng2.get_state()],
		[bare._rng.get_state(), bare._rng2.get_state()], "iteration 3 and sprint 67 draw what they drew")
	for _i: int in range(180):
		on._step(1.0 / 60.0)
	var left: int = 0
	for p: XxiFx.Particle in on._particles:
		if p.kind >= XxiFx.P_GROUND:
			left += 1
	h.equal("s80.all_settles", left, 0, "nothing of sprint 80's left in the air after 3 s")
	for f: XxiFx in [on, bare]:
		f.set_active(false)
		f.free()
	lights_on.free()
	lights_off.free()
	# fxtrail: an afterglow along the whole path, from where the head arrives.
	var trail: XxiFx = _fx()
	trail.set_active(true)
	var none: Array[Blob] = []
	trail.observe(none)
	var shot: Array[Blob] = [Blob.make({"class_id": 0, "kind": XxiFx.TRACER_KIND, "life": 2, "delay": 2,
		"x": 16000, "y": 6400, "z": 1600, "vx": -2240})]
	trail.observe(shot)
	var after: XxiFx.Particle = null
	for p: XxiFx.Particle in trail._particles:
		if p.kind == XxiFx.P_AFTER:
			after = p
	h.check("s80.trail_afterglow_once_the_head_is_home", after != null and is_equal_approx(after.delay, 0.1 + 0.1)
		and after.pos.is_equal_approx(WorldSpace.to_godot(16000 - 2 * 2240, 6400, 1600))
		and after.origin.is_equal_approx(WorldSpace.to_godot(16000 + 2240, 6400, 1600)),
		"%s" % [[after.delay, after.origin, after.pos] if after != null else "none"])
	trail._step(0.25)
	trail._fx_mesh.clear_surfaces()
	trail._draw_particles(Basis.IDENTITY)
	h.check("s80.trail_drawn", trail._fx_mesh.get_surface_count() > 0, "a glow surface")
	trail.set_active(false)
	trail.free()
	# fxnear: the game's puffs gone near the camera (halos too), nothing changed far; the flash fuller near.
	var near: XxiFx = _fx()
	near.set_active(true)
	var burst: Array[Blob] = [Blob.make({"class_id": 0, "kind": XxiFx.CASE_KIND, "life": XxiFx.CASE_LIFE,
		"x": 3200, "y": 6400, "z": 1600, "vx": 100, "vz": 300})]
	for i: int in range(3):
		burst.append(Blob.make({"class_id": 2, "kind": XxiFx.LARGE_KIND, "rot_x": XxiFx.MUZZLE_BOB_ROW,
			"aux": XxiFx.MUZZLE_BOB_AUX, "life": 8, "x": 3200 + i * 30, "y": 6400, "z": 1600}))
	near.observe(none)
	near.observe(burst)
	var at: Vector3 = WorldSpace.to_godot(3200, 6400, 1600)
	near._close_gain(burst, at + Vector3(0.0, 30.0, 0.0))
	var far_ok: bool = near.quiet_gain() == 1.0 and near._halo_gain.is_empty()
	near._close_gain(burst, at + Vector3(0.0, 3.0, 0.0))
	var gone: bool = near._halo_gain.size() == 3
	for id: int in near._halo_gain.keys():
		gone = gone and DictRead.as_float(near._halo_gain[id]) == 0.0
	h.check("s80.near_puffs_and_halos_gone", far_ok and near.quiet_gain() == 0.0 and gone,
		"gain %.2f at 3 m" % near.quiet_gain())
	var flash: XxiFx.Particle = XxiFx.Particle.new()
	flash.kind = XxiFx.P_MUZZLE
	flash.size = 1.0
	flash.colour = Color(0.9, 0.7, 0.3)
	flash.dir = Vector3.RIGHT
	flash.life = XxiFx.MUZZLE_SECONDS
	var thin: XxiFx.Batch = XxiFx.Batch.new()
	var full: XxiFx.Batch = XxiFx.Batch.new()
	near._draw_muzzle(thin, flash, 0.0, Vector3.RIGHT, Vector3.FORWARD, 0.8)
	near._draw_muzzle(full, flash, 0.0, Vector3.RIGHT, Vector3.FORWARD, 0.8, 1.0)
	h.check("s80.near_flash_fuller", full.verts.size() > thin.verts.size(), "%d against %d vertices"
		% [full.verts.size(), thin.verts.size()])
	near.set_active(false)
	near.free()
	# With the five parts off: nothing of theirs drawn and their generator never moves.
	var plain: XxiFx = _fx()
	_sprint80_off(plain)
	plain.set_active(true)
	var state: int = plain._rng4.get_state()
	plain.play(casing)
	plain.play(_event(XxiFx.HIT_BLOOD, Vector3(7200.0, 6400.0, 2000.0)))
	plain.play(_event(XxiFx.DEATH_BLOOD, Vector3(9600.0, 6400.0, 2000.0)))
	plain.observe(none)
	plain.observe(shot)
	var ours: int = 0
	for p: XxiFx.Particle in plain._particles:
		if p.kind >= XxiFx.P_GROUND:
			ours += 1
	h.check("s80.parts_off_draw_nothing_of_theirs", ours == 0 and plain._rng4.get_state() == state,
		"%d particles of theirs" % ours)
	plain.set_active(false)
	plain.free()


## Sprint 80: the drawn width of one flash (0.2 m) seen from `distance` metres, on `fx`.
static func _flash_width(fx: XxiFx, distance: float) -> float:
	fx._particles.clear()
	var _p: XxiFx.Particle = fx._particle(XxiFx.P_FLASH, Vector3.ZERO, Vector3.ZERO, 1.0, 0.2, Color.WHITE, 0.0, 0.0)
	fx._fx_mesh.clear_surfaces()
	fx._draw_particles(Basis.IDENTITY, Vector3(0.0, 0.0, distance))
	if fx._fx_mesh.get_surface_count() == 0:
		return 0.0
	var arrays: Array = fx._fx_mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	return verts[1].distance_to(verts[0])


## Sprint 81: the three new parts (qa/sprint81/NOTES.md). `fxblank`: a round fired from beside the creature -- a bolt
## from the muzzle, a light on the floor between the bodies, a pulse on both and a spray out of the far side; nothing
## when the shooter stands further off. `fxpeak`: the death's flash drawn no larger than thrown far off (the same
## near). `fxrest`: the death's chunks leave fragments lying and its blood in the floor is formed. All off with
## `--xxi-off=`, leaving sprint 80's draws value for value.
func _sprint81(h: TestHarness) -> void:
	var names: PackedStringArray = PackedStringArray([XxiFx.OFF_BLANK, XxiFx.OFF_PEAK, XxiFx.OFF_REST])
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=" + ",".join(names)]))
	var off_names: PackedStringArray = parsed["off"]
	var known: bool = true
	for name: String in names:
		known = known and off_names.has(name) and XxiLighting.OFF_PARTS.has(name)
	h.check("s81.off_names_known", known, "--xxi-off=%s" % ",".join(names))
	var unnamed: XxiFx = XxiFx.new()
	unnamed.setup(PackedStringArray())
	var named: XxiFx = XxiFx.new()
	named.setup(PackedStringArray(["--xxi-off=" + ",".join(names)]))
	h.check("s81.parts_read_from_the_arguments", unnamed.point_blank and unnamed.peak_cap and unnamed.rest_form
		and not named.point_blank and not named.peak_cap and not named.rest_form and named.hit_burst
		and named.reach_scale and named.tracer_trail, "on unless --xxi-off= names them")
	unnamed.free()
	named.free()
	# fxblank: a round leaves from engine x 9600 heading -x and the creature is hit in the next cell (x 6400): point
	# blank. From x 16000 (more than a cell further) it is not.
	var atlas: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	var lights_near: EffectLights = EffectLights.new()
	lights_near.setup(atlas, {})
	var lights_far: EffectLights = EffectLights.new()
	lights_far.setup(atlas, {})
	var near: XxiFx = _fx_with(false, lights_near)
	var far: XxiFx = _fx_with(false, lights_far)
	for f: XxiFx in [near, far]:
		var casing: XxiFx.Event = XxiFx.Event.new()
		casing.type = XxiFx.CASING
		casing.pos = Vector3(9600.0 if f == near else 16000.0, 6400.0, 1600.0)
		casing.vel = Vector3(0.0, 400.0, 300.0)
		f.set_active(true)
		f.play(casing)
		f.play(_event(XxiFx.HIT_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	var centre: Vector3 = WorldSpace.to_godot(6400, 6400, 0)
	var bolts: Array[XxiFx.Particle] = []
	var bridges: int = 0
	var out: int = 0
	var plumes: int = 0
	for p: XxiFx.Particle in near._particles:
		if p.kind == XxiFx.P_BOLT:
			bolts.append(p)
		elif p.kind == XxiFx.P_BRIDGE:
			bridges += 1
		elif p.kind == XxiFx.P_DROP and p.pos.x < centre.x - 0.7 and p.vel.x < -3.0:
			out += 1
		elif p.kind == XxiFx.P_SPURT and p.pos.x < centre.x - 0.7 and p.vel.x < 0.0:
			plumes += 1
	var shared: bool = false
	for pulse: XxiFx.Pulse in near._pulses:
		shared = shared or is_equal_approx(pulse.body, XxiFx.BLANK_PULSE_BODY)
	var far_blank: int = 0
	for p: XxiFx.Particle in far._particles:
		if p.kind == XxiFx.P_BOLT or p.kind == XxiFx.P_BRIDGE:
			far_blank += 1
	var bolt_ok: bool = bolts.size() == 1 and bolts[0].origin.x > bolts[0].pos.x and bolts[0].pos.x > centre.x
	h.check("s81.blank_bolt_floor_light_and_shared_pulse", bolt_ok and bridges == 1 and shared and far_blank == 0,
		"%d bolts, %d floor lights, shared pulse %s, %d when further off" % [bolts.size(), bridges, shared, far_blank])
	h.check("s81.blank_spray_out_of_the_far_side", out == XxiFx.BLANK_DROPS and plumes == 3,
		"%d fast drops and %d plumes past the body" % [out, plumes])
	# The bolt and the floor light are drawn (a frame later), as glow quads.
	near._step(1.0 / 60.0)
	var drawn_before: int = 0
	var kept: Array[XxiFx.Particle] = near._particles.duplicate()
	var only: Array[XxiFx.Particle] = []
	for p: XxiFx.Particle in kept:
		if p.kind == XxiFx.P_BOLT or p.kind == XxiFx.P_BRIDGE:
			only.append(p)
	near._particles = only
	near._fx_mesh.clear_surfaces()
	near._draw_particles(Basis.IDENTITY, centre + Vector3(0.0, 14.0, 6.0))
	for i: int in range(near._fx_mesh.get_surface_count()):
		drawn_before += near._fx_mesh.surface_get_array_len(i)
	near._particles = kept
	h.check("s81.blank_bolt_and_floor_light_drawn", only.size() == 2 and drawn_before == 6 * 4,
		"%d vertices (the bolt's glow, line and star and the floor light: 4 quads)" % drawn_before)
	# The earlier generators draw exactly what they draw with the part off.
	var plain_near: XxiFx = _fx_with(false)
	_sprint81_off(plain_near)
	var mirror: XxiFx = _fx_with(false)
	for f: XxiFx in [plain_near, mirror]:
		var round_at: XxiFx.Event = XxiFx.Event.new()
		round_at.type = XxiFx.CASING
		round_at.pos = Vector3(9600.0, 6400.0, 1600.0)
		round_at.vel = Vector3(0.0, 400.0, 300.0)
		f.set_active(true)
		f.play(round_at)
		f.play(_event(XxiFx.HIT_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
		f.play(_event(XxiFx.DEATH_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	h.equal("s81.earlier_generators_untouched", [mirror._rng.get_state(), mirror._rng2.get_state(),
		mirror._rng3.get_state(), mirror._rng4.get_state()], [plain_near._rng.get_state(), plain_near._rng2.get_state(),
		plain_near._rng3.get_state(), plain_near._rng4.get_state()], "iteration 3 and sprints 67, 68, 80 draw what they drew")
	# A death at point blank: the round's path and the floor between, no shared pulse and no spray of its own.
	var bolts_d: int = 0
	var spray_d: int = 0
	for p: XxiFx.Particle in mirror._particles:
		if p.kind == XxiFx.P_BOLT or p.kind == XxiFx.P_BRIDGE:
			bolts_d += 1
		elif p.kind == XxiFx.P_SPURT and p.pos.x < centre.x - 0.7:
			spray_d += 1
	h.check("s81.blank_death_path_only", bolts_d == 4 and spray_d == 3,
		"%d bolts and floor lights (2 a shot), %d far-side plumes (the hit's only)" % [bolts_d, spray_d])
	for f: XxiFx in [plain_near, mirror]:
		f.set_active(false)
		f.free()
	for f: XxiFx in [near, far]:
		f.set_active(false)
		f.free()
	lights_near.free()
	lights_far.free()
	# fxpeak: the death's flash drawn no larger than thrown far off, and as without the cap near.
	var capped: XxiFx = _fx()
	var plain: XxiFx = _fx()
	plain.peak_cap = false
	var widths: Array[float] = []
	for f: XxiFx in [capped, plain]:
		f.set_active(true)
		f.play(_event(XxiFx.DEATH_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
		for d: float in [3.0, 40.0]:
			widths.append(_widest_flash(f, d))
	h.check("s81.peak_death_flash_capped_far_same_near", widths[0] > 0.0 and is_equal_approx(widths[0], widths[2])
		and widths[1] < widths[3] - 0.05 and is_equal_approx(widths[1], widths[0]),
		"near %.2f / %.2f m, far %.2f / %.2f m" % [widths[0], widths[2], widths[1], widths[3]])
	for f: XxiFx in [capped, plain]:
		f.set_active(false)
		f.free()
	# fxrest: the death leaves fragments lying where its chunks land and in the pile, and its blood in the floor formed.
	var rest: XxiFx = _fx_with(true)
	var bare: XxiFx = _fx_with(true)
	bare.rest_form = false
	for f: XxiFx in [rest, bare]:
		f.set_active(true)
		f.play(_event(XxiFx.DEATH_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
		for _i: int in range(180):
			f._step(1.0 / 60.0)
	var lumps: Array[int] = [0, 0]
	var formed: Array[int] = [0, 0]
	for i: int in range(2):
		var f: XxiFx = rest if i == 0 else bare
		for mark: XxiFx.Mark in f._marks:
			if mark.kind == XxiFx.M_LUMP:
				lumps[i] += 1
			if f._in_floor(mark) and mark.form > 0.5:
				formed[i] += 1
	h.check("s81.rest_fragments_lie_and_the_stain_is_formed", lumps[0] >= XxiFx.REST_PILE + 2 and lumps[1] == 0
		and formed[0] >= 3 and formed[1] == 0, "fragments %d / %d, formed stains %d / %d" % [lumps[0], lumps[1],
		formed[0], formed[1]])
	var left: int = 0
	for p: XxiFx.Particle in rest._particles:
		if p.kind >= XxiFx.P_BOLT:
			left += 1
	h.equal("s81.all_settles", left, 0, "nothing of sprint 81's left in the air after 3 s")
	# The floor's table carries the form (row 3, z), and the age clock's rewrite of column 0 keeps it.
	rest._pools_dirty = true
	rest._publish_pools()
	var head: Color = rest._pool_image.get_pixel(0, 3)
	var table_form: bool = (rest.floor_pools() > 0 and is_equal_approx(head.b, 1.0) and head.a == 1.0
		and is_equal_approx(head.g, rest._age_clock()))
	rest._publish_pools()
	table_form = table_form and is_equal_approx(rest._pool_image.get_pixel(0, 3).b, 1.0)
	bare._pools_dirty = true
	bare._publish_pools()
	h.check("s81.rest_form_in_the_floor_table", table_form and bare._pool_image.get_pixel(0, 3).b == 0.0
		and bare._pool_image.get_pixel(0, 3).a == 0.0,
		"row 3 z %.1f (and %.1f without the part)" % [head.b, bare._pool_image.get_pixel(0, 3).b])
	for f: XxiFx in [rest, bare]:
		f.set_active(false)
		f.free()
	# With the three parts off: nothing of theirs, and their generator never moves.
	var off: XxiFx = _fx_with(true)
	_sprint81_off(off)
	off.set_active(true)
	var state: int = off._rng5.get_state()
	var round_near: XxiFx.Event = XxiFx.Event.new()
	round_near.type = XxiFx.CASING
	round_near.pos = Vector3(9600.0, 6400.0, 1600.0)
	round_near.vel = Vector3(0.0, 400.0, 300.0)
	off.play(round_near)
	off.play(_event(XxiFx.HIT_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	off.play(_event(XxiFx.DEATH_BLOOD, Vector3(6400.0, 6400.0, 2000.0)))
	for _i: int in range(180):
		off._step(1.0 / 60.0)
	var theirs: int = 0
	for p: XxiFx.Particle in off._particles:
		if p.kind >= XxiFx.P_BOLT or p.cap > 0.0 or p.rest != null:
			theirs += 1
	for mark: XxiFx.Mark in off._marks:
		if mark.kind == XxiFx.M_LUMP or mark.form != 0.0:
			theirs += 1
	h.check("s81.parts_off_draw_nothing_of_theirs", theirs == 0 and off._rng5.get_state() == state,
		"%d of theirs" % theirs)
	off.set_active(false)
	off.free()


## Sprint 81: the widest flash (`P_FLASH`, as just thrown) of `fx` drawn from `distance` metres (along +z).
static func _widest_flash(fx: XxiFx, distance: float) -> float:
	var widest: float = 0.0
	var all: Array[XxiFx.Particle] = fx._particles.duplicate()
	for p: XxiFx.Particle in all:
		if p.kind != XxiFx.P_FLASH or p.age < 0.0:
			continue
		var only: Array[XxiFx.Particle] = [p]
		fx._particles = only
		fx._fx_mesh.clear_surfaces()
		fx._draw_particles(Basis.IDENTITY, p.pos + Vector3(0.0, 0.0, distance))
		if fx._fx_mesh.get_surface_count() > 0:
			var verts: PackedVector3Array = fx._fx_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			widest = maxf(widest, verts[1].distance_to(verts[0]))
	fx._particles = all
	return widest
