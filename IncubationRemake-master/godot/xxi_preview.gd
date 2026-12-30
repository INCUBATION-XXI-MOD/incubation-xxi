extends SceneTree

## Sprint 88: the XXI preview's way into a mission (`XXI_Century_Mod_Build/Podglad_XXI.cmd` starts Godot with
## `--script` this file and `--mission=NAME`). It runs the game's own main scene and calls the game's own entry steps;
## it changes no rule, and nothing of it reaches a save format or the canonical hash beyond what a player's own
## entry into the mission writes.
##
##     godot --path godot --script res://xxi_preview.gd -- --mission=_C_141 [--hd=DIR --xxi-... flags]
##
## `--mission=NAME` alone builds the bare `.lev` past the campaign ([method SliceMain._boot], `BOOT_MISSION`): no
## pool and no mission start, so `_C_141` comes up with no soldier at all (its squad comes from the pool), and the
## opening view ([method SliceMain._begin_mission_view], where `--xxi-camera` and `--xxi-camera-views` act) is never
## run. So, once that boot has built the mission, this script enters it again the way the agent server's `enter` and
## every XXI board since sprint 49 did: campaign 1 started, the mission begun by the campaign host (its entry snapshot,
## the place interface up with the pool), the pool put on the mission's landing cells ([method landing_plan]). Then
## the player's own *Next player* (the HUD event the Enter key raises) runs the game's start: the opening view, then
## the hand-over to turn 1 -- including whatever the mission's script does on it (`_C_141` sends its aliens in from
## turn 1 at random, `_C_142` plays the computer's turn first).
##
## Without `--mission=` (or with `--campaign=`, `--sequence=`, `--credits` ahead of it) the script stands aside and
## the game runs exactly as without it ([method wanted]). `--xxi-entry=place` stops on the place interface instead of
## starting ([method starts]), so the player places and starts by hand. User data are the game's own `user://`: the
## mission-start autosaves the campaign entry writes land there, which is why the preview redirects `APPDATA`.
## A language switch reloads the main scene ([method SliceMain._restart]); the reloaded scene boots the bare
## `--mission=` again and this entry does not run a second time.
## Printed: one `xxi_preview ...` line after the entry and one after the start.

const MAIN_SCENE: String = "res://game/main.tscn"
const ENTRY_ARG: String = "--xxi-entry="
## [constant ENTRY_ARG]'s one value: stop on the place interface.
const ENTRY_PLACE: String = "place"
## The campaign whose squad enters the mission: campaign 1 seeds a squad, campaign 2 starts with an empty pool.
const CAMPAIGN: int = 1
## The facing every placed soldier is given: `aTransferUnitFromPoolToMap`'s fifth argument (docs/27 section 3.4).
## 1 is what every XXI board since sprint 49 placed with, so the entry's squad stands
## as on those boards; the place interface's own click derives it from the camera instead.
const FACING: int = 1
## Frames the bare `--mission=` boot runs before the entry rebuilds the mission. The boot defers nothing, so one would
## do; 4 is what every board's entry waited.
const SETTLE_FRAMES: int = 4
## Frames to wait for *Next player* to become available ([method SliceMain._event_available]: a human holds the turn
## and the mission is not over). On a freshly begun turn 0 it is available at once; the bound only keeps a refusal
## from waiting forever, and is reported when it runs out.
const START_WAIT_FRAMES: int = 120

var _main: SliceMain = null


func _initialize() -> void:
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	_main = packed.instantiate() as SliceMain
	root.add_child(_main)
	# What a launch with the main scene has: a language switch reloads it.
	current_scene = _main
	if wanted(_args()):
		_enter.call_deferred()


## The command line the game reads: the engine's arguments and the user's, as [method SliceMain._boot] joins them.
static func _args() -> PackedStringArray:
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	return args


## Whether the entry acts: exactly when the game itself boots straight into a mission ([method
## SliceMain.boot_choice] says `BOOT_MISSION`). An unknown name still counts: the game then shows its fallback
## mission, and that is the one entered.
static func wanted(args: PackedStringArray) -> bool:
	var choice: Dictionary = SliceMain.boot_choice(args, PackedStringArray(), "")
	return DictRead.as_string(choice["kind"]) == SliceMain.BOOT_MISSION


