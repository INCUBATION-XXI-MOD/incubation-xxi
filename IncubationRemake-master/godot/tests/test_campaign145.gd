extends TestSuite

## The XXI briefing skin over the WHOLE campaign (sprint 145, `--xxi-briefing=DIR`, off by default).
##
## Oracle boundary: **specification-only**. It is the remake's own presentation: nothing here compares with the original. Sprint 136 judged the
## skin on two missions; this suite walks every shipped `_C_` briefing in the cache (both blocks, both canvases the project draws) and asserts
## what an owner must never see once the skin is on: a block whose lines run past the text column without the label scrolling, a marker on a
## blank line, a picture that is the 1997 "no picture" placeholder, a right pane with an empty box or a hero that does not fill its pane, a
## text column or card outside its pane.

const SCRATCH_DIR: String = "user://tests/campaign145"
const CANVASES: Array[Vector2] = [Vector2(640.0, 480.0), Vector2(868.0, 480.0)]
## The right pane may leave this much glass under its last part (units). The single hint card is the one part with a size cap, so on the 4:3
## canvas a mission with one card leaves 60 units (an eighth of the pane) of calm glass under it by design; more than that is a layout fault.
const GAP_MAX: float = 64.0
## 1997's own overlong blocks: they scroll (a bar) once the size is at the floor and the spacing at its tightest. More than this many on the 4:3
## canvas is a regression of the fit, not of the data.
const SCROLL_MAX: int = 8


func run(h: TestHarness) -> void:
	h.begin("campaign145", TestHarness.ORACLE_SPEC)
	if CacheFixture.cache_dir().is_empty():
		h.check("campaign145.cache_present", false, CacheFixture.refusal())
		return
	var dir: String = SCRATCH_DIR
	_write_pack(dir)
	var skin: XxiBriefingSkin = XxiBriefingSkin.from_args(PackedStringArray(["--xxi-briefing=" + dir]), "C:/hd")
	if not h.check("campaign145.pack_taken", skin != null):
		return
	var missions: PackedStringArray = _missions()
	h.check("campaign145.walks_the_whole_campaign", missions.size() >= 70, "got %d" % missions.size())
	var paths: CachePaths = CacheFixture.paths()
	var art: Art = Art.open(paths)
	_placeholders(h)
	_signs(h)
	var scrolling: Array[String] = []
	var empty_glass: Array[String] = []
	var broken: Array[String] = []
	var marks: Array[String] = []
	var still_cards: int = 0
	for mission: String in missions:
		var document: Dictionary = CacheFixture.read_json("%s/text/briefing/%s.json" % [CacheFixture.cache_dir(), mission])
		var blocks: Dictionary = DictRead.as_dict(document.get("blocks", {}))
		skin.set_mission(mission, "Place of %s" % mission)
		for block: String in ["A0", "C0"]:
			var spans: Array = DictRead.as_array(blocks.get(block, []))
			if spans.is_empty():
				continue
			var key: String = "pictures" if block == "A0" else "tips"
			var naturals: Array[Vector2] = []
			var words: PackedStringArray = PackedStringArray()
			for entry: Variant in DictRead.as_array(document.get(key, [])):
				var row: Dictionary = DictRead.as_dict(entry)
				var name: String = DictRead.as_string(row.get("picture", ""))
				if name == "" or XxiBriefingSkin.is_placeholder(name):
					continue
				var texture: Texture2D = art.briefing_picture(name) if art != null else null
				if texture == null:
					continue
				naturals.append(Vector2(float(texture.get_width()), float(texture.get_height())))
				words.append("\n".join(DictRead.to_strings(row.get("descriptions", []))))
			var bad_roles: String = _roles_check(spans)
			if bad_roles != "":
				marks.append("%s %s: %s" % [mission, block, bad_roles])
			for canvas: Vector2 in CANVASES:
				for still: bool in [true, false]:
					var tag: String = "%s.%s.%dx%d.%s" % [mission, block, int(canvas.x), int(canvas.y), "still" if still else "first"]
					var plan: Dictionary = skin.arrange(canvas, naturals, words, still)
					var fault: String = _plan_fault(plan, still, naturals.size())
					if fault != "":
						broken.append("%s: %s" % [tag, fault])
					var gap: float = _gap(plan)
					if gap > GAP_MAX:
						empty_glass.append("%s: %.0f units of empty glass" % [tag, gap])
					if still and naturals.is_empty():
						still_cards += 1
						var dossier: Rect2 = plan["dossier"]
						if dossier.size.y <= 0.0:
							broken.append("%s: no picture, a still and no mission card" % tag)
				# The text: the skin's own fit (size, then line spacing), then what is left taller than the column scrolls.
				var plan_now: Dictionary = skin.arrange(canvas, naturals, words, true)
				var column: Rect2 = plan_now["text"]
				var label: BriefingText = BriefingText.create(paths, false)
				skin.reset_text_size(label)
				skin.dress_text(label)
				label.size = column.size
				label.show_block(spans)
				var steps: int = 0
				while steps < 40 and skin.fit_text(label):
					steps += 1
				var taller: bool = float(label.get_content_height()) > column.size.y + 2.0
				if taller:
					if skin.body_px() != XxiBriefingSkin.BODY_FLOOR:
						broken.append("%s.%s: taller than the column above the size floor (%d px)" % [mission, block, skin.body_px()])
					elif int(canvas.x) == 640:
						scrolling.append("%s.%s" % [mission, block])
				label.free()
	h.check("campaign145.no_marker_on_a_blank_line", marks.is_empty(), "; ".join(marks.slice(0, 6)))
	h.check("campaign145.layout_inside_the_panes_everywhere", broken.is_empty(), "%d faults: %s" % [broken.size(), "; ".join(broken.slice(0, 5))])
	h.check("campaign145.no_empty_glass_under_the_hero", empty_glass.is_empty(), "%d: %s" % [empty_glass.size(), "; ".join(empty_glass.slice(0, 5))])
	h.check("campaign145.text_fits_or_scrolls_at_the_floor_only", scrolling.size() <= SCROLL_MAX,
		"%d scroll at the floor: %s" % [scrolling.size(), ", ".join(scrolling)])
	h.check("campaign145.the_mission_card_stood_in_where_a_still_had_no_card", still_cards > 0, "%d" % still_cards)


