class_name DebriefingScreen
extends CampaignScreen

## docs/27 section 6.1's screen, and what its four buttons carry.
##
## The scoreboard is shown as the engine shows it: **four pairs**, each "In
## Mission" beside "In Campaign" (`Txtmod_d` 30 and 31), which is what named
## the record's four unknown fields.
##
## The two silent refusals of docs/27 section 3.4 are **named here**
## (docs/92 section 7.4): a survivor that was not a pool candidate, and one the
## full roster had no slot for, are both listed rather than simply gone -- in
## words, and only the second in the alert ramp.

const ID_TITLE: int = 10
const ID_KILLS: int = 20
const ID_LOSSES: int = 21
const ID_COMMENDATIONS: int = 22
const ID_RESULT: int = 23
const ID_IN_MISSION: int = 30
const ID_IN_CAMPAIGN: int = 31
const ID_EQUIPMENT_POINTS: int = 45
const ID_CONTINUE_BUTTON: int = 2
const ID_TRY_AGAIN: int = 3
## The action the defeat's *Load Game* button carries -- the shell's own
## name for it, so the one slot list serves both ways in.
const ACTION_LOAD: String = "load"
## `Txtmod_d` 14..19, by mission result.
const ID_RESULT_TEXT: Array[int] = [19, 15, 16, 17, 14]
## What the two refusals say. The original says neither, so both are the
## remake's own strings ([Localization]).
const KEY_GUEST: String = "debriefing.guest"
## Plate units; the squad column starts at 320.
const XXI_TABLE_WIDTH: float = 296.0
const KEY_SQUAD_FULL: String = "debriefing.squad_full"
## Sprint 316, the XXI start only ([method CampaignScreen.xxi_read]): the report as panes. Body units, so a pane's
## plate position is these plus [constant CampaignScreen.XXI_BODY_ORIGIN]. Nothing but where the same text sits.
const XXI_ROW: float = 34.0
const XXI_BANNER: Rect2 = Rect2(0.0, 28.0, 544.0, 36.0)
const XXI_TABLE_AT: Vector2 = Vector2(8.0, 80.0)
const XXI_TABLE_PANE: Rect2 = Rect2(0.0, 76.0, 312.0, 148.0)
const XXI_PAID_AT: Vector2 = Vector2(8.0, 242.0)
const XXI_PAID_PANE: Rect2 = Rect2(0.0, 236.0, 312.0, 80.0)
const XXI_SQUAD_AT: Vector2 = Vector2(336.0, 84.0)
const XXI_SQUAD_PANE: Vector2 = Vector2(324.0, 76.0)
const XXI_SQUAD_WIDTH: float = 200.0
const XXI_SQUAD_ROW: float = 30.0
const XXI_VERDICT_SIZE: int = 15

var report: Dictionary = {}
var board: ScoreRecord = null
## Instant Action has no campaign map or next mission. Its report returns to
## the level catalogue while keeping the ordinary retry.
var instant_action: bool = false


func xxi_backdrop_group() -> String:
	return "debrief"