## Whether the entry runs the game's start itself (the default), or stops on the place interface
## (`--xxi-entry=place`). The last one given wins.
static func starts(args: PackedStringArray) -> bool:
	var value: String = ""
	for arg: String in args:
		if arg.begins_with(ENTRY_ARG):
			value = arg.substr(ENTRY_ARG.length())
	return value != ENTRY_PLACE


## Where each pool record goes: the record at `index` on `cells[index * 2 % cells.size()]` (every second landing
## cell, as the boards placed them), or, when that cell is already taken, the first free one in order. One cell per
## record, at most `cells.size()` records; the result is in pool order.
static func landing_plan(records: int, cells: Array[Vector2i]) -> Array[Vector2i]:
	var plan: Array[Vector2i] = []
	if cells.is_empty():
		return plan
	for index: int in mini(records, cells.size()):
		var at: Vector2i = cells[index * 2 % cells.size()]
		if plan.has(at):
			for cell: Vector2i in cells:
				if not plan.has(cell):
					at = cell
					break
		plan.append(at)
	return plan


## The world's soldiers (player 0) and aliens (player 255).
static func unit_counts(world: World) -> Vector2i:
	var counts: Vector2i = Vector2i.ZERO
	if world == null:
		return counts
	for slot: int in world.unit_slots():
		var player: int = DictRead.as_int(world.unit_view(slot)["player"])
		if player == 0:
			counts.x += 1
		elif player == UnitState.PLAYER_ALIEN:
			counts.y += 1
	return counts


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _enter() -> void:
	await _frames(SETTLE_FRAMES)
	var mission: String = _main._mission
	if _main.world == null or _main.campaign == null or mission == "":
		push_warning("xxi_preview: no mission was built; the game is left as it is")
		_entered(false)
		return
	var _state: CampaignState = _main.campaign.start_new(CAMPAIGN, _main.settings.difficulty)
	_main.campaign.state.mission = mission
	_main.shell.close()
	_main.close_campaign_screen()
	_main._build(mission)
	if _main.world == null:
		push_warning("xxi_preview: %s could not be built again" % mission)
		_entered(false)
		return
	_main.campaign.begin_mission(_main.world)
	_main._open_deployment_or_start()
	var roster: PackedInt32Array = _main.campaign.state.roster.occupied_slots()
	var plan: Array[Vector2i] = landing_plan(roster.size(), _main.campaign.deployment_cells())
	var placed: PackedInt32Array = PackedInt32Array()
	for index: int in plan.size():
		var done: Dictionary = _main.place_from_roster(roster[index], plan[index].x, plan[index].y, FACING)
		if DictRead.as_string(done["result"]) == World.DEPLOY_OK:
			placed.append(DictRead.as_int(done["slot"]))
	var counts: Vector2i = unit_counts(_main.world)
	print("xxi_preview: %s entered, pool %d, placed %s, soldiers %d, aliens %d, placing %s" % [mission, roster.size(),
		placed, counts.x, counts.y, _main._deploying()])
	if not starts(_args()) or not _main._deploying():
		_entered(false)
		return
	var waited: int = 0
	while waited < START_WAIT_FRAMES and not _main._event_available(HudTables.EVENT_NEXT_PLAYER):
		await process_frame
		waited += 1
	# The player's Enter: the opening view, then the hand-over to turn 1.
	_main._on_hud_event(HudTables.EVENT_NEXT_PLAYER)
	var world: World = _main.world
	print("xxi_preview: %s started: turn %d, player %d, placing %s" % [mission, world.turn.turn,
		world.turn.current_player, _main._deploying()])
	if _main._deploying():
		push_warning("xxi_preview: %s: the start was refused (waited %d frames); the place interface stays up"
			% [mission, waited])
	_entered(not _main._deploying())


## Called once, when the entry is over (`started`: the game's start has run). Nothing here: the game goes on as
## usual. A capture script that extends this file takes its frames from here.
func _entered(_started: bool) -> void:
	pass
