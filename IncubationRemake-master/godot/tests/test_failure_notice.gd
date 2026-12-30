extends TestSuite

## What the player is told when a load or a save **fails** -- the XXI reading only ([method SliceMain.failure_text],
## [method SliceMain._tell_failure_if], [method SaveSlotsScreen.show_notice]).
##
## Oracle boundary: **specification-only**. The line is the remake's own player-facing text; there is no original
## behaviour to diff against. What is checked is the remake's own promise: each refusal code has its own plain
## English line, the line is given out only under the XXI reading, the 1997 path (the real [method SliceMain._xxi_reading],
## which is false on a bare node) writes the same status line as before and shows nothing, the HUD caption gets the line
## only while the HUD is drawn and no screen is up, and the slot list's one notice line appears and goes at the next
## action.
##
## **What cannot run headless:** the real [method SliceMain._xxi_reading] needs `--hd` and the XXI menu start on the
## command line, so the "reading on" cases drive [method SliceMain._tell_failure_if] with `true` -- the same body the
## real call runs. The pixels (caption fit, the notice line's width at a narrow aspect) are the live check's.

const SCRATCH_DIR: String = "user://tests/failure_notice"
const OTHER_MISSION: String = "_C_141"
const DAMAGED: PackedByteArray = [0, 1, 2]

const TEXT_DAMAGED: String = "Load failed: the save file is damaged."
const TEXT_MAP: String = "Load failed: save is for a different map."
const TEXT_MISSION: String = "Load failed: this save was refused."
const TEXT_LOAD: String = "Load failed: this save was refused."
const TEXT_NO_MAP: String = "Load failed: this mission's map is missing."
const MISSING_MISSION: String = "_C_999"
const TEXT_SAVE: String = "Save failed: nothing was written."
const TEXT_SLOT: String = "Save failed. Try another slot."


func run(h: TestHarness) -> void:
	h.begin("failure_notice", TestHarness.ORACLE_SPEC)
	_remove_tree(ProjectSettings.globalize_path(SCRATCH_DIR))
	_mapping(h)
	_hud_sink(h)
	_slot_list(h)
	_hand_over(h)
	_reading_off_through_the_real_paths(h)
	_reading_on_through_the_real_paths(h)
	_audit_follow_ups(h)
	_remove_tree(ProjectSettings.globalize_path(SCRATCH_DIR))