func _placeholders(h: TestHarness) -> void:
	h.check("placeholder.none", XxiBriefingSkin.is_placeholder("None"))
	h.check("placeholder.nopic", XxiBriefingSkin.is_placeholder("Nopic") and XxiBriefingSkin.is_placeholder("nopic"))
	h.check("placeholder.real_picture_is_not", not XxiBriefingSkin.is_placeholder("br_151_0") and not XxiBriefingSkin.is_placeholder("Bratt"))


## The campaign's briefing names: `_C_*` documents of the cache.
func _missions() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(CacheFixture.cache_dir().path_join("text/briefing"))
	if dir == null:
		return out
	for file: String in dir.get_files():
		if file.begins_with("_C_") and file.ends_with(".json"):
			out.append(file.get_basename())
	out.sort()
	return out


## A paragraph of blanks must not get a victory/defeat marker: its role is the plain body.
func _roles_check(spans: Array) -> String:
	var roles: PackedInt32Array = XxiBriefingSkin.roles_for(spans)
	var paragraph: int = 0
	var seen: Dictionary = {}
	for entry: Variant in spans:
		var span: Dictionary = DictRead.as_dict(entry)
		paragraph += DictRead.as_int(span.get("breaks", 0))
		var text: String = DictRead.as_string(span.get("text", ""))
		if text.strip_edges() != "":
			seen[paragraph] = true
	var blanks: PackedStringArray = PackedStringArray()
	for p: int in range(roles.size()):
		if not seen.has(p) and roles[p] != XxiBriefingSkin.ROLE_BODY:
			blanks.append(str(p))
	return "" if blanks.is_empty() else "blank paragraphs marked: " + ",".join(blanks)


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return outer.grow(0.5).encloses(inner)


