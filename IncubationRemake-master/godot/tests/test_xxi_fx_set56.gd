extends TestSuite

## Oracle boundary: specification-only. Sprint 335: the lasers and the plasma weapons of the `--xxi-fx` layer
## ([XxiBeams], `--xxi-off=fxset56`): what is recognised from the creators' own records, that the part is off
## with its name, and that nothing it draws outlives the records it stands for.

const BEAM: String = "A_LASERG.3DI"


func run(h: TestHarness) -> void:
	h.begin("xxi_fx_set56", TestHarness.ORACLE_SPEC)
	_recognition(h)
	_gate(h)
	_lifetime(h)
	_follow_ups(h)


static func _names(model: String) -> Callable:
	return func(_blob: Blob) -> String: return model


static func _join(a: Array[Blob], b: Array) -> Array[Blob]:
	var out: Array[Blob] = []
	out.append_array(a)
	for blob: Blob in b:
		out.append(blob)
	return out


static func _row(model_kind: int, life: int, count: int, step: int, extra: Dictionary = {}) -> Array[Blob]:
	var out: Array[Blob] = []
	for i: int in count:
		var fields: Dictionary = {"class_id": 0, "kind": model_kind, "life": life, "x": 3200 + i * step,
			"y": 3200, "z": 1600}
		fields.merge(extra, true)
		out.append(Blob.make(fields))
	return out


