extends TestSuite

## Oracle boundary: specification-only. ui_1218: the painted backdrops of the save/load list, the mission report and the
## recruit window exist only when `--xxi-screens=` names a pack, and each group (or the whole family) has its own off
## switch. The skin only builds a graded picture; it never touches what the screen decides.

const SKIN = preload("res://game/screens/xxi_screen_skin.gd")
const PACK: String = "user://ui1218_pack"


func _write_pack(schema: String, dim: float) -> void:
	var _made: int = DirAccess.make_dir_recursive_absolute(PACK)
	var image: Image = Image.create(8, 4, false, Image.FORMAT_RGB8)
	image.fill(Color(0.4, 0.5, 0.4))
	var _saved: int = image.save_png(PACK.path_join("a.png"))
	var layout: Dictionary = {"schema": schema, "groups": {
		"saveload": {"file": "a.png", "dim": dim, "green": 0.3, "vignette": 0.5},
		"debrief": {"file": "missing.png", "dim": 0.6, "green": 0.3, "vignette": 0.5},
		"recruit": {"file": "a.png", "dim": 0.6, "green": 0.3},
		"loading": {"variants": [{"file": "a.png", "dim": 0.5, "green": 0.9, "vignette": 0.4},
			{"file": "a.png", "dim": 0.7, "green": 0.1, "vignette": 0.4}]},
		"credits": {"variants": []}}}
	var file: FileAccess = FileAccess.open(PACK.path_join("layout.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(layout))
	file.close()


func run(h: TestHarness) -> void:
	h.begin("xxi_screens", TestHarness.ORACLE_SPEC)
	var none: PackedStringArray = PackedStringArray(["--hd=x"])
	h.equal("args.no_pack", SKIN.dir_from_args(none), "", "no flag, no pack")
	h.check("backdrop.none_without_flag", SKIN.backdrop(none, "saveload") == null, "no --xxi-screens=: nothing")
	var on: PackedStringArray = PackedStringArray(["--xxi-screens=" + PACK])
	h.equal("args.pack", SKIN.dir_from_args(on), PACK, "the named directory")
	h.check("off.group", SKIN.is_off(PackedStringArray(["--xxi-off=map,saveload"]), "saveload"), "named off")
	h.check("off.other_group_stays", not SKIN.is_off(PackedStringArray(["--xxi-off=saveload"]), "debrief"),
		"only the named group")
	h.check("off.family", SKIN.is_off(PackedStringArray(["--xxi-off=screens"]), "recruit"), "the whole family")
	h.check("off.unrelated", not SKIN.is_off(PackedStringArray(["--xxi-off=menu"]), "recruit"), "menu is not ours")
	_write_pack("xxi.screens/1", 0.6)
	var view: TextureRect = SKIN.backdrop(on, "saveload")
	h.check("backdrop.built", view != null, "a readable pack gives a backdrop")
	if view != null:
		var grade: ShaderMaterial = view.material as ShaderMaterial
		h.check("backdrop.graded", grade != null and is_equal_approx(DictRead.as_float(grade.get_shader_parameter("dim")), 0.6),
			"the pack's dim is the shader's")
		h.equal("backdrop.click_through", view.mouse_filter, Control.MOUSE_FILTER_IGNORE, "never eats a click")
		view.free()
	var off: PackedStringArray = PackedStringArray(["--xxi-screens=" + PACK, "--xxi-off=saveload"])
	h.check("backdrop.off_group", SKIN.backdrop(off, "saveload") == null, "switched off")
	h.check("backdrop.empty_group", SKIN.backdrop(on, "") == null, "a screen with no group")
	h.check("backdrop.missing_file", SKIN.backdrop(on, "debrief") == null, "a missing still is refused whole")
	h.check("backdrop.missing_key", SKIN.backdrop(on, "recruit") == null, "a missing grade value is refused whole")
	h.check("backdrop.unknown_group", SKIN.backdrop(on, "nowhere") == null, "no such group in the pack")
	_write_pack("xxi.screens/9", 0.6)
	h.check("backdrop.bad_schema", SKIN.backdrop(on, "saveload") == null, "wrong schema refused")
	_write_pack("xxi.screens/1", 1.5)
	h.check("backdrop.bad_range", SKIN.backdrop(on, "saveload") == null, "dim above 1 refused")
	h.equal("entry.not_object", SKIN.entry([], "saveload")[0], "layout.json is not a JSON object", "named refusal")
	_write_pack("xxi.screens/1", 0.6)
	var variants: Array = SKIN.entry(JSON.parse_string(FileAccess.get_file_as_string(PACK.path_join("layout.json"))), "loading", 1)
	h.equal("variants.pick_one", DictRead.as_float(DictRead.as_dict(variants[1])["dim"]), 0.7, "pick 1 is the second still")
	var wrapped: Array = SKIN.entry(JSON.parse_string(FileAccess.get_file_as_string(PACK.path_join("layout.json"))), "loading", 4)
	h.equal("variants.pick_wraps", DictRead.as_float(DictRead.as_dict(wrapped[1])["dim"]), 0.5, "the pick wraps modulo the count")
	h.check("variants.pick_arg", SKIN.pick_from_args(PackedStringArray(["--xxi-screens-pick=3"])) == 3, "QA switch")
	var picked_view: TextureRect = SKIN.backdrop(PackedStringArray(["--xxi-screens=" + PACK, "--xxi-screens-pick=1"]), "loading")
	h.check("variants.backdrop", picked_view != null and is_equal_approx(DictRead.as_float(
		(picked_view.material as ShaderMaterial).get_shader_parameter("dim")), 0.7), "the picked variant is drawn")
	if picked_view != null:
		picked_view.free()
	h.check("variants.empty_refused", SKIN.backdrop(on, "credits") == null, "a group with no variants is refused by name")
	var slots: SaveSlotsScreen = SaveSlotsScreen.new()
	var report: DebriefingScreen = DebriefingScreen.new()
	var hire: RecruitScreen = RecruitScreen.new()
	var items: ItemListScreen = ItemListScreen.new()
	var roster: UnitMenuScreen = UnitMenuScreen.new()
	var roll: CreditsScreen = CreditsScreen.new()
	var wait: MessageScreen = MessageScreen.new()
	var plain: CampaignScreen = CampaignScreen.new()
	h.equal("group.save_slots", slots.xxi_backdrop_group(), "saveload", "the list")
	h.equal("group.debrief", report.xxi_backdrop_group(), "debrief", "the mission report")
	h.equal("group.recruit", hire.xxi_backdrop_group(), "recruit", "the recruit window")
	h.equal("group.catalogue", items.xxi_backdrop_group(), "catalogue", "the item lists")
	h.equal("group.soldier", roster.xxi_backdrop_group(), "soldier", "the unit menu")
	h.equal("group.credits", roll.xxi_backdrop_group(), "credits", "the roll")
	h.equal("group.loading", wait.xxi_backdrop_group(), "loading", "the please-wait screen")
	h.equal("group.base_none", plain.xxi_backdrop_group(), "", "every other screen is as it was")
	for group: String in SKIN.GROUPS:
		h.check("group.known_%s" % group, not group.is_empty(), "the list the pack builder writes")
	# Use an actual graded still and the same refresh as the open screen in apply_graphics.
	var gate: Dictionary = {"open": true}
	for screen: CampaignScreen in [items, roster, roll, wait]:
		screen.xxi_gate = func() -> bool: return DictRead.as_bool(gate["open"])
		screen._root = Control.new()
		screen.add_child(screen._root)
		var plate: Control = screen.gui_layer()
		screen._backdrop_index = 1
		screen._body = screen.gui_layer()
		screen._install_backdrop(on, "saveload")
		var still: TextureRect = screen._backdrop
		var key: String = "switch." + screen.xxi_backdrop_group()
		h.check(key + ".order", still.get_index() > plate.get_index() and still.get_index() < screen._body.get_index())
		gate["open"] = false
		screen.refresh_xxi_backdrop()
		h.check(key + ".original", plate.visible and not still.visible and not screen._backdrop_frame.visible)
		gate["open"] = true
		screen.refresh_xxi_backdrop()
		h.check(key + ".enhanced", screen._backdrop == still and still.visible and screen._backdrop_frame.visible)
	slots.free()
	report.free()
	hire.free()
	items.free()
	roster.free()
	roll.free()
	wait.free()
	plain.free()
