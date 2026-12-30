extends TestSuite

## A load **from a save file** -- `F9` ([method SliceMain.quick_load]) and the load menu ([method SliceMain.load_slot]) --
## refuses a bad mission blob or a missing map before it touches the live session; so do Remind and Undo, uncounted.
##
## Oracle boundary: **specification-only**. Quick save, slots and Undo are the remake's own flow (docs/29 section 1 puts
## save and load among the application-level actions the interface contract does not describe), so there is no engine
## behaviour to diff against. What is checked is the remake's own promise on the refusal line: "mission refused" and
## "load refused" leave the mission, the campaign and the Instant Action latch exactly as they were.
##
## The finding (qa/perf_1220/POST_TESTER_BATCH_grok_verify.md, item 2): [method CampaignHost.load_save] commits the
## decoded campaign, and [method SliceMain._build] then rebuilds the mission, **before** [method SaveCodec.decode] gets to
## say no -- so a refused file had already replaced the session it was refusing to replace. [method
## SliceMain._file_load_refusal] runs the codec's own validation on a bare [MapResource] first. No scene tree and no
## [World] are needed, so every case below runs headless on a bare [SliceMain].
##
## **What cannot run headless:** a load that is *accepted* builds the mission scene, so the Remind and Undo paths are
## shown by their early exits (an absent or damaged file in their slots reaches the answer the old code gave, with the
## dry-run counter still at zero) and by the slot predicate. Their full round trip is the gate's.

const SCRATCH_DIR: String = "user://tests/quick_load"
## A second mission of the default cache, so a save can name one map and carry the blob of another.
const OTHER_MISSION: String = "_C_141"
const SENTINEL: String = "_S_004"
const NO_MAP_MISSION: String = "_NO_SUCH_MAP"
const DAMAGED: PackedByteArray = [0, 1, 2]