func _recognition(h: TestHarness) -> void:
	var green: Array[Blob] = _row(XxiBeams.LASERG_KIND, XxiBeams.LASERG_LIFE, 6, 2400)
	var found: Array[XxiBeams.Feature] = XxiBeams.classify(green, _names(BEAM))
	h.equal("s335.green_beam", [found.size(), found[0].type, found[0].ticks], [1, XxiBeams.GREEN, 4],
		"six dots of A_LASERG are one beam of the dots' life")
	h.equal("s335.green_ends", [found[0].origin.x, found[0].end.x], [3200.0, 3200.0 + 5.0 * 2400.0],
		"from the first record of the creator to the far one")
	h.equal("s335.wrong_model_is_none", XxiBeams.classify(green, _names("A_BLIZ02.3DI")).size(), 0,
		"kind and life alone are not a beam")
	var spark: Array[Blob] = _row(XxiBeams.SPARK_KIND, 9, 50, 0, {"vz": 100})
	var struck: Array[XxiBeams.Feature] = XxiBeams.classify(_join(green, spark), func(blob: Blob) -> String:
		return "A_SPARK.3DI" if blob.kind == XxiBeams.SPARK_KIND else BEAM)
	var strike: Array[int] = []
	for one: XxiBeams.Feature in struck:
		strike.append(one.type)
	h.check("s335.strike_alongside", strike.has(XxiBeams.STRIKE) and strike.has(XxiBeams.GREEN), "50 sparks of one spot")
	h.equal("s335.beam_ends_on_its_strike", struck[0].end.x, 3200.0,
		"the end of the row the sparks stand on is the beam's end")
	h.equal("s335.few_sparks_are_no_strike", XxiBeams.classify(_row(XxiBeams.SPARK_KIND, 9, 3, 0), _names("A_SPARK.3DI")).size(),
		0, "fewer than a strike")
	var barrier: Array[Blob] = []
	for level: int in 3:
		barrier.append_array(_row(XxiBeams.LASERG_KIND, XxiBeams.BARRIER_LIFE, 5, 3200, {"z": 1600 + level * 800}))
	var fence: Array[XxiBeams.Feature] = XxiBeams.classify(barrier, _names(BEAM))
	h.equal("s335.barrier_three_rows", [fence.size(), fence[0].type, fence[0].ticks], [3, XxiBeams.BARRIER, 9],
		"three heights, three beams")
	var bolts: Array[Blob] = []
	for i: int in 6:
		bolts.append(Blob.make({"class_id": 2, "kind": XxiBeams.BOLT_KIND, "life": 3, "x": 3200 + i * 480,
			"y": 3200, "z": 1600, "vx": 3200}))
	var lead: Blob = Blob.make({"class_id": 2, "kind": XxiBeams.BOLT_LEAD_KIND, "life": 3, "x": 3200 + 6 * 480,
		"y": 3200, "z": 1600, "vx": 3200})
	var bolt: Array[XxiBeams.Feature] = XxiBeams.classify(_join(bolts, [lead]), _names(""))
	h.equal("s335.bolt", [bolt.size(), bolt[0].type, bolt[0].origin.x, bolt[0].end.x, bolt[0].ticks],
		[1, XxiBeams.BOLT, 3200.0, 3200.0 + 6.0 * 480.0 + 3.0 * 3200.0, 3], "from the muzzle to where the lead lands")
	var dots: Array[Blob] = []
	for i: int in 30:
		dots.append(Blob.make({"class_id": 2, "kind": XxiBeams.DOTS_KIND, "life": 20, "x": 3200 + i * 320, "y": 3200,
			"z": 1600, "delay": i / 5}))
	var tail: Blob = Blob.make({"class_id": 2, "kind": XxiBeams.DOTS_TAIL_KIND, "life": 20, "x": 3200 + 30 * 320,
		"y": 3200, "z": 1600, "delay": 6})
	var grown: Array[XxiBeams.Feature] = XxiBeams.classify(_join(dots, [tail]), _names(""))
	h.equal("s335.growing_beam", [grown.size(), grown[0].type, grown[0].ticks, grown[0].spread],
		[1, XxiBeams.DOTS, 26, 6], "the last dot's delay and life")
	var heads: Array[Blob] = _row(XxiBeams.PLASMA_HEAD_KIND, 1, 3, 0, {"vx": 4800})
	var trail: Array[Blob] = _row(XxiBeams.PLASMA_TRAIL_KIND, 10, 6, 2400)
	var plasma: Array[XxiBeams.Feature] = XxiBeams.classify(_join(heads, trail), func(blob: Blob) -> String:
		return "A_PLSMA1.3DI" if blob.kind == XxiBeams.PLASMA_HEAD_KIND else "A_BLIZ02.3DI")
	h.equal("s335.plasma_beam", [plasma.size(), plasma[0].type, plasma[0].ticks], [1, XxiBeams.PLASMA_BEAM, 10],
		"three heads and the trail")
	var shards: Array[XxiBeams.Feature] = XxiBeams.classify(_row(XxiBeams.CANNON_KIND, XxiBeams.CANNON_LIFE, 2, 0),
		_names("A_BLIZ03.3DI"))
	h.equal("s335.cannon_shards", [shards.size(), shards[0].type, shards[0].ticks], [1, XxiBeams.CANNON, 100],
		"the plasma gun's two shards")
	var hit: Array[XxiBeams.Feature] = XxiBeams.classify(_row(XxiBeams.HIT_KIND, XxiBeams.HIT_LIFE, 1, 0),
		_names("A_PLSMA1.3DI"))
	h.equal("s335.plasma_hit", [hit.size(), hit[0].type], [1, XxiBeams.PLASMA_HIT], "PlasmaExplosion2's flash")
	var embers: Array[XxiBeams.Feature] = XxiBeams.classify(_row(XxiBeams.EMBER_KIND, XxiBeams.EMBER_LIFE, 40, 0),
		_names("A_FUNKE.3DI"))
	h.equal("s335.plasma_embers", [embers.size(), embers[0].type, embers[0].ticks], [1, XxiBeams.EMBERS, 60],
		"PlasmaBallImpact's forty sparks")
	h.equal("s335.the_plasma_sparks_are_not_embers", XxiBeams.classify(_row(0x17, 30, 40, 0), _names("A_FUNKE.3DI")).size(),
		0, "kind 23 is PlasmaSparks, left as the game draws it")