## One line per refusal code, and a general line for the rest.
func _mapping(h: TestHarness) -> void:
	var kinds: Array[String] = [SliceMain.FAIL_LOAD, SliceMain.FAIL_MISSION]
	for kind: String in kinds:
		h.equal("mapping.%s_bad_digest" % kind, SliceMain.failure_text(kind, "BAD_DIGEST"), TEXT_DAMAGED)
		h.equal("mapping.%s_truncated" % kind, SliceMain.failure_text(kind, "TRUNCATED"), TEXT_DAMAGED)
		h.equal("mapping.%s_map_mismatch" % kind, SliceMain.failure_text(kind, "MAP_MISMATCH"), TEXT_MAP)
	h.equal("mapping.mission_other_code", SliceMain.failure_text(SliceMain.FAIL_MISSION, "BAD_SCHEMA"), TEXT_MISSION)
	h.equal("mapping.mission_unknown_code", SliceMain.failure_text(SliceMain.FAIL_MISSION, "UNKNOWN"), TEXT_MISSION)
	h.equal("mapping.load_other_code", SliceMain.failure_text(SliceMain.FAIL_LOAD, "BAD_SCHEMA"), TEXT_LOAD)
	h.equal("mapping.load_no_file_is_general", SliceMain.failure_text(SliceMain.FAIL_LOAD, "NO_FILE"), TEXT_LOAD)
	h.equal("mapping.load_unknown_code", SliceMain.failure_text(SliceMain.FAIL_LOAD, "NOT_A_CODE"), TEXT_LOAD)
	h.equal("mapping.load_no_code", SliceMain.failure_text(SliceMain.FAIL_LOAD), TEXT_LOAD)
	h.equal("mapping.quick_save", SliceMain.failure_text(SliceMain.FAIL_SAVE), TEXT_SAVE)
	h.equal("mapping.quick_save_ignores_code", SliceMain.failure_text(SliceMain.FAIL_SAVE, "BAD_DIGEST"), TEXT_SAVE)
	h.equal("mapping.slot_save", SliceMain.failure_text(SliceMain.FAIL_SLOT_SAVE), TEXT_SLOT)
	# The HUD caption and the notice line are short: every text stays within 45 characters.
	h.equal("mapping.no_map", SliceMain.failure_text(SliceMain.FAIL_NO_MAP), TEXT_NO_MAP)
	var every: Array[String] = [TEXT_NO_MAP, TEXT_DAMAGED, TEXT_MAP, TEXT_MISSION, TEXT_LOAD, TEXT_SAVE, TEXT_SLOT]
	for text: String in every:
		h.check("mapping.short_enough", text.length() <= 45, "%d: %s" % [text.length(), text])
	for kind2: String in kinds:
		for code: String in ["BAD_DIGEST", "TRUNCATED", "MAP_MISMATCH", "BAD_SCHEMA", "NO_FILE", "UNKNOWN", ""]:
			var said: String = SliceMain.failure_text(kind2, code)
			h.check("mapping.every_code_short_enough", said.length() <= 45 and not said.is_empty(), said)
	h.equal("mapping.unknown_kind_is_empty", SliceMain.failure_text("nonsense", "BAD_DIGEST"), "",
		"no line is better than a wrong one")
	# The code names the callers pass are the codecs' own, so a renamed code cannot silently fall to the general line.
	h.equal("mapping.codec_name_truncated", SliceMain.failure_text(SliceMain.FAIL_MISSION,
		SaveCodec.result_name(SaveCodec.Result.TRUNCATED)), TEXT_DAMAGED)
	h.equal("mapping.codec_name_bad_digest", SliceMain.failure_text(SliceMain.FAIL_LOAD,
		CampaignCodec.result_name(CampaignCodec.Result.BAD_DIGEST)), TEXT_DAMAGED)
	h.equal("mapping.codec_name_map_mismatch", SliceMain.failure_text(SliceMain.FAIL_MISSION,
		SaveCodec.result_name(SaveCodec.Result.MAP_MISMATCH)), TEXT_MAP)
	h.equal("mapping.refusal_prefix", "mission refused: MAP_MISMATCH".trim_prefix(SliceMain.MISSION_REFUSED),
		"MAP_MISMATCH", "the status line's own shape is what the callers strip")