## What is wrong with a plan (empty when nothing): parts outside their pane, an empty hero, the text column overlapping the hero.
func _plan_fault(plan: Dictionary, still: bool, count: int) -> String:
	var left: Rect2 = plan["left"]
	var right: Rect2 = plan["right"]
	var text: Rect2 = plan["text"]
	var hero: Rect2 = plan["hero"]
	if text.size.x < 100.0 or text.size.y < 100.0 or not _inside(text, left):
		return "text column %s outside the left pane" % [text]
	if hero.size.x < 50.0 or hero.size.y < 50.0 or not _inside(hero, right):
		return "hero %s outside the right pane" % [hero]
	var dossier: Rect2 = plan["dossier"]
	if dossier.size.y > 0.0 and (not _inside(dossier, right) or dossier.intersects(hero.grow(-0.5))):
		return "mission card %s outside the pane or over the hero" % [dossier]
	for slot: Variant in DictRead.as_array(plan["slots"]):
		var s: Dictionary = DictRead.as_dict(slot)
		if DictRead.as_bool(s.get("hero", false)):
			continue
		var card: Rect2 = s["card"]
		if not _inside(card, right) or card.intersects(hero.grow(-0.5)) or card.size.x < 20.0 or card.size.y < 20.0:
			return "card %s outside the pane, over the hero or empty" % [card]
		var pic: Rect2 = s["pic"]
		if pic.size.x < 8.0 or pic.size.y < 8.0:
			return "card picture %s is a speck" % [pic]
	if not still and count == 0:
		var strip_words: String = plan["hero_text"]
		if strip_words.is_empty():
			return "plate without its mission words"
	return ""


## The glass the right pane leaves under its last part, in units.
func _gap(plan: Dictionary) -> float:
	var right: Rect2 = plan["right"]
	var hero: Rect2 = plan["hero"]
	var low: float = hero.end.y
	var dossier: Rect2 = plan["dossier"]
	if dossier.size.y > 0.0:
		low = maxf(low, dossier.end.y)
	var objective: Rect2 = plan.get("objective", Rect2())
	if objective.size.y > 0.0:
		low = maxf(low, objective.end.y)
	for slot: Variant in DictRead.as_array(plan["slots"]):
		var s: Dictionary = DictRead.as_dict(slot)
		if not DictRead.as_bool(s.get("hero", false)):
			var card: Rect2 = s["card"]
			low = maxf(low, card.end.y)
	return right.end.y - 12.0 - low


