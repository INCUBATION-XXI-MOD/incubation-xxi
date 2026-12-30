extends TestSuite

## Oracle boundary: specification-only. Sprint 88's entry of the XXI preview (`res://xxi_preview.gd`, which the
## preview launcher starts with `--script`) is the remake's own way into a mission for a look; what is checked is the
## contract that keeps it a way in and nothing else:
## * **Off is off.** It acts exactly when the game itself boots straight into a mission ([method SliceMain.boot_choice]
##   says `BOOT_MISSION`); any other command line, the suites' own included, leaves the game as it is.
## * **Start or place.** It runs the game's own start unless `--xxi-entry=place` asks it to stop on the place
##   interface.
## * **Every record a cell of its own.** The pool goes on the landing cells, every second one first (the boards'
##   placement), never two on one cell, never more records than cells.
## * **The game's own placement.** On `_C_141` and `_C_140`, campaign 1's pool is put down by the campaign host's own
##   [method CampaignHost.deploy] with no refusal: `_C_141` then holds the whole squad and no alien (its aliens come
##   from the script from turn 1 on), `_C_140` its own squad beside the placed one, and both stay on turn 0.

const XxiPreview := preload("res://xxi_preview.gd")


func run(h: TestHarness) -> void:
	h.begin("xxi_preview", TestHarness.ORACLE_SPEC)
	_wanted(h)
	_starts(h)
	_plan(h)
	_placed(h, "_C_141", 0)
	_placed(h, "_C_140", -1)


func _wanted(h: TestHarness) -> void:
	h.check("wanted.nothing", not XxiPreview.wanted(PackedStringArray()))
	h.check("wanted.mission", XxiPreview.wanted(PackedStringArray(["--hd=x", "--mission=_C_141", "--xxi-camera"])))
	h.check("wanted.unknown_mission_still_boots_one", XxiPreview.wanted(PackedStringArray(["--mission=_C_999"])),
		"the game shows its fallback mission, and that is the one entered")
	h.check("wanted.campaign_first", not XxiPreview.wanted(PackedStringArray(["--campaign=1", "--mission=_C_141"])),
		"boot_choice takes the first entry flag")
	h.check("wanted.credits", not XxiPreview.wanted(PackedStringArray(["--credits"])))
	h.check("wanted.sequence", not XxiPreview.wanted(PackedStringArray(["--sequence=1"])))
	h.check("wanted.xxi_flags_alone", not XxiPreview.wanted(PackedStringArray(["--hd=x", "--xxi-light", "--xxi-camera",
		"--xxi-entry=place"])))
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	h.check("wanted.suites_run_without_it", not XxiPreview.wanted(args))


func _starts(h: TestHarness) -> void:
	h.check("starts.by_default", XxiPreview.starts(PackedStringArray(["--mission=_C_141"])))
	h.check("starts.place_stops", not XxiPreview.starts(PackedStringArray(["--mission=_C_141", "--xxi-entry=place"])))
	h.check("starts.last_wins", XxiPreview.starts(PackedStringArray(["--xxi-entry=place", "--xxi-entry=start"])))
	h.check("starts.other_value_starts", XxiPreview.starts(PackedStringArray(["--xxi-entry=PLACE"])),
		"only the exact value stops")


func _cells(count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in count:
		out.append(Vector2i(10 + i, 3))
	return out


func _plan(h: TestHarness) -> void:
	var six: Array[Vector2i] = _cells(6)
	h.equal("plan.every_second_cell", XxiPreview.landing_plan(3, six), [six[0], six[2], six[4]] as Array[Vector2i],
		"the boards' own placement where nothing collides")
	var four: Array[Vector2i] = _cells(4)
	h.equal("plan.taken_cell_falls_to_the_first_free", XxiPreview.landing_plan(3, four),
		[four[0], four[2], four[1]] as Array[Vector2i], "record 2 would land on cell 0 again")
	var two: Array[Vector2i] = _cells(2)
	h.equal("plan.two_on_two", XxiPreview.landing_plan(2, two), [two[0], two[1]] as Array[Vector2i])
	h.equal("plan.no_more_than_cells", XxiPreview.landing_plan(5, two).size(), 2)
	h.equal("plan.no_cells", XxiPreview.landing_plan(3, [] as Array[Vector2i]).size(), 0)
	h.equal("plan.no_records", XxiPreview.landing_plan(0, six).size(), 0)
	var distinct: bool = true
	var sized: bool = true
	for count: int in range(1, 9):
		var cells: Array[Vector2i] = _cells(count)
		for records: int in range(0, 11):
			var plan: Array[Vector2i] = XxiPreview.landing_plan(records, cells)
			if plan.size() != mini(records, count):
				sized = false
			for index: int in plan.size():
				if plan.find(plan[index]) != index or not cells.has(plan[index]):
					distinct = false
	h.check("plan.one_landing_cell_each", distinct, "1..8 cells, 0..10 records")
	h.check("plan.size_is_the_smaller", sized, "1..8 cells, 0..10 records")


## `aliens`: the aliens the mission must hold on turn 0, or -1 for "not checked".
func _placed(h: TestHarness, mission: String, aliens: int) -> void:
	var tag: String = "placed%s" % mission.to_lower()
	var loaded: Dictionary = CacheFixture.load_world(mission)
	if not h.check("%s.mission_present" % tag, not loaded.is_empty(), CacheFixture.missing_hint()):
		return
	var world: World = loaded["world"]
	var _swept: int = world.load_sweep()
	var before: Vector2i = XxiPreview.unit_counts(world)
	var host: CampaignHost = CampaignHost.create(CacheFixture.cache_dir(), CacheFixture.balance(), Localization.new())
	var _state: CampaignState = host.start_new(XxiPreview.CAMPAIGN)
	host.begin_mission(world)
	var roster: PackedInt32Array = host.state.roster.occupied_slots()
	var cells: Array[Vector2i] = host.deployment_cells()
	var plan: Array[Vector2i] = XxiPreview.landing_plan(roster.size(), cells)
	var refused: PackedStringArray = PackedStringArray()
	for index: int in plan.size():
		var done: Dictionary = host.deploy(roster[index], plan[index].x, plan[index].y, XxiPreview.FACING)
		if DictRead.as_string(done["result"]) != World.DEPLOY_OK:
			refused.append("%s at %s" % [DictRead.as_string(done["result"]), plan[index]])
	var after: Vector2i = XxiPreview.unit_counts(world)
	h.check("%s.pool_and_cells" % tag, roster.size() > 0 and not cells.is_empty(),
		"pool %d, landing cells %d" % [roster.size(), cells.size()])
	h.equal("%s.no_refusal" % tag, refused, PackedStringArray(), "pool %d on %d cells" % [roster.size(), cells.size()])
	h.equal("%s.soldiers" % tag, after.x, before.x + plan.size(), "the map's own %d and %d placed" % [before.x,
		plan.size()])
	h.equal("%s.whole_pool_when_it_fits" % tag, plan.size(), mini(roster.size(), cells.size()))
	if aliens >= 0:
		h.equal("%s.aliens_on_turn_0" % tag, after.y, aliens, "the script sends them in from turn 1")
	h.check("%s.still_placing" % tag, host.deploying(), "the place interface stays up until the start")