func _gate(h: TestHarness) -> void:
	var off: XxiFx = XxiFx.new()
	off.setup(PackedStringArray(["--xxi-off=fxset56"]))
	h.check("s335.off_part", not off.set56.enabled, "--xxi-off=fxset56 turns the part off")
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=fxset56"]))
	var names: PackedStringArray = parsed["off"]
	h.check("s335.off_name_known", names.has(XxiBeams.OFF) and XxiLighting.OFF_PARTS.has(XxiBeams.OFF), "a known name")
	var on: XxiFx = XxiFx.new()
	on.setup(PackedStringArray())
	h.check("s335.on_by_default", on.set56.enabled and not on.set56.plasma, "lasers on unless named; set 6 parked, off")
	var six: XxiFx = XxiFx.new()
	six.setup(PackedStringArray([XxiBeams.PLASMA_ON_ARG]))
	h.check("s335.set6_on_by_flag", six.set56.plasma, "--xxi-fxset6 turns the parked set 6 on")
	six.free()
	on.setup(PackedStringArray(["--xxi-off=fxexplo", "--xxi-fxset3"]))
	h.check("fx.setup_again", on.get_child_count() == 3 and on._blast == null and not on.explosions)
	# Off: births leave no particle, hide no record.
	var hidden_before: int = off._debris_hidden.size() + off._hidden.size()
	var none: Array[Blob] = []
	off.set56.observe(off, _row(XxiBeams.LASERG_KIND, XxiBeams.LASERG_LIFE, 6, 2400), none)
	h.equal("s335.off_draws_nothing", [off._particles.size(), off._debris_hidden.size() + off._hidden.size()],
		[0, hidden_before], "the 1997 look")
	off.free()
	on.free()


func _fx() -> XxiFx:
	var fx: XxiFx = XxiFx.new()
	fx.setup(PackedStringArray([XxiBeams.PLASMA_ON_ARG]))
	var colours: XxiFx.Colours = XxiFx.Colours.new()
	colours.fire = Color(0.9, 0.5, 0.2, 1.0)
	fx.bind(func(x: int, y: int) -> float: return 0.0 if x >= 0 and y >= 0 and x < 40 and y < 40 else NAN, colours)
	for model: String in ["A_LASERG", "A_BLASER", "A_PLSMA1", "A_BLIZ03", "A_FUNKE"]:
		fx.set56.paint[model] = Color(0.3, 0.9, 0.5, 1.0)
	return fx


## Nothing it draws is born later or lasts longer than the longest of its records (delay included).
func _lifetime(h: TestHarness) -> void:
	var fx: XxiFx = _fx()
	var born: Array[Blob] = []
	born.append_array(_row(XxiBeams.LASERG_KIND, XxiBeams.LASERG_LIFE, 6, 2400))
	born.append_array(_row(XxiBeams.SPARK_KIND, 12, 50, 0, {"vz": 100, "delay": 2}))
	var records: Array[Blob] = born
	var way: Callable = func(blob: Blob) -> String:
		return "A_SPARK.3DI" if blob.kind == XxiBeams.SPARK_KIND else BEAM
	var longest: float = 0.0
	for blob: Blob in records:
		longest = maxf(longest, float(blob.delay + blob.life) / XxiBeams.TICKS_PER_SECOND)
	for feature: XxiBeams.Feature in XxiBeams.classify(records, way):
		fx.set56.play(fx, feature)
	var latest: float = 0.0
	var seen: int = 0
	for p: XxiFx.Particle in fx._particles:
		if p.kind == XxiBeams.P_BEAM:
			seen += 1
			latest = maxf(latest, p.delay + p.life)
	h.check("s335.drew_something", seen > 12, "a beam, flares and sparks: %d" % seen)
	h.check("s335.no_longer_than_the_records", latest <= longest + 0.0001,
		"%.3f s against the records' %.3f s" % [latest, longest])
	h.check("s335.records_left_out", fx._debris_hidden.size() >= 56, "the dots and the sparks go from the picture")
	h.equal("s335.played", [fx.set56.played[XxiBeams.GREEN], fx.set56.played[XxiBeams.STRIKE]], [1, 1], "one each")
	# Plasma gun's impact and the plasma ball's embers.
	var fy: XxiFx = _fx()
	var many: Array[Blob] = _row(XxiBeams.EMBER_KIND, XxiBeams.EMBER_LIFE, 40, 0, {"vz": 300, "vx": 100})
	for feature: XxiBeams.Feature in XxiBeams.classify(many, _names("A_FUNKE.3DI")):
		fy.set56.play(fy, feature)
	var latest2: float = 0.0
	for p: XxiFx.Particle in fy._particles:
		if p.kind == XxiBeams.P_BEAM:
			latest2 = maxf(latest2, p.delay + p.life)
	h.check("s335.embers_no_longer_than_the_records", latest2 > 0.0 and latest2 <= float(XxiBeams.EMBER_LIFE) / 20.0 + 0.0001,
		"%.3f s against 3 s" % latest2)
	# Drawing the particles runs through the layer's own batch, whatever the style.
	var added: XxiFx.Batch = XxiFx.Batch.new()
	for p: XxiFx.Particle in fx._particles + fy._particles:
		if p.kind == XxiBeams.P_BEAM and p.delay <= 0.0:
			p.age = p.life * 0.3
			fx.set56.draw(added, p, 0.3, Vector3.RIGHT, Vector3.FORWARD, 1.0)
	h.check("s335.draws_quads", added.verts.size() > 0 and added.verts.size() % 6 == 0, "%d vertices" % added.verts.size())
	fx.free()
	fy.free()