func _write_pack(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.4, 0.3, 1.0))
	var nine: Dictionary = {}
	var tiles: Dictionary = {}
	var colours: Dictionary = {}
	for name: String in XxiBriefingSkin.NINE_NAMES:
		nine[name] = {"file": name + ".png", "margin": [2, 2, 2, 2], "inner": [3, 3, 3, 3]}
		image.save_png(dir.path_join(name + ".png"))
	for name: String in XxiBriefingSkin.TILE_NAMES:
		tiles[name] = {"file": name + ".png"}
		image.save_png(dir.path_join(name + ".png"))
	for name: String in XxiBriefingSkin.COLOR_NAMES:
		colours[name] = [10, 200, 120]
	var layout: Dictionary = {"schema": XxiBriefingSkin.SCHEMA, "scale": 2.5, "fonts": {"regular": "a.ttf", "bold": "b.ttf",
		"stencil": "c.ttf"}, "colors": colours, "tiles": tiles, "nine": nine, "heroes": {}}
	var file: FileAccess = FileAccess.open(dir.path_join("layout.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(layout))
		file.close()


## The campaign map's sign placement (sprint 145): two signs on neighbouring cells are drawn apart, a location outside the picture window is drawn
## at its edge, everything else stays where the engine put it.
func _signs(h: TestHarness) -> void:
	var skin: XxiMapSkin = XxiMapSkin.new()
	skin.set("_ids", PackedInt32Array([1, 2, 3, 4]))
	var clip: Rect2 = Rect2(9.6, 39.6, 435.2, 390.8)
	var points: Dictionary = {1: Vector2(200.0, 200.0), 2: Vector2(206.0, 203.0), 3: Vector2(1.1, 300.0), 4: Vector2(120.0, 100.0)}
	var placed: Dictionary = skin.sign_places(points, clip)
	var at: Dictionary = DictRead.as_dict(placed["at"])
	var truth: Dictionary = DictRead.as_dict(placed["true"])
	var a: Vector2 = at[1]
	var b: Vector2 = at[2]
	h.check("signs.neighbours_drawn_apart", a.distance_to(b) >= XxiMapSkin.SIGN_APART - 1.0, "%.1f" % a.distance_to(b))
	var edge: Vector2 = at[3]
	h.check("signs.outside_point_drawn_inside_the_window", clip.has_point(edge), "%s" % [edge])
	skin.set("_shown_signs", at)
	var reach: float = XxiMapSkin.SIGN_R * 1.3
	h.equal("signs.edge_pick", skin.sign_at(edge, reach), 3)
	h.equal("signs.separated_first_pick", skin.sign_at(a, reach), 1)
	h.equal("signs.separated_second_pick", skin.sign_at(b, reach), 2)
	h.equal("signs.miss_keeps_world_pick", skin.sign_at(Vector2(300.0, 300.0), reach), -1)
	var alone: Vector2 = at[4]
	h.check("signs.a_lone_sign_does_not_move", alone == Vector2(120.0, 100.0), "%s" % [alone])
	var near_edge: Dictionary = DictRead.as_dict(skin.sign_places({1: Vector2(12.0, 200.0)}, clip)["at"])
	var ne: Vector2 = near_edge[1]
	h.check("signs.ring_never_cut_by_the_frame", ne.x >= clip.position.x + XxiMapSkin.SIGN_EDGE - 0.01, "%s" % [ne])
	var t3: Vector2 = truth[3]
	h.check("signs.true_points_are_reported_unchanged", t3 == Vector2(1.1, 300.0) and at.size() == 4)
	var again: Dictionary = skin.sign_places(points, clip)
	h.check("signs.deterministic", DictRead.as_dict(again["at"]) == at)
	var same: Dictionary = skin.sign_places({1: Vector2(100.0, 100.0), 2: Vector2(100.0, 100.0)}, clip)
	var s1: Vector2 = DictRead.as_dict(same["at"])[1]
	var s2: Vector2 = DictRead.as_dict(same["at"])[2]
	h.check("signs.coincident_points_still_separate", s1.distance_to(s2) >= XxiMapSkin.SIGN_APART - 1.0)
	# Round 2: every alternate destination is one hollow ring; only the active one (the hovered, else the first) is the filled bullseye.
	var kinds: Array[String] = []
	for id: int in [1, 2, 3, 4]:
		kinds.append(skin.sign_kind(id))
	h.equal("signs.at_rest_the_first_is_the_one_bullseye_the_rest_rings", kinds, ["bullseye", "ring", "ring", "ring"] as Array[String])
	skin.set_hover(3, null)
	var hovered: Array[String] = []
	for id: int in [1, 2, 3, 4]:
		hovered.append(skin.sign_kind(id))
	h.equal("signs.hovered_one_is_the_one_bullseye_alternates_stay_rings", hovered, ["ring", "ring", "bullseye", "ring"] as Array[String])
	h.check("signs.ring_is_a_thin_hollow_stroke", XxiMapSkin.SIGN_RING_W <= 3.0 and XxiMapSkin.SIGN_RING_R < XxiMapSkin.SIGN_R)
	skin.free()
