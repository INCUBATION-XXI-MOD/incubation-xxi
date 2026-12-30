extends TestSuite

## Oracle boundary: specification-only. Sprint 320: the Instant Action level list takes its XXI pane look on the XXI path
## only; the rows keep their actions, their text, their rectangles and their paging, and the 1997 path draws nothing new.


func run(h: TestHarness) -> void:
	h.begin("xxi_mission_select", TestHarness.ORACLE_SPEC)
	var names: PackedStringArray = PackedStringArray(["_S_004", "_S_074"])
	var off: MissionSelectScreen = MissionSelectScreen.new()
	off.missions = names
	off.setup(null, null, null)
	var on: MissionSelectScreen = MissionSelectScreen.new()
	on.missions = names
	on.xxi_gate = func() -> bool: return true
	on.setup(null, null, null)

	h.check("msel.off_no_marks_layer", off._xxi_marks == null, "1997 list: no pane layer")
	h.check("msel.on_marks_layer", on._xxi_marks != null and on._xxi_marks.get_index() < on._rows.get_index(),
		"the pane layer sits under the rows")
	h.check("msel.on_pane_drawn", on._xxi_marks.get_child_count() > 6, "glass, edges, bar, bands and rules")
	h.equal("msel.on_rows_same_count", on._rows.get_child_count(), off._rows.get_child_count(), "same rows")
	var row_off: Button = off._rows.get_child(0) as Button
	var row_on: Button = on._rows.get_child(0) as Button
	h.equal("msel.row_text_same", row_on.text, row_off.text, "no text change")
	h.equal("msel.row_rect_same", [row_on.anchor_left, row_on.anchor_top, row_on.anchor_right, row_on.anchor_bottom],
		[row_off.anchor_left, row_off.anchor_top, row_off.anchor_right, row_off.anchor_bottom], "same rectangle")
	h.check("msel.row_still_toggle", row_on.toggle_mode and row_on.button_pressed == row_off.button_pressed
		and row_on.alignment == row_off.alignment, "same toggle state and alignment")
	h.check("msel.on_row_flat", row_on.get_theme_stylebox("normal") is StyleBoxEmpty
		and row_on.get_theme_stylebox("pressed") is StyleBoxFlat, "no picture face; the chosen row is lit glass")
	h.check("msel.chosen_bar", (row_on.get_theme_stylebox("pressed") as StyleBoxFlat).border_width_left > 0
		and (row_on.get_theme_stylebox("hover") as StyleBoxFlat).border_width_left == 0, "mint bar on the chosen row only")
	h.check("msel.off_row_unskinned", not row_off.has_theme_stylebox_override("hover_pressed"), "1997 row as before")
	h.equal("msel.actions_same", _actions(on), _actions(off), "the same actions in the same order")

	# Choosing another map redraws the rows and the marks; nothing piles up.
	var marks: int = on._xxi_marks.get_child_count()
	h.check("msel.select_works", on.select_mission("_S_074") and on.selected == "_S_074", "selection unchanged")
	h.equal("msel.redraw_does_not_pile_up", on._xxi_marks.get_child_count(), marks, "marks replaced, not added to")
	h.check("msel.chosen_follows", (on._rows.get_child(1) as Button).button_pressed
		and not (on._rows.get_child(0) as Button).button_pressed, "the lit row follows the selection")

	# A list longer than a page: the arrows move off the pane on XXI, the cue and the paging are as before.
	var many: PackedStringArray = PackedStringArray()
	for index: int in range(MissionSelectScreen.LIST_ROWS * 2 + 3):
		many.append("_S_%03d" % index)
	var long_off: MissionSelectScreen = MissionSelectScreen.new()
	long_off.missions = many
	long_off.setup(null, null, null)
	var long_on: MissionSelectScreen = MissionSelectScreen.new()
	long_on.missions = many
	long_on.xxi_gate = func() -> bool: return true
	long_on.setup(null, null, null)
	h.check("msel.long_scrolls_same", long_on.scrolls() == long_off.scrolls() and long_on.scrolls(), "paging unchanged")
	h.equal("msel.long_actions_same", _actions(long_on), _actions(long_off), "arrows keep their actions")
	h.equal("msel.long_page_marks", long_on._xxi_marks.get_child_count(), 6 + 5 + 9,
		"pane (6 pieces), five bands, nine rules")
	h.equal("msel.short_page_marks", on._xxi_marks.get_child_count(), 6 + 1 + 1, "two rows: one band, one rule")
	long_on.scroll(1)
	h.equal("msel.long_second_page", long_on.first_row, MissionSelectScreen.LIST_ROWS, "one page on")
	long_on.scroll(1)
	h.equal("msel.long_last_page", long_on.first_row, 13, "clamped to the end")
	h.equal("msel.last_page_rows", long_on._rows.get_child_count(), MissionSelectScreen.LIST_ROWS + 1,
		"ten rows of the 23 and the scroll cue")

	for screen: MissionSelectScreen in [off, on, long_off, long_on]:
		screen.free()


func _actions(screen: MissionSelectScreen) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	_collect(screen, found)
	found.sort()
	return found


func _collect(node: Node, found: PackedStringArray) -> void:
	for child: Node in node.get_children():
		var button: Button = child as Button
		if button != null:
			found.append("%s|%s|%d" % [button.text, button.toggle_mode, button.get_signal_connection_list("pressed").size()])
		_collect(child, found)