func build() -> void:
	var title: Label = make_label(label_for(BANK_REPORT, ID_TITLE))
	title.position = Vector2(8.0, 0.0)
	dress_title(title)
	body().add_child(title)

	var outcome: int = DictRead.as_int(report.get("result", 1))
	var verdict: Label = make_label(label_for(BANK_REPORT,
		ID_RESULT_TEXT[clampi(outcome - 1, 0, ID_RESULT_TEXT.size() - 1)]))
	verdict.position = Vector2(8.0, 30.0)
	if xxi_read():
		_xxi_verdict(verdict, outcome)
	body().add_child(verdict)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(8.0, 64.0)
	grid.add_theme_constant_override("h_separation", 28)
	body().add_child(grid)
	grid.add_child(make_label(""))
	grid.add_child(make_label(label_for(BANK_REPORT, ID_IN_MISSION)))
	grid.add_child(make_label(label_for(BANK_REPORT, ID_IN_CAMPAIGN)))
	_pair(grid, ID_KILLS, board.kills, board.campaign_kills)
	_pair(grid, ID_LOSSES, board.losses, board.campaign_losses)
	_pair(grid, ID_RESULT, board.score, board.total)
	# The XXI table takes its half of the panel instead of huddling in the corner.
	if xxi_read():
		grid.add_theme_constant_override("h_separation", 24)
		grid.add_theme_constant_override("v_separation", 8)
		grid.custom_minimum_size = Vector2(XXI_TABLE_WIDTH, 0.0)
		for cell: Node in grid.get_children():
			(cell as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_xxi_table(grid, outcome)

	var paid: VBoxContainer = VBoxContainer.new()
	paid.position = XXI_PAID_AT if xxi_read() else Vector2(8.0, 176.0)
	body().add_child(paid)
	# `%d(+%d)` as the engine prints both (`0x0045E2E3`, `0x0045E38F`): the
	# purse and the counter as they stand after the payout, then the award.
	paid.add_child(make_label("%s %d(+%d)" % [
		label_for(BANK_REPORT, ID_EQUIPMENT_POINTS),
		DictRead.as_int(report.get("purse", 0)),
		DictRead.as_int(report.get("equipment_points", 0))]))
	paid.add_child(make_label("%s %d(+%d)" % [
		label_for(BANK_REPORT, ID_COMMENDATIONS),
		DictRead.as_int(report.get("medals", 0)),
		DictRead.as_int(report.get("commendations", 0))]))
	if xxi_read():
		paid.add_theme_constant_override("separation", 0)
		for line: Node in paid.get_children():
			_xxi_row(line as Label, INK_VALUE, XXI_ROW)

	var squad: VBoxContainer = VBoxContainer.new()
	squad.position = XXI_SQUAD_AT if xxi_read() else Vector2(320.0, 64.0)
	body().add_child(squad)
	if xxi_read():
		squad.add_theme_constant_override("separation", 0)
	var lost_lines: int = 0
	for entry: Variant in DictRead.as_array(report.get("recovered", [])):
		var row: Dictionary = entry
		var name_line: Label = make_label(DictRead.as_string(row["name"]))
		if xxi_read():
			_xxi_row(name_line, XXI_INK_ITEM, XXI_SQUAD_ROW)
		squad.add_child(name_line)
	# **Named, not silent.** The engine drops both of these without a word.
	#
	# The two are not the same news, though, and saying them the same way read
	# as a fault: a **guest** who does not join the squad is the ordinary end
	# of an escort -- all 26 of the shipped `pool_flag == 0` records a
	# campaign mission places for player 0 are named story characters -- while
	# a survivor left behind by a full squad is a soldier lost. So the guest
	# is written in the ordinary ink and only the loss takes the alert ramp,
	# and neither prints the reason's own identifier.
	for entry: Variant in DictRead.as_array(report.get("lost", [])):
		var row: Dictionary = entry
		var reason: String = DictRead.as_string(row["reason"])
		# An unknown reason keeps its id rather than borrowing a sentence
		# that would be wrong: a new refusal has to be given words here.
		var said: String = reason
		var key: String = reason_key(reason)
		if key != "":
			said = strings_own(key)
		var line: Label = make_label("%s -- %s" % [
			DictRead.as_string(row["name"]), said])
		if reason != MissionEnd.DROP_NOT_CANDIDATE:
			line.add_theme_color_override("font_color", unavailable_ink(BriefingText.RAMP_ALERT))
		if xxi_read():
			_xxi_row(line, line.get_theme_color("font_color") if line.has_theme_color_override("font_color")
				else XXI_INK_ITEM, XXI_SQUAD_ROW)
			# A long refusal wraps inside the pane; nothing is cut.
			line.custom_minimum_size.x = XXI_SQUAD_WIDTH
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lost_lines += 1
		squad.add_child(line)
	if xxi_read():
		_xxi_panes(outcome, squad.get_child_count(), lost_lines)

	var button_index: int = 0
	if instant_action:
		add_button("instant_levels", BANK_MISSION, ID_BACK, button_index)
		button_index += 1
		add_button("instant_replay", BANK_REPORT, ID_TRY_AGAIN, button_index)
		return
	if outcome >= ScoreRecord.RESULT_WON \
			and outcome <= ScoreRecord.RESULT_WON_GLORIOUS:
		add_button("advance", BANK_REPORT, ID_CONTINUE_BUTTON, button_index)
		button_index += 1
	add_button("replay", BANK_REPORT, ID_TRY_AGAIN, button_index)
	button_index += 1
	# **The remake's own button** (docs/92 section 7.27). The engine's
	# defeat offers *Try Again* alone, which restarts the mission from its
	# briefing; a player who would rather go back to a save made a few turns
	# earlier had to retry, open the pause menu and load from there. The
	# caption is the main menu's *Load Game* (`Txtmod_a` 104), the list is
	# the shell's, and *Back* from it returns here.
	if outcome == ScoreRecord.RESULT_DEFEAT:
		add_button(ACTION_LOAD, BANK_MENU, MainMenuScreen.ID_MENU_LOAD_GAME,
			button_index)


## The words a refusal is written in, or "" for one that has none yet.
static func reason_key(reason: String) -> String:
	if reason == MissionEnd.DROP_NOT_CANDIDATE:
		return KEY_GUEST
	if reason == MissionEnd.DROP_POOL_FULL:
		return KEY_SQUAD_FULL
	return ""


## The verdict as the banner's headline: mint for a win, amber for a defeat.
func _xxi_verdict(verdict: Label, outcome: int) -> void:
	verdict.position = Vector2(XXI_BANNER.position.x + 16.0, XXI_BANNER.position.y)
	verdict.custom_minimum_size = Vector2(XXI_BANNER.size.x - 32.0, XXI_BANNER.size.y)
	verdict.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	verdict.add_theme_font_size_override("font_size", XXI_VERDICT_SIZE)
	verdict.add_theme_color_override("font_color", _xxi_accent(outcome))


## Mint when the mission was won, amber when it was lost, neutral while it still runs.
func _xxi_accent(outcome: int) -> Color:
	if outcome >= ScoreRecord.RESULT_WON and outcome <= ScoreRecord.RESULT_WON_GLORIOUS:
		return XXI_ACCENT
	if outcome == ScoreRecord.RESULT_DEFEAT:
		return XXI_INK_UNAVAILABLE
	return XXI_INK_LABEL


## One line of a pane: *ink*, centred in a row *height* tall.
func _xxi_row(line: Label, ink: Color, height: float) -> void:
	line.custom_minimum_size.y = height
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_color", ink)


## The scoreboard's cells: dim headings, white figures, the result row in the verdict's colour.
func _xxi_table(grid: GridContainer, outcome: int) -> void:
	grid.position = XXI_TABLE_AT
	grid.add_theme_constant_override("v_separation", 0)
	var cells: Array[Node] = grid.get_children()
	for index: int in cells.size():
		var cell: Label = cells[index] as Label
		var row: int = index / 3
		var column: int = index % 3
		var ink: Color = INK_VALUE
		if row == 0:
			ink = XXI_INK_DISABLED
		elif column == 0:
			ink = XXI_INK_LABEL
		elif row == 3:
			ink = _xxi_accent(outcome)
		_xxi_row(cell, ink, XXI_ROW)
		if row > 0 and column > 0:
			cell.add_theme_font_size_override("font_size", XXI_VERDICT_SIZE)


## The panes behind the text, drawn once the text is laid down. *names* is how many lines the squad column holds.
func _xxi_panes(outcome: int, names: int, wrapped: int) -> void:
	var under: Control = xxi_decor()
	if under == null:
		return
	var at: Vector2 = XXI_BODY_ORIGIN
	var _banner: ColorRect = xxi_pane(Rect2(XXI_BANNER.position + at, XXI_BANNER.size), under, _xxi_accent(outcome))
	var table: Rect2 = Rect2(XXI_TABLE_PANE.position + at, XXI_TABLE_PANE.size)
	var _table: ColorRect = xxi_pane(table, under)
	for row: int in [1, 3]:
		var _band: ColorRect = xxi_band(Rect2(table.position.x + 4.0, XXI_TABLE_AT.y + at.y + XXI_ROW * float(row),
			table.size.x - 8.0, XXI_ROW), under)
	var _head: ColorRect = xxi_rule(Vector2(table.position.x + 4.0, XXI_TABLE_AT.y + at.y + XXI_ROW),
		table.size.x - 8.0, under)
	var paid: Rect2 = Rect2(XXI_PAID_PANE.position + at, XXI_PAID_PANE.size)
	var _paid: ColorRect = xxi_pane(paid, under)
	var _split: ColorRect = xxi_rule(Vector2(paid.position.x + 4.0, XXI_PAID_AT.y + at.y + XXI_ROW),
		paid.size.x - 8.0, under)
	if names > 0:
		var height: float = 16.0 + XXI_SQUAD_ROW * float(names) + 18.0 * float(wrapped)
		var _squad: ColorRect = xxi_pane(Rect2(XXI_SQUAD_PANE + at, Vector2(220.0, height)), under)


func _pair(grid: GridContainer, id: int, mission_half: int,
		campaign_half: int) -> void:
	grid.add_child(make_label(label_for(BANK_REPORT, id)))
	grid.add_child(make_label(str(mission_half)))
	grid.add_child(make_label(str(campaign_half)))