func run(h: TestHarness) -> void:
	h.begin("quick_load", TestHarness.ORACLE_SPEC)
	var built: Dictionary = CacheFixture.load_world(CacheFixture.SLICE_MISSION)
	var other: Dictionary = CacheFixture.mission(OTHER_MISSION)
	if built.is_empty() or other.is_empty():
		h.check("quick_load.cache_present", false,
			"the cache lacks %s or %s" % [CacheFixture.SLICE_MISSION, OTHER_MISSION])
		return
	_remove_tree(ProjectSettings.globalize_path(SCRATCH_DIR))
	var world: World = built["world"]
	var strings: Localization = Localization.from_cache(CacheFixture.paths())

	_slots(h)

	# The live session: a campaign standing on the slice mission, an Instant Action latch set, no mission built.
	var live: CampaignHost = _host(strings)
	var live_state: CampaignState = live.start_new(1)
	live_state.mission = CacheFixture.SLICE_MISSION
	var main: SliceMain = SliceMain.new()
	main._cache_dir = CacheFixture.cache_dir()
	main._balance = CacheFixture.balance()
	main.campaign = live
	main._instant_action_mission = SENTINEL
	var live_screen: String = live.screen
	var live_location: int = live.location
	var writer: CampaignHost = _host(strings)
	var _written_state: CampaignState = writer.start_new(1)
	writer.state.mission = CacheFixture.SLICE_MISSION

	# A file that was never written: the old answer, unchanged, and no dry run.
	h.check("quick_load.absent_file_is_refused", not main.quick_load())
	h.equal("quick_load.absent_file_says_so", main._status_note, "nothing quick-saved yet")
	h.check("quick_load.absent_slot_is_refused_by_the_menu", not main.load_slot(5))
	h.equal("quick_load.absent_slot_says_so", main._status_note, "slot 6 refused: NO_FILE")
	h.equal("quick_load.absent_files_run_no_dry_run", main._file_load_checks, 0)

	# A save whose blob belongs to the map the campaign names: the dry run lets it through.
	h.check("quick_load.matching_save_written", writer.save(world, CampaignHost.QUICK_SLOT))
	var started: int = Time.get_ticks_usec()
	var matching: String = main._file_load_refusal(CampaignHost.QUICK_SLOT)
	var spent: int = Time.get_ticks_usec() - started
	h.equal("quick_load.matching_save_passes_the_dry_run", matching, "")
	print("quick_load: dry run on %s took %d us (first call, cold)" % [CacheFixture.SLICE_MISSION, spent])

	# A between-missions save carries no blob, so there is nothing to refuse.
	h.check("quick_load.blobless_save_written", writer.save(null, CampaignHost.QUICK_SLOT))
	h.equal("quick_load.blobless_save_passes_the_dry_run",
		main._file_load_refusal(CampaignHost.QUICK_SLOT), "")

	# The campaign names one map, the blob is another's: SaveCodec's own MAP_MISMATCH, found before anything moves.
	writer.state.mission = OTHER_MISSION
	h.check("quick_load.mismatched_save_written", writer.save(world, CampaignHost.QUICK_SLOT))
	h.equal("quick_load.mismatched_blob_is_named",
		main._file_load_refusal(CampaignHost.QUICK_SLOT), "mission refused: MAP_MISMATCH",
		"the same words the post-build refusal used")
	var runs: int = main._file_load_checks
	h.check("quick_load.mismatched_blob_refuses_f9", not main.quick_load())
	h.equal("quick_load.f9_ran_the_dry_run_once", main._file_load_checks, runs + 1)
	_session_untouched(h, "mismatch", main, live, live_state, live_screen, live_location)
	h.equal("quick_load.mismatch_status_line", main._status_note, "mission refused: MAP_MISMATCH")

	# The same file in a numbered slot, through the load menu.
	h.check("quick_load.mismatched_slot_written", writer.save(world, 2))
	runs = main._file_load_checks
	h.check("quick_load.mismatched_blob_refuses_the_menu", not main.load_slot(2))
	h.equal("quick_load.menu_ran_the_dry_run_once", main._file_load_checks, runs + 1)
	_session_untouched(h, "menu_mismatch", main, live, live_state, live_screen, live_location)
	h.equal("quick_load.menu_mismatch_status_line", main._status_note, "mission refused: MAP_MISMATCH")

	# A blob too short to be a mission at all.
	var junk: PackedByteArray = PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8])
	writer.state.mission = CacheFixture.SLICE_MISSION
	h.check("quick_load.junk_save_written", AtomicFile.write(
		writer.slot_path(CampaignHost.QUICK_SLOT), CampaignCodec.encode(writer.state, junk)))
	h.check("quick_load.junk_blob_refuses_f9", not main.quick_load())
	_session_untouched(h, "junk", main, live, live_state, live_screen, live_location)
	h.equal("quick_load.junk_status_line", main._status_note, "mission refused: TRUNCATED")

	# A damaged **campaign** file was already refused before anything was committed; the dry run leaves that answer
	# to the old path.
	h.check("quick_load.damaged_file_written", AtomicFile.write(
		writer.slot_path(CampaignHost.QUICK_SLOT), DAMAGED))
	h.equal("quick_load.damaged_file_is_left_to_the_old_path",
		main._file_load_refusal(CampaignHost.QUICK_SLOT), "")
	h.check("quick_load.damaged_file_refuses_f9", not main.quick_load())
	_session_untouched(h, "damaged", main, live, live_state, live_screen, live_location)
	h.check("quick_load.damaged_status_line", main._status_note.begins_with("load refused: "),
		main._status_note)

	# Remind and Undo restore from the files this session wrote itself: same words as before on an absent or damaged
	# file, and nothing counted.
	var interface_slots: Array[int] = [HudTables.SLOT_REMIND, HudTables.SLOT_UNDO_TURN, HudTables.SLOT_UNDO_MISSION]
	runs = main._file_load_checks
	for slot: int in interface_slots:
		var tag: String = "interface_slot_%d" % slot
		h.check("quick_load.%s_absent_is_refused" % tag, not main.quick_load(slot))
		h.equal("quick_load.%s_absent_says_so" % tag, main._status_note, "nothing quick-saved yet")
		h.check("quick_load.%s_damaged_written" % tag, AtomicFile.write(writer.slot_path(slot), DAMAGED))
		h.check("quick_load.%s_damaged_is_refused" % tag, not main.quick_load(slot))
		h.check("quick_load.%s_damaged_says_so" % tag, main._status_note.begins_with("load refused: "),
			main._status_note)
		_session_untouched(h, tag, main, live, live_state, live_screen, live_location)
	h.equal("quick_load.remind_and_undo_ran_no_dry_run", main._file_load_checks, runs,
		"the probe is for a file the player picked, not for what the game wrote a moment ago")

	# A blob whose map the cache lacks, and a blob the codec refuses: nothing is replaced, on every kind of slot.
	writer.state.mission = NO_MAP_MISSION
	var no_map: PackedByteArray = CampaignCodec.encode(writer.state, junk)
	writer.state.mission = CacheFixture.SLICE_MISSION
	var bad_blob: PackedByteArray = CampaignCodec.encode(writer.state, junk)
	var all_slots: Array[int] = [CampaignHost.QUICK_SLOT, 2]
	all_slots.append_array(interface_slots)
	for slot: int in all_slots:
		var cases: Array = [["no_map", no_map, "load refused: the cache has no " + NO_MAP_MISSION]]
		if not SliceMain.is_file_load_slot(slot):
			cases.append(["bad_blob", bad_blob, "mission refused: TRUNCATED"])
		for case: Array in cases:
			var tag: String = "%s_slot_%d" % [case[0], slot + 1]
			var payload: PackedByteArray = case[1]
			h.check("quick_load.%s_written" % tag, AtomicFile.write(writer.slot_path(slot), payload))
			runs = main._file_load_checks
			var loaded: bool = main.load_slot(slot) if slot == 2 else main.quick_load(slot)
			h.check("quick_load.%s_is_refused" % tag, not loaded)
			h.equal("quick_load.%s_says_so" % tag, main._status_note, case[2])
			h.equal("quick_load.%s_count" % tag, main._file_load_checks,
				runs + (1 if SliceMain.is_file_load_slot(slot) else 0))
			_session_untouched(h, tag, main, live, live_state, live_screen, live_location)

	main.free()
	_remove_tree(ProjectSettings.globalize_path(SCRATCH_DIR))