## Sprint 337 code-auditor follow-ups: the parked set 6 reads no page, the switch-on frame plays nothing, a missing
## fire colour warns under its own key.
func _follow_ups(h: TestHarness) -> void:
	var none: Array[Blob] = []
	var quiet: XxiFx = XxiFx.new()
	quiet.setup(PackedStringArray())
	quiet.set56.observe(quiet, none, none)
	h.check("s337.prime_reads_lasers", quiet.set56.paint.has("A_LASERG") and quiet.set56.paint.has("A_BLASER"),
		"the laser pages are read on the first frame")
	h.check("s337.prime_skips_plasma", not (quiet.set56.paint.has("A_PLSMA1") or quiet.set56.paint.has("A_BLIZ03")
		or quiet.set56.paint.has("A_FUNKE")), "plasma off: colour_of is not asked for the set 6 pages")
	quiet.free()
	var six: XxiFx = XxiFx.new()
	six.setup(PackedStringArray([XxiBeams.PLASMA_ON_ARG]))
	six.set56.observe(six, none, none)
	h.check("s337.prime_plasma_on", six.set56.paint.has("A_PLSMA1") and six.set56.paint.has("A_BLIZ03")
		and six.set56.paint.has("A_FUNKE"), "plasma on: all five pages are read")
	six.free()
	# A pool already holding laser bolts when the layer is switched on plays nothing; a bolt born the frame after does.
	var fx: XxiFx = XxiFx.new()
	fx.setup(PackedStringArray())
	var colours: XxiFx.Colours = XxiFx.Colours.new()
	colours.fire = Color(0.9, 0.5, 0.2, 1.0)
	fx.bind(func(x: int, y: int) -> float: return 0.0 if x >= 0 and y >= 0 and x < 40 and y < 40 else NAN, colours)
	for model: String in ["A_LASERG", "A_BLASER"]:
		fx.set56.paint[model] = Color(0.3, 0.9, 0.5, 1.0)
	fx.set56.paint["tile0,0"] = Color(0.3, 0.9, 0.5, 1.0)
	var held: Array[Blob] = _bolts(3200)
	fx.set_active(true)
	fx.observe(held)
	h.equal("s337.switch_on_frame_plays_nothing", fx.set56.played[XxiBeams.BOLT], 0, "the pool was born while it was off")
	fx.observe(_join(held, _bolts(9600)))
	h.equal("s337.next_frame_plays_new_births", fx.set56.played[XxiBeams.BOLT], 1, "one new bolt after the switch")
	fx.free()
	# No fire colour: the strike still plays, with its own warning key (not the page-colour one).
	var dull: XxiFx = XxiFx.new()
	dull.setup(PackedStringArray())
	dull.bind(func(_x: int, _y: int) -> float: return 0.0, XxiFx.Colours.new())
	var sparks: Array[Blob] = _row(XxiBeams.SPARK_KIND, 9, 50, 0, {"vz": 100})
	for feature: XxiBeams.Feature in XxiBeams.classify(sparks, _names("A_SPARK.3DI")):
		dull.set56.play(dull, feature)
	h.check("s337.strike_without_fire_warns", dull._warned.has("set56_fire") and not dull._warned.has("set56")
		and dull.set56.played[XxiBeams.STRIKE] == 1, "its own key, and the strike still plays")
	dull.free()


static func _bolts(x0: int) -> Array[Blob]:
	var out: Array[Blob] = []
	for i: int in 6:
		out.append(Blob.make({"class_id": 2, "kind": XxiBeams.BOLT_KIND, "life": 3, "x": x0 + i * 480,
			"y": 3200, "z": 1600, "vx": 3200}))
	out.append(Blob.make({"class_id": 2, "kind": XxiBeams.BOLT_LEAD_KIND, "life": 3, "x": x0 + 6 * 480,
		"y": 3200, "z": 1600, "vx": 3200}))
	return out