## The HUD caption: given only under the reading, only with the HUD drawn and no screen up, never wiped by the status line.
func _hud_sink(h: TestHarness) -> void:
	var hud: MissionHud = _hud()
	var main: SliceMain = SliceMain.new()
	main._hud = hud

	main._tell_failure_if(false, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	h.equal("hud.reading_off_sets_no_line", hud.line_text(), "")
	h.equal("hud.reading_off_keeps_nothing_pending", main._failure_text, "")

	hud.visible = true
	main._tell_failure_if(true, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	h.equal("hud.reading_on_sets_the_caption_line", hud.line_text(), TEXT_DAMAGED)
	h.equal("hud.the_hint_label_shows_it", hud.hint_text(), TEXT_DAMAGED)

	# The caption wears the amber, and a button's caption does not.
	h.equal("hud.caption_tinted_amber", hud.caption_tint(), CampaignScreen.XXI_INK_UNAVAILABLE)
	h.check("hud.hint_label_amber", hud._hint.get_theme_color("font_color") == CampaignScreen.XXI_INK_UNAVAILABLE)

	# A later refusal replaces it; a button's own caption still wins while the pointer is on one.
	main._tell_failure_if(true, SliceMain.FAIL_MISSION, "MAP_MISMATCH")
	h.equal("hud.next_failure_replaces_the_line", hud.line_text(), TEXT_MAP)
	hud.set_hint("a button")
	h.equal("hud.a_button_caption_wins_while_pointed_at", hud.hint_text(), "a button")
	h.check("hud.button_caption_is_untinted", hud.caption_tint().a == 0.0)
	hud.set_hint("")
	h.equal("hud.the_line_comes_back", hud.hint_text(), TEXT_MAP)
	h.equal("hud.the_tint_comes_back", hud.caption_tint(), CampaignScreen.XXI_INK_UNAVAILABLE)

	# Timeout: 4.5 s of process delta at a fixed 60 fps (270 frames); not a frame earlier; the readout is restored.
	main._tick_failure_caption(0.0)
	var frames: int = 0
	while hud.line_text() == TEXT_MAP and frames < 1000:
		main._tick_failure_caption(1.0 / 60.0)
		frames += 1
	h.check("hud.times_out_after_4_5_seconds", frames >= 269 and frames <= 271, "frames=%d" % frames)
	h.equal("hud.timeout_restores_the_readout", hud.line_text(), "")
	h.equal("hud.timeout_hint_empty", hud.hint_text(), "")
	h.check("hud.timeout_takes_the_tint_off", hud.caption_tint().a == 0.0 and main._failure_on_hud.is_empty()
		and not hud._hint.has_theme_color_override("font_color"))
	main._tick_failure_caption(10.0)
	h.equal("hud.timer_idle_after_clear", main._failure_left, 0.0)
	# A foreign caption written during the countdown is not ours and stays at expiry.
	main._tell_failure_if(true, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	h.equal("hud.timer_armed", main._failure_left, SliceMain.FAILURE_CAPTION_SECONDS)
	hud.set_line("Graphics: Enhanced")
	h.check("hud.foreign_line_is_untinted", hud.caption_tint().a == 0.0)
	main._tick_failure_caption(5.0)
	h.equal("hud.timeout_keeps_a_foreign_caption", hud.line_text(), "Graphics: Enhanced")
	hud.set_line("")
	# A new failure restarts the clock.
	main._tell_failure_if(true, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	main._tick_failure_caption(3.0)
	main._tell_failure_if(true, SliceMain.FAIL_SAVE)
	main._tick_failure_caption(3.0)
	h.equal("hud.new_failure_restarts_the_clock", hud.line_text(), TEXT_SAVE)
	main._tick_failure_caption(1.6)
	h.equal("hud.then_it_expires", hud.line_text(), "")
	# Reading off never arms the clock.
	main._tell_failure_if(false, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	h.equal("hud.reading_off_arms_nothing", main._failure_left, 0.0)
	main._tell_failure_if(true, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	h.equal("hud.line_for_the_next_cases", hud.line_text(), TEXT_DAMAGED)
	main._tell_failure_if(true, SliceMain.FAIL_MISSION, "MAP_MISMATCH")

	# The status line is rewritten on every command; it does not touch the caption line.
	main._refresh_status("loaded")
	h.equal("hud.status_refresh_keeps_the_line", hud.line_text(), TEXT_MAP,
		"_refresh_status without a world returns before the HUD is refreshed")

	# The two reasons not to write on it.
	hud.set_line("")
	hud.visible = false
	main._tell_failure_if(true, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	h.equal("hud.hidden_hud_gets_no_line", hud.line_text(), "", "a line set behind a plate turns up long after")
	h.equal("hud.the_text_is_still_given_out", main._failure_text, TEXT_DAMAGED)
	hud.visible = true
	var screen: SaveSlotsScreen = SaveSlotsScreen.new()
	screen.setup(null, null, null)
	main._screen = screen
	main._tell_failure_if(true, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	h.equal("hud.a_screen_up_gets_no_hud_line", hud.line_text(), "")
	h.equal("hud.a_screen_up_leaves_it_pending", main._failure_text, TEXT_DAMAGED)

	# A reading-off call after a reading-on one drops what was pending.
	main._tell_failure_if(false, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	h.equal("hud.reading_off_drops_the_pending_line", main._failure_text, "")
	main._screen = null
	screen.free()
	main.free()
	hud.free()


## The slot list's one notice line: only under the reading, in the screen's own style, gone at the next action.
func _slot_list(h: TestHarness) -> void:
	var modes: Array[String] = [ShellHost.MODE_LOAD, ShellHost.MODE_SAVE]
	for mode: String in modes:
		var tag: String = "slots_%s" % mode
		var off: SaveSlotsScreen = SaveSlotsScreen.new()
		off.mode = mode
		off.may_save = true
		off.setup(null, null, null)
		var before: int = off.root().get_child_count()
		off.show_notice(TEXT_DAMAGED)
		h.check("%s.reading_off_draws_nothing" % tag, off._notice == null and off.root().get_child_count() == before)
		off.free()

		var on: SaveSlotsScreen = SaveSlotsScreen.new()
		on.xxi_gate = func() -> bool: return true
		on.mode = mode
		on.may_save = true
		on.setup(null, null, null)
		before = on.root().get_child_count()
		on.show_notice("")
		h.check("%s.empty_text_draws_nothing" % tag, on._notice == null and on.root().get_child_count() == before)
		on.show_notice(TEXT_DAMAGED)
		h.check("%s.reading_on_draws_one_line" % tag, on._notice != null
			and on.root().get_child_count() == before + 1 and on._notice.text == TEXT_DAMAGED)
		var row_count: int = on._list.get_child_count()
		h.check("%s.the_notice_is_not_in_the_row_layer" % tag, on._notice.get_parent() == on.root(),
			"no row, arrow or button is moved or replaced")
		h.equal("%s.placed_where_the_hint_goes" % tag, on._notice.anchor_left, SaveSlotsScreen.HINT_AT.x / CampaignScreen.PLATE_SIZE.x)
		h.check("%s.six_units_above_the_hint" % tag, is_equal_approx(on._notice.anchor_top,
			(SaveSlotsScreen.HINT_AT.y - 6.0) / CampaignScreen.PLATE_SIZE.y))
		h.check("%s.clear_of_the_pane_border" % tag, SaveSlotsScreen.NOTICE_AT.y + SaveSlotsScreen.NOTICE_SIZE.y
			<= SaveSlotsScreen.XXI_PANE.position.y + 6.0 and SaveSlotsScreen.NOTICE_AT.y == 72.0)
		h.check("%s.failure_amber_ink" % tag, on._notice.get_theme_color("font_color")
			== CampaignScreen.XXI_INK_UNAVAILABLE, "the existing warning amber, not the filled rows' green")
		h.check("%s.amber_is_the_existing_warning_ink" % tag, CampaignScreen.XXI_INK_UNAVAILABLE == Color(1.0, 0.75, 0.30))
		h.check("%s.ignores_the_mouse" % tag, on._notice.mouse_filter == Control.MOUSE_FILTER_IGNORE)
		h.check("%s.rows_stay_the_same" % tag, on._list.get_child_count() == row_count)
		if mode == ShellHost.MODE_SAVE:
			h.check("%s.the_hint_gives_way" % tag, on._hint != null and not on._hint.visible)

		# A second notice replaces the first rather than stacking.
		on.show_notice(TEXT_MAP)
		h.check("%s.a_second_notice_replaces_the_first" % tag,
			on.root().get_child_count() == before + 1 and on._notice.text == TEXT_MAP)

		# The next action on the list takes it down: a page, the wheel, or opening a field.
		on.step_rows(1)
		h.check("%s.the_wheel_clears_it" % tag, on._notice == null and on.root().get_child_count() == before)
		on.show_notice(TEXT_DAMAGED)
		on.scroll(1)
		h.check("%s.a_page_clears_it" % tag, on._notice == null and on.root().get_child_count() == before)
		if mode == ShellHost.MODE_SAVE:
			h.check("%s.the_hint_comes_back" % tag, on._hint.visible)
			on.show_notice(TEXT_DAMAGED)
			on.begin_naming(0)
			h.check("%s.opening_a_field_clears_it" % tag, on._notice == null and on._hint.visible)
		on.free()


## The pending line goes to the rebuilt slot list, once, and only to a slot list.
func _hand_over(h: TestHarness) -> void:
	var main: SliceMain = SliceMain.new()
	var slots: SaveSlotsScreen = SaveSlotsScreen.new()
	slots.xxi_gate = func() -> bool: return true
	slots.setup(null, null, null)
	main._tell_failure_if(true, SliceMain.FAIL_SLOT_SAVE)
	h.equal("hand_over.pending_before", main._failure_text, TEXT_SLOT)
	main._show_failure_on(slots)
	h.check("hand_over.list_shows_it", slots._notice != null and slots._notice.text == TEXT_SLOT)
	h.equal("hand_over.pending_after", main._failure_text, "", "taken once; a later list does not inherit it")

	# Any other screen takes nothing and the pending line is dropped, not kept for a later list.
	var menu: MessageScreen = MessageScreen.new()
	menu.setup(null, null, null)
	main._tell_failure_if(true, SliceMain.FAIL_LOAD, "BAD_DIGEST")
	main._show_failure_on(menu)
	h.equal("hand_over.other_screen_drops_it", main._failure_text, "")
	var later: SaveSlotsScreen = SaveSlotsScreen.new()
	later.xxi_gate = func() -> bool: return true
	later.setup(null, null, null)
	main._show_failure_on(later)
	h.check("hand_over.a_later_list_shows_nothing", later._notice == null)

	# The 1997 list takes the call and draws nothing.
	var plain: SaveSlotsScreen = SaveSlotsScreen.new()
	plain.setup(null, null, null)
	main._failure_text = TEXT_DAMAGED
	main._show_failure_on(plain)
	h.check("hand_over.1997_list_draws_nothing", plain._notice == null)
	h.equal("hand_over.1997_list_still_consumes_it", main._failure_text, "")
	main._show_failure_on(null)
	h.equal("hand_over.null_screen_is_safe", main._failure_text, "")
	plain.free()
	later.free()
	menu.free()
	slots.free()
	main.free()


## The real paths on a bare node, where [method SliceMain._xxi_reading] is false: the status line is what it was, and the
## failure writes nothing -- no HUD line, nothing pending. (F9 on a damaged file, F9 on a blob of another map, F5 that
## cannot write.)
func _reading_off_through_the_real_paths(h: TestHarness) -> void:
	var built: Dictionary = CacheFixture.load_world(CacheFixture.SLICE_MISSION)
	if built.is_empty():
		h.check("real.cache_present", false, "the cache lacks %s" % CacheFixture.SLICE_MISSION)
		return
	var world: World = built["world"]
	var strings: Localization = Localization.from_cache(CacheFixture.paths())
	_make_dir(SCRATCH_DIR)
	var live: CampaignHost = _host(strings, SCRATCH_DIR)
	var live_state: CampaignState = live.start_new(1)
	live_state.mission = CacheFixture.SLICE_MISSION
	var writer: CampaignHost = _host(strings, SCRATCH_DIR)
	var _written: CampaignState = writer.start_new(1)
	writer.state.mission = OTHER_MISSION
	var hud: MissionHud = _hud()
	hud.visible = true
	var main: SliceMain = SliceMain.new()
	main._cache_dir = CacheFixture.cache_dir()
	main._balance = CacheFixture.balance()
	main.campaign = live
	main._hud = hud
	h.check("real.reading_is_off_on_a_bare_node", not main._xxi_reading())

	# F9 on a file the campaign codec refuses.
	h.check("real.damaged_written", AtomicFile.write(writer.slot_path(CampaignHost.QUICK_SLOT), DAMAGED))
	h.check("real.damaged_f9_refused", not main.quick_load())
	h.check("real.damaged_status_unchanged", main._status_note.begins_with("load refused: "), main._status_note)
	h.equal("real.damaged_no_hud_line", hud.line_text(), "")
	h.equal("real.damaged_nothing_pending", main._failure_text, "")

	# F9 on a blob that belongs to another map: the dry run's refusal.
	h.check("real.mismatch_written", writer.save(world, CampaignHost.QUICK_SLOT))
	h.check("real.mismatch_f9_refused", not main.quick_load())
	h.equal("real.mismatch_status_unchanged", main._status_note, "mission refused: MAP_MISMATCH")
	h.equal("real.mismatch_no_hud_line", hud.line_text(), "")
	h.equal("real.mismatch_nothing_pending", main._failure_text, "")

	# The same through the slot list's load.
	h.check("real.slot_written", writer.save(world, 3))
	h.check("real.slot_load_refused", not main.load_slot(3))
	h.equal("real.slot_status_unchanged", main._status_note, "mission refused: MAP_MISMATCH")
	h.equal("real.slot_nothing_pending", main._failure_text, "")

	# F5 that cannot write: the directory cannot be made because a file stands where its parent should.
	h.check("real.jam_made", _jam(live, CampaignHost.QUICK_SLOT))
	h.check("real.f5_refused", not main.quick_save())
	h.equal("real.f5_status_unchanged", main._status_note, "save failed")
	h.equal("real.f5_no_hud_line", hud.line_text(), "")
	h.equal("real.f5_nothing_pending", main._failure_text, "")

	# What the same refusals say under the reading: the text the real call would put on the caption.
	main._tell_failure_if(true, SliceMain.FAIL_SAVE)
	h.equal("real.f5_line_under_the_reading", hud.line_text(), TEXT_SAVE)

	main.free()
	hud.free()


## The same real paths with the reading **on**, through a node whose [method SliceMain._xxi_reading] answers true (the seam
## tests/test_xxi_audio.gd uses): the exact HUD line each failure leaves, that a later success takes **its own** line down
## and nobody else's, that Remind and Undo load failures say nothing, and the slot list's hand-over of a refused load.
func _reading_on_through_the_real_paths(h: TestHarness) -> void:
	var built: Dictionary = CacheFixture.load_world(CacheFixture.SLICE_MISSION)
	if built.is_empty():
		h.check("on.cache_present", false, "the cache lacks %s" % CacheFixture.SLICE_MISSION)
		return
	var world: World = built["world"]
	var strings: Localization = Localization.from_cache(CacheFixture.paths())
	var dir: String = SCRATCH_DIR + "/on"
	_make_dir(dir)
	var live: CampaignHost = _host(strings, dir)
	var live_state: CampaignState = live.start_new(1)
	live_state.mission = CacheFixture.SLICE_MISSION
	var writer: CampaignHost = _host(strings, dir)
	var _written: CampaignState = writer.start_new(1)
	writer.state.mission = OTHER_MISSION
	var hud: MissionHud = _hud()
	hud.visible = true
	var main: TestMain = TestMain.new()
	main._cache_dir = CacheFixture.cache_dir()
	main._balance = CacheFixture.balance()
	main.campaign = live
	main._hud = hud
	h.check("on.reading_is_on", main._xxi_reading())

	# F9 on a damaged file, on a blob of another map.
	h.check("on.damaged_written", AtomicFile.write(writer.slot_path(CampaignHost.QUICK_SLOT), DAMAGED))
	h.check("on.damaged_f9_refused", not main.quick_load())
	h.check("on.damaged_status_unchanged", main._status_note.begins_with("load refused: "), main._status_note)
	h.equal("on.damaged_f9_line", hud.line_text(), TEXT_DAMAGED)
	h.check("on.mismatch_written", writer.save(world, CampaignHost.QUICK_SLOT))
	h.check("on.mismatch_f9_refused", not main.quick_load())
	h.equal("on.mismatch_status_unchanged", main._status_note, "mission refused: MAP_MISMATCH")
	h.equal("on.mismatch_f9_line", hud.line_text(), TEXT_MAP)

	# The slot list's load: no HUD line while a list is up; the text waits for the list that is rebuilt over the refusal.
	h.check("on.slot_written", writer.save(world, 3))
	hud.set_line("")
	var list: SaveSlotsScreen = SaveSlotsScreen.new()
	list.xxi_gate = func() -> bool: return true
	list.setup(null, null, null)
	main._screen = list
	h.check("on.slot_load_refused", not main.load_slot(3))
	h.equal("on.slot_status_unchanged", main._status_note, "mission refused: MAP_MISMATCH")
	h.equal("on.slot_no_hud_line_under_a_list", hud.line_text(), "")
	h.equal("on.slot_text_is_pending", main._failure_text, TEXT_MAP)
	var rebuilt: SaveSlotsScreen = SaveSlotsScreen.new()
	rebuilt.xxi_gate = func() -> bool: return true
	rebuilt.setup(null, null, null)
	main._show_failure_on(rebuilt)
	h.check("on.slot_notice_on_the_rebuilt_list", rebuilt._notice != null and rebuilt._notice.text == TEXT_MAP)
	h.equal("on.slot_notice_taken_once", main._failure_text, "")
	rebuilt.refresh()
	h.check("on.slot_notice_gone_at_the_next_action", rebuilt._notice == null)
	main._screen = null
	rebuilt.free()
	list.free()

	# Remind and Undo load from files the game wrote: a failure there says nothing on the caption.
	hud.set_line("")
	h.check("on.remind_damaged_written", AtomicFile.write(writer.slot_path(HudTables.SLOT_REMIND), DAMAGED))
	h.check("on.remind_refused", not main.quick_load(HudTables.SLOT_REMIND))
	h.check("on.remind_status_unchanged", main._status_note.begins_with("load refused: "), main._status_note)
	h.equal("on.remind_no_caption", hud.line_text(), "")

	# F5 that cannot write: the caption, and the same line again for Remind's write.
	h.check("on.jam_made", _jam(live, CampaignHost.QUICK_SLOT))
	h.check("on.jam_remind_made", _jam(live, HudTables.SLOT_REMIND))
	h.check("on.f5_refused", not main.quick_save())
	h.equal("on.f5_status_unchanged", main._status_note, "save failed")
	h.equal("on.f5_line", hud.line_text(), TEXT_SAVE)
	hud.set_line("")
	h.check("on.remind_write_refused", not main.quick_save(HudTables.SLOT_REMIND))
	h.equal("on.remind_write_line", hud.line_text(), TEXT_SAVE)

	# A later success takes the failure line down.
	_unjam(live, CampaignHost.QUICK_SLOT)
	h.check("on.f5_succeeds_again", main.quick_save())
	h.equal("on.f5_success_status_unchanged", main._status_note, "saved")
	h.equal("on.success_clears_the_failure_line", hud.line_text(), "")

	# ... but only its own line: a caption something else wrote since stays.
	h.check("on.jam_again", _jam(live, CampaignHost.QUICK_SLOT))
	h.check("on.f5_refused_again", not main.quick_save())
	hud.set_line("Graphics: Enhanced")
	_unjam(live, CampaignHost.QUICK_SLOT)
	h.check("on.f5_succeeds_after_a_foreign_caption", main.quick_save())
	h.equal("on.success_keeps_a_foreign_caption", hud.line_text(), "Graphics: Enhanced")
	# A failed F9 then a successful F5 clears too.
	hud.set_line("")
	h.check("on.mismatch_rewritten", writer.save(world, CampaignHost.QUICK_SLOT))
	h.check("on.mismatch_again", not main.quick_load())
	h.equal("on.f9_failure_line_again", hud.line_text(), TEXT_MAP)
	h.check("on.f5_after_f9_succeeds", main.quick_save())
	h.equal("on.f5_success_clears_the_f9_line", hud.line_text(), "")

	main.free()
	hud.free()


## The follow-ups of the commit audit: a save naming a mission the cache lacks is told (F9 and the slot list, XXI reading
## only, nothing on the 1997 path); a successful load takes a stale failure caption down (F9, slot list, between-missions
## save); a stale caption goes with a successful slot save is covered by the F5 case above (same call, [method
## SliceMain._clear_failure_caption]) -- the slot-save branch itself needs the shell and is the live check's.
func _audit_follow_ups(h: TestHarness) -> void:
	var built: Dictionary = CacheFixture.load_world(CacheFixture.SLICE_MISSION)
	if built.is_empty():
		h.check("audit.cache_present", false, "the cache lacks %s" % CacheFixture.SLICE_MISSION)
		return
	var world: World = built["world"]
	var strings: Localization = Localization.from_cache(CacheFixture.paths())
	var dir: String = SCRATCH_DIR + "/audit"
	_make_dir(dir)
	var writer: CampaignHost = _host(strings, dir)
	var _written: CampaignState = writer.start_new(1)
	writer.state.mission = MISSING_MISSION
	h.check("audit.missing_map_f9_written", writer.save(world, CampaignHost.QUICK_SLOT))
	h.check("audit.missing_map_slot_written", writer.save(world, 4))
	writer.state.mission = CacheFixture.SLICE_MISSION
	h.check("audit.blobless_written", writer.save(null, 6))

	for reading: bool in [true, false]:
		var tag: String = "audit.reading_%s" % ("on" if reading else "off")
		var hud: MissionHud = _hud()
		hud.visible = true
		var live: CampaignHost = _host(strings, dir)
		var live_state: CampaignState = live.start_new(1)
		live_state.mission = CacheFixture.SLICE_MISSION
		var main: SliceMain = TestMain.new() if reading else SliceMain.new()
		main._cache_dir = CacheFixture.cache_dir()
		main._balance = CacheFixture.balance()
		main.campaign = live
		main._hud = hud
		var line: String = TEXT_NO_MAP if reading else ""
		h.check("%s.f9_missing_map_refused" % tag, not main.quick_load())
		h.equal("%s.f9_missing_map_caption" % tag, hud.line_text(), line)
		h.equal("%s.f9_missing_map_status" % tag, main._status_note, "load refused: the cache has no " + MISSING_MISSION)
		hud.set_line("")
		main._failure_on_hud = ""
		h.check("%s.slot_missing_map_refused" % tag, not main.load_slot(4))
		h.equal("%s.slot_missing_map_caption" % tag, hud.line_text(), line)
		if reading:
			h.check("%s.caption_armed" % tag, main._failure_left > 0.0)
		else:
			h.equal("%s.reading_off_not_armed" % tag, main._failure_left, 0.0)
		main.free()
		hud.free()

	# A successful load takes a stale failure caption of ours down; a foreign caption stays.
	var hud2: MissionHud = _hud()
	hud2.visible = true
	var live2: CampaignHost = _host(strings, dir)
	var state2: CampaignState = live2.start_new(1)
	state2.mission = CacheFixture.SLICE_MISSION
	var main2: NoScreenMain = NoScreenMain.new()
	main2._cache_dir = CacheFixture.cache_dir()
	main2._balance = CacheFixture.balance()
	main2.campaign = live2
	main2._hud = hud2
	main2._tell_failure_if(true, SliceMain.FAIL_SAVE)
	h.equal("audit.stale_caption_up", hud2.line_text(), TEXT_SAVE)
	h.check("audit.blobless_slot_load_succeeds", main2.load_slot(6))
	h.equal("audit.slot_load_clears_the_caption", hud2.line_text(), "")
	h.equal("audit.slot_load_disarms_the_timer", main2._failure_left, 0.0)
	main2.free()
	hud2.free()


## A [MissionHud] built the way test_hud builds one, with the HUD's own caption label.
func _hud() -> MissionHud:
	var cache: CachePaths = CacheFixture.paths()
	var strings: Localization = Localization.from_cache(cache)
	var art: Art = Art.open(cache)
	var hud: MissionHud = MissionHud.new()
	hud.setup(art, strings, GameFont.load_from(cache, "font_2"),
		GameFont.load_from(cache, MissionHud.TEXT_FONT),
		GameFont.load_from(cache, MissionHud.SMALL_FONT), cache,
		CacheFixture.balance())
	return hud


func _host(strings: Localization, dir: String) -> CampaignHost:
	var host: CampaignHost = CampaignHost.create(CacheFixture.cache_dir(), CacheFixture.balance(), strings)
	host.save_dir = dir
	return host


func _make_dir(path: String) -> void:
	var _made: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))


## Makes [method AtomicFile.write] fail for *slot* without an engine error: a directory stands where the temporary file
## would be written, so the file cannot be opened and the write answers false.
func _jam(host: CampaignHost, slot: int) -> bool:
	var temporary: String = host.slot_path(slot) + AtomicFile.TEMP_SUFFIX
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temporary)) == OK


func _unjam(host: CampaignHost, slot: int) -> void:
	var temporary: String = host.slot_path(slot) + AtomicFile.TEMP_SUFFIX
	var _gone: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))


func _remove_tree(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	for name: String in dir.get_files():
		var _gone: Error = dir.remove(name)
	for sub: String in dir.get_directories():
		_remove_tree(path + "/" + sub)
	var _dropped: Error = DirAccess.remove_absolute(path)


## A node whose reading answers true, the seam tests/test_xxi_audio.gd uses.
class TestMain extends SliceMain:
	func _xxi_reading() -> bool:
		return true


## [TestMain] with no screen layer, for loads that end on the between-missions screen.
class NoScreenMain extends TestMain:
	func show_campaign_screen(_name: String) -> CampaignScreen:
		return null


	func close_campaign_screen() -> void:
		pass