## Which slots count as a file the player picked.
func _slots(h: TestHarness) -> void:
	h.check("slots.f9_is_a_file_load", SliceMain.is_file_load_slot(CampaignHost.QUICK_SLOT))
	h.check("slots.first_menu_slot_is_a_file_load", SliceMain.is_file_load_slot(0))
	h.check("slots.last_menu_slot_is_a_file_load", SliceMain.is_file_load_slot(CampaignHost.SLOT_COUNT - 1))
	h.check("slots.past_the_menu_is_not", not SliceMain.is_file_load_slot(CampaignHost.SLOT_COUNT))
	h.check("slots.remind_is_not", not SliceMain.is_file_load_slot(HudTables.SLOT_REMIND))
	h.check("slots.undo_turn_is_not", not SliceMain.is_file_load_slot(HudTables.SLOT_UNDO_TURN))
	h.check("slots.undo_mission_is_not", not SliceMain.is_file_load_slot(HudTables.SLOT_UNDO_MISSION))
	h.check("slots.a_made_up_negative_is_not", not SliceMain.is_file_load_slot(CampaignHost.QUICK_SLOT - 1))


## Nothing the refused load could have replaced was replaced.
func _session_untouched(h: TestHarness, tag: String, main: SliceMain, host: CampaignHost,
		state: CampaignState, screen: String, location: int) -> void:
	h.check("quick_load.%s_keeps_the_campaign" % tag,
		host.state == state and host.state.mission == CacheFixture.SLICE_MISSION,
		"CampaignHost.load_save must not have committed the refused file")
	h.check("quick_load.%s_keeps_screen_and_location" % tag,
		host.screen == screen and host.location == location)
	h.equal("quick_load.%s_keeps_the_instant_action_latch" % tag, main._instant_action_mission, SENTINEL)
	h.check("quick_load.%s_builds_nothing" % tag, main.world == null,
		"no mission was torn down or built on the way to the refusal")


func _host(strings: Localization) -> CampaignHost:
	var host: CampaignHost = CampaignHost.create(CacheFixture.cache_dir(), CacheFixture.balance(), strings)
	host.save_dir = SCRATCH_DIR
	return host


func _remove_tree(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	for name: String in dir.get_files():
		var _gone: Error = dir.remove(name)
	for sub: String in dir.get_directories():
		_remove_tree(path + "/" + sub)
	var _dropped: Error = DirAccess.remove_absolute(path)
