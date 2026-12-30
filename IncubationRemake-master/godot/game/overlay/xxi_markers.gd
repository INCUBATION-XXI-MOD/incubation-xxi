class_name XxiMarkers
extends Node3D

## Sprint 77, `--xxi-markers` (an experiment, off by default): three roles of the
## battle interface's in-world marks drawn as light on the floor the unit stands
## on, after the painted direction 4 of `XXI_Century_Mod_Build/qa/sprint76`:
##
## * the **acting** (selected) soldier: a warm filled disc with a bridged ring;
## * the **other squad members** (the selection's side): a thin, weaker ring;
## * the **aimed-at creature** (the pointer on an enemy under a hit band): a
##   cold green ring with four ticks.
##
## While it is on, the 1997 green four-corner frame on the selection's own cell
## (state 50, [GroundSprites]) is left out -- the disc takes its place; every
## other mark, the hit bands included, is drawn as before. *Enhanced* preset
## only, like the other XXI layers, so ORIGINAL and SMOOTH never show it.
##
## **Technique.** One flat quad per marked unit at its cell's floor height plus
## [constant LIFT], depth-tested (walls, crates and bodies in front hide it), with
## `xxi_markers.gdshader`: each pixel reconstructs the surface the frame shows
## from the depth buffer and lights *that* surface, faded where it is not at the
## floor's height, so the light lands on the floor rather than floating as a
## sticker. Godot's [Decal] is not drawn by the Compatibility renderer, and a
## real light (an OmniLight3D or SpotLight3D) lights the bodies too and takes a
## per-object light slot from the hall's lamps; see the sprint's NOTES.
##
## **Sprint 78** (the same flag): the marks two to three times stronger (the acting
## disc and its spill about 1.3 fields wide, eased on a lit floor and rolled off
## below white so the grain stays); the creature's ring seated on its **body** (the
## body's box, not its cell) and cut where the 1997 hit band and pointer frame
## are drawn, so neither hides the other; and the acting soldier's **plate** over
## the head -- its name and its action points as pips, the same two values the
## unit panel shows -- in Inter (SIL OFL 1.1, `fonts/`), anchored to the body,
## clipped to the mission window and faded at its edges ([XxiMarkerPlate]).
##
## **Sprint 79** (the same flag): on a raised top (a crate) the acting disc is
## fitted to the cell ([constant RAISED_FIT]) and every acting light dims softly
## where its surface ends or a raised block stands in front ([method surroundings],
## the shader's `soft_edge`); the creature's ring is a stronger cold green ring with
## a glow and outer arcs, and reads through what stands in front of it as a dashed
## line (`xxi_markers_target.gdshader`).
##
## **Sprint 89** (the same flag, part 2; qa/sprint89/NOTES.md): the 1997 rule stays
## (the movement digits under the pointer, the hit bands, both drawn by
## [GroundSprites] as before) and four guides are laid on top, each its own
## `--xxi-off=` part ([constant OFF_PARTS]): the faint outline of the acting
## soldier's reach (`mkreach`: the cells the selection's move map marks
## reachable; left out while a line of fire is drawn); the path to the cell under the pointer (sprint 95: ending
## short of the 1997 pointer, no ring of its own) (`mkpath`: [method World.walk_path], the engine's own walk over that move
## map); the line of fire, chevrons from the acting disc to the creature's ring
## (`mkfire`); and the acting ring as a dashed line where a crate stands in front
## of it or the soldier stands on one (`mkhidden`, `xxi_markers_hidden.gdshader`).
## The geometry is [XxiMarkerGuides]; the guides are held out of the picture
## while a sequence plays or a body walks ([method hold_guides]), so the line of
## fire never stands beside the `--xxi-fx` tracers.
##
## **It reads the world and never writes it.** Nothing here reaches `core/`, a
## save or the canonical hash; [method refresh] is fed from the same call site as
## [method GroundSprites.refresh].

const ARG: String = "--xxi-markers"
const SHADER: String = "res://game/overlay/xxi_markers.gdshader"
## Sprint 79: the creature's ring, drawn without the depth test (a dashed line
## where a crate or its own body stands in front of it).
const SHADER_TARGET: String = "res://game/overlay/xxi_markers_target.gdshader"
## Clear of the floor, in Godot units (the fx layer's floor marks use the same).
const LIFT: float = 0.03
## The quad's side, in metres: a little over one field so the spill can reach
## past the ring; what lands off the floor is faded by the shader.
const QUAD_SIZE: float = 3.8
## Draw order in the transparent pass: see [method _init].
const PRIORITY: int = Material.RENDER_PRIORITY_MIN + 3
## Roles.
const ROLE_ACTING: int = 0
const ROLE_SQUAD: int = 1
const ROLE_TARGET: int = 2
## Sprint 89: the path's destination ring (on the cell under the pointer) and the
## acting soldier's dashed line; neither is a unit's role in [method roles_for].
## Sprint 95: the destination ring is no longer laid (it doubled the 1997 pointer's
## arrows, [constant PATH_END_CLEAR]); its material stays, so the roles keep their indices.
const ROLE_DEST: int = 3
const ROLE_HIDDEN: int = 4
const SHADER_HIDDEN: String = "res://game/overlay/xxi_markers_hidden.gdshader"
const SHADER_GUIDE: String = "res://game/overlay/xxi_markers_guide.gdshader"
## Sprint 89: the four parts' `--xxi-off=` names ([constant XxiLighting.OFF_PARTS]).
const OFF_REACH: String = "mkreach"
const OFF_PATH: String = "mkpath"
const OFF_FIRE: String = "mkfire"
const OFF_HIDDEN: String = "mkhidden"
const OFF_PARTS: Array[String] = [OFF_REACH, OFF_PATH, OFF_FIRE, OFF_HIDDEN]
## The guides' looks ([constant SHADER_GUIDE]'s parameters; linear colours,
## metres). The outline is faint (the floor and the units stay first); the path
## is the disc's warm light as a line; the line of fire is chevrons running from
## the disc's warm white to the creature ring's green.
##
## Sprint 95 (qa/sprint89/critique.md, the round the critic left open): the outline back to about 70 % of
## sprint 89's first round (core 0.35 -> 0.5, a little wider, more glow); the chevrons about 1.3 x larger (they
## were small at `_C_142`'s camera); the path's end fades out longer, short of the pointer (no ring of its own).
const GUIDE_LOOKS: Dictionary[String, Dictionary] = {
	OFF_REACH: {"tint": Vector3(1.0, 0.86, 0.66), "gain": 0.8, "emit": 0.12, "half_width": 0.30,
		"core": 0.5, "core_width": 0.018, "glow": 0.085, "glow_width": 0.065, "inner": 0.11, "inner_width": 0.26},
	OFF_PATH: {"tint": Vector3(1.0, 0.86, 0.66), "tint_end": Vector3(1.0, 0.86, 0.66), "gain": 3.0, "emit": 0.40,
		"half_width": 0.36, "core": 1.1, "core_width": 0.03, "glow": 0.40, "glow_width": 0.16,
		"fade_in": 0.25, "fade_out": 0.45},
	OFF_FIRE: {"tint": Vector3(1.0, 0.90, 0.72), "tint_end": Vector3(0.30, 1.0, 0.30), "gain": 3.0, "emit": 0.45,
		"half_width": 0.46, "core": 0.0, "glow": 0.10, "glow_width": 0.09, "chevrons": 1.8,
		"chevron_spacing": 0.55, "chevron_width": 0.11, "chevron_slope": 0.75, "chevron_reach": 0.33,
		"fade_in": 0.3, "fade_out": 0.35},
}
## The path leaves the acting ring this far past its radius (metres).
const PATH_CLEAR: float = 0.10
## Sprint 95: and ends this far from the centre of the cell under the pointer (metres), where the 1997 pointer's
## arrows already mark the destination: sprint 89's own ring there doubled them (the critic), so none is drawn.
## The same end point as sprint 89's line (its ring's 0.48 m + [constant PATH_CLEAR]), now with a longer fade.
const PATH_END_CLEAR: float = 0.58
## Sprint 95: the most of the path's length its two fades may take ([method path_fades]).
const PATH_FADE_SHARE: float = 0.7
## The line of fire's clearance from the acting ring and the creature's ring.
const FIRE_CLEAR_START: float = 0.15
const FIRE_CLEAR_END: float = 0.25
## Shorter than this (metres) and no line of fire is drawn.
const FIRE_MIN: float = 0.4
## How far the creature's ring must move (metres) before the line is rebuilt.
const FIRE_FOLLOW: float = 0.03
## The chevrons' run towards the creature, metres a second: one breath
## ([constant BREATH_SECONDS]) moves them a whole number of spacings (4 x 0.55 m),
## so the clock's wrap shows no jump.
const FIRE_FLOW: float = 0.55
## The dashed line's step out from the fitted ring on a raised top (metres).
const HIDDEN_RAISED_OFFSET: float = 0.12
## The acting marker's slow breath: period in seconds and depth (0.05 = 5 %).
const BREATH_SECONDS: float = 4.0
const BREATH_DEPTH: float = 0.05

## Per role, the shader's parameters (linear colours, metres). Sprint 78's
## strength: the acting disc's light about 1.3 fields across, the comrades' ring
## visible at the fight camera but well under it, the creature's ring as strong
## as the acting one (its radius follows the body, [method target_radius]).
const LOOKS: Array[Dictionary] = [
	{"tint": Vector3(1.0, 0.84, 0.62), "gain": 5.0, "emit": 0.20, "fill": 0.85,
		"disc_radius": 0.70, "ring": 2.6, "ring_radius": 0.95, "ring_width": 0.06,
		"bridges": 4.0, "halo": 0.75, "halo_reach": 0.55, "ticks": 0.0, "soft_edge": 1.0, "soft_reach": 0.02},
	{"tint": Vector3(1.0, 0.86, 0.66), "gain": 2.0, "emit": 0.05, "fill": 0.0,
		"disc_radius": 0.52, "ring": 1.0, "ring_radius": 0.80, "ring_width": 0.03,
		"bridges": 4.0, "halo": 0.0, "halo_reach": 0.3, "ticks": 0.0},
	# Sprint 79: a clear cold green, mostly emitted (the blue floor is dark), a
	# wider ring with a glow, outer arcs, and the dashed line through what is in front.
	{"tint": Vector3(0.30, 1.0, 0.30), "gain": 1.5, "emit": 0.60, "fill": 0.0,
		"disc_radius": 0.55, "ring": 2.4, "ring_radius": 1.0, "ring_width": 0.07,
		"bridges": 0.0, "halo": 0.0, "halo_reach": 0.35, "ticks": 1.4,
		"ring_glow": 0.40, "ring_glow_width": 0.22, "ring2": 1.6, "ring2_offset": 0.24,
		"ring2_width": 0.035, "ring2_segments": 6.0, "ring2_gap": 0.45,
		"ghost": 1.1, "ghost_width": 0.05, "ghost_dashes": 14.0},
	# Sprint 89: the destination ring, a small bridged ring of the acting light. Sprint 95: no longer laid
	# ([constant ROLE_DEST]); kept so the roles keep their indices.
	{"tint": Vector3(1.0, 0.86, 0.66), "gain": 4.0, "emit": 0.40, "fill": 0.0,
		"disc_radius": 0.3, "ring": 2.4, "ring_radius": 0.48, "ring_width": 0.04,
		"bridges": 4.0, "halo": 0.25, "halo_reach": 0.25, "ticks": 0.0},
	# Sprint 89: the acting ring's dashed line (no light of its own on the floor). Sprint 95: soft pulses of
	# light (a gaussian along each dash) with a faint wide glow, more of them, a thinner core; the peak about as
	# before (0.95 x 1.3 against 1.2) (qa/sprint89/critique.md, d: "UI dashes").
	{"tint": Vector3(1.0, 0.84, 0.62), "gain": 0.0, "emit": 0.0, "fill": 0.0,
		"disc_radius": 0.70, "ring": 0.0, "ring_radius": 0.95, "ring_width": 0.06,
		"bridges": 4.0, "halo": 0.0, "halo_reach": 0.3, "ticks": 0.0,
		"ghost": 0.95, "ghost_width": 0.04, "ghost_dashes": 22.0,
		"ghost_soft": 1.0, "ghost_dash_sigma": 0.15, "ghost_glow": 0.30, "ghost_glow_spread": 3.2},
]
## Sprint 79: the acting disc on a raised top (a neighbour of its cell lower by
## more than [constant DROP]): fitted inside the cell, its bright core smaller than
## the top, so the ring keeps its shape and the top is not flooded.
const RAISED_FIT: Dictionary[String, float] = {"fill": 0.55, "disc_radius": 0.46,
	"ring_radius": 0.66, "halo": 0.30, "halo_reach": 0.30}
## A height step that ends a surface for the light, in engine units: the shader's
## `height_none` (0.32 m).
const DROP: int = 512
## The creature ring's radius against its body's footprint (half the box's
## longer floor side, [method target_radius]), and its bounds in metres.
const TARGET_RING_SHARE: float = 0.85
const TARGET_RING_MIN: float = 0.8
const TARGET_RING_MAX: float = 1.45
## The cut round the 1997 hit band and pointer frame on the target's cell, in
## units of the viewport's height (they are a fixed size on screen): half size
## and the centre's shift (along SCREEN_UV) from the cell's mark point, measured on the
## sprint 78 frames.
const GAP_HALF: Vector2 = Vector2(0.024, 0.024)
const GAP_SHIFT: Vector2 = Vector2(0.0, 0.0)
## The plate's layer: over the scene, under the floating texts (2) and the HUD (7).
const PLATE_LAYER: int = 1
## The plate's fade margin at the window's edge, a share of the window's height.
const PLATE_FADE: float = 0.06
## Over the head when a body has no box (a capsule, a model), metres.
const HEAD_FALLBACK: float = 1.9
## Clear of the head, metres.
const HEAD_CLEAR: float = 0.12

## Whether the markers are drawn: the flag asked for them and the preset is the
## enhanced one ([method set_active]).
var active: bool = false
var _materials: Array[ShaderMaterial] = []
var _quad: PlaneMesh = null
## What the last refresh placed: slot -> role, for a driver or a suite.
var _placed: Dictionary[int, int] = {}
## Every quad by cell and where it was placed (a platform ride moves them).
var _by_cell: Dictionary[Vector2i, Array] = {}
var _bases: Dictionary[MeshInstance3D, Vector3] = {}
var _clock: float = 0.0
## Sprint 78: the bodies ([member UnitsView.bodies]) and the mission window
## ([method MissionHud.window]), handed in by the host; either may be missing, and
## then the creature ring stays on its cell and the plate uses the viewport.
var units: UnitsView = null
var window: Rect2 = Rect2()
var _acting: int = -1
var _target: int = -1
var _target_mark: Vector3 = Vector3.ZERO
## fxfix: the cell the target ring was laid on (its hole follows a platform ride with it).
var _target_cell: Vector2i = Vector2i(-1, -1)
var _plate_layer: CanvasLayer = null
var _plate_clip: Control = null
var _plate: XxiMarkerPlate = null
## Sprint 89: the parts on (every one unless [method set_parts] left it out), the
## guides' materials by part, the guides the last refresh laid, whether they are
## held out of the picture, and the line of fire's ends.
var _parts: Dictionary[String, bool] = {OFF_REACH: true, OFF_PATH: true, OFF_FIRE: true, OFF_HIDDEN: true}
var _guide_materials: Dictionary[String, ShaderMaterial] = {}
var _guides: Array[Node3D] = []
var _held: bool = false
var _fire: MeshInstance3D = null
var _fire_to: Vector3 = Vector3.INF
var _fire_radius: float = -1.0
var _laid: Dictionary[String, int] = {}


## Whether `args` ask for the markers.
static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


func _init() -> void:
	_quad = PlaneMesh.new()
	_quad.size = Vector2(QUAD_SIZE, QUAD_SIZE)
	var shader: Shader = load(SHADER) as Shader
	var target_shader: Shader = load(SHADER_TARGET) as Shader
	var hidden_shader: Shader = load(SHADER_HIDDEN) as Shader
	for look: Dictionary in LOOKS:
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = shader
		if _materials.size() == ROLE_TARGET:
			material.shader = target_shader
		elif _materials.size() == ROLE_HIDDEN:
			material.shader = hidden_shader
		for key: String in look:
			material.set_shader_parameter(key, look[key])
		# After the units' marks, contact shadows and the occlusion pass
		# ([constant XxiUnits.PRIORITY_AO]), which would otherwise darken the
		# light under a body, and before the `--xxi-fx` floor marks (their
		# priority is -2) and effects; blend_add, so whatever
		# is drawn later composites over it and nothing under it is erased.
		material.render_priority = PRIORITY
		material.set_shader_parameter("lift", LIFT)
		material.set_shader_parameter("edge_radius", QUAD_SIZE * 0.5)
		_materials.append(material)
	var guide_shader: Shader = load(SHADER_GUIDE) as Shader
	for part: String in GUIDE_LOOKS:
		var guide: ShaderMaterial = ShaderMaterial.new()
		guide.shader = guide_shader
		var look: Dictionary = GUIDE_LOOKS[part]
		for key: String in look:
			guide.set_shader_parameter(key, look[key])
		guide.set_shader_parameter("lift", LIFT)
		guide.render_priority = PRIORITY
		_guide_materials[part] = guide
	_plate_layer = CanvasLayer.new()
	_plate_layer.name = "XxiPlate"
	_plate_layer.layer = PLATE_LAYER
	_plate_clip = Control.new()
	_plate_clip.clip_contents = true
	_plate_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = XxiMarkerPlate.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_clip.add_child(_plate)
	_plate_layer.add_child(_plate_clip)
	add_child(_plate_layer)
	_plate_layer.visible = false
	set_process(false)


## On under the enhanced preset only; off hides every quad.
func set_active(on: bool) -> void:
	active = on
	visible = on
	if not on:
		_plate_layer.visible = false
	set_process(on and _acting >= 0)


## The material of one role, for a capture harness to tune.
func material(role: int) -> ShaderMaterial:
	return _materials[role] if role >= 0 and role < _materials.size() else null


## Sprint 89: the parts of [constant OFF_PARTS] that `args`' `--xxi-off=` names
## (read as [method XxiLighting.parse_off] reads it; the layer stands without
## `--xxi-light`, so it reads them itself).
static func parts_off(args: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var named: PackedStringArray = XxiLighting.parse_off(args)["off"]
	for name: String in named:
		if OFF_PARTS.has(name):
			out.append(name)
	return out


## Sprint 89: leave the parts *off* names out (every part is on otherwise).
func set_parts(off: PackedStringArray) -> void:
	for part: String in OFF_PARTS:
		_parts[part] = not off.has(part)


## Whether a part of [constant OFF_PARTS] is on.
func part_on(part: String) -> bool:
	return DictRead.as_bool(_parts.get(part, false))


## Sprint 89: a guide's material by part name, for a capture harness to tune.
func guide_material(part: String) -> ShaderMaterial:
	return _guide_materials[part] if _guide_materials.has(part) else null


## Sprint 89: what the last refresh laid, part -> count (`mkreach` the outline's
## loops, `mkpath` 1 (sprint 95: the line alone), `mkfire` 1, `mkhidden` 1), for a driver or a suite.
func laid() -> Dictionary[String, int]:
	return _laid.duplicate()


## Sprint 89: the guides held out of the picture (*on*) while a sequence plays or
## a body walks, so the line of fire and the path never stand beside a shot's
## tracers or a moving soldier; back as soon as the caller says so.
func hold_guides(on: bool) -> void:
	if on == _held:
		return
	_held = on
	for guide: Node3D in _guides:
		if is_instance_valid(guide):
			guide.visible = not on


## Whether the guides are held.
func guides_held() -> bool:
	return _held


## The roles placed by the last refresh: slot -> role.
func placed() -> Dictionary[int, int]:
	return _placed.duplicate()


## Whether this layer stands in for the 1997 frame on the selection's own
## cell: only while it is on and the last refresh placed the acting disc, so the
## selection's cell is never left with no mark at all.
func replaces_own_cell() -> bool:
	return active and _placed.values().has(ROLE_ACTING)


## Redraw from the world: *selected* is the acting unit (or -1), *hover* the
## cell under the pointer, *bands* [method World.target_bands] for the selection,
## *current_player* the side whose turn it is; *query* (sprint 89) the selection's
## move map, the one the 1997 digits are drawn from (null: no reach, no path).
func refresh(world: World, selected: int, hover: Vector2i,
		bands: Dictionary[Vector2i, int], current_player: int, query: MoveMapResult = null) -> void:
	for child: Node in get_children():
		if child == _plate_layer:
			continue
		remove_child(child)
		child.queue_free()
	_placed.clear()
	_by_cell.clear()
	_bases.clear()
	_guides.clear()
	_laid.clear()
	_fire = null
	_fire_to = Vector3.INF
	_acting = -1
	_target = -1
	if world != null and active:
		var roles: Dictionary[int, int] = roles_for(world, selected, hover, bands, current_player)
		for slot: int in roles:
			_place(world, slot, roles[slot])
			if roles[slot] == ROLE_ACTING:
				_acting = slot
				var view: Dictionary = world.unit_view(slot)
				_plate.set_unit(DictRead.as_string(view["name"]), DictRead.as_int(view["mp"]))
			elif roles[slot] == ROLE_TARGET:
				_target = slot
				_target_cell = Vector2i(hover.x, hover.y)
				_target_mark = WorldSpace.cell_centre(hover.x, hover.y,
					world.state.height_at(world.state.index_of(hover.x, hover.y))) \
					+ Vector3(0.0, GroundSprites.LIFT, 0.0)
	var fitted: bool = _fit_acting(world)
	if _acting >= 0:
		_lay_guides(world, query, hover, fitted)
	var target_material: ShaderMaterial = _materials[ROLE_TARGET]
	target_material.set_shader_parameter("ring_radius", DictRead.as_float(LOOKS[ROLE_TARGET]["ring_radius"]))
	target_material.set_shader_parameter("gap_on", 1.0 if _target >= 0 else 0.0)
	target_material.set_shader_parameter("gap_centre", _target_mark)
	target_material.set_shader_parameter("gap_half", GAP_HALF)
	target_material.set_shader_parameter("gap_shift", GAP_SHIFT)
	_plate_layer.visible = false
	set_process(active and _acting >= 0)
	if _acting >= 0:
		_follow()


## Which unit takes which role, `slot -> role`. Static so a suite can check it.
##
## Only on the selection's own side's turn: the acting soldier, its living
## comrades on screen, and the shown enemy unit on the hovered cell when that
## cell carries a hit band.
static func roles_for(world: World, selected: int, hover: Vector2i,
		bands: Dictionary[Vector2i, int], current_player: int) -> Dictionary[int, int]:
	var roles: Dictionary[int, int] = {}
	if world == null or selected < 0 or not world.has_unit(selected):
		return roles
	var acting: Dictionary = world.unit_view(selected)
	if acting.is_empty() or DictRead.as_int(acting["hp"]) == 0:
		return roles
	var side: int = DictRead.as_int(acting["player"])
	if side != current_player:
		return roles
	roles[selected] = ROLE_ACTING
	for slot: int in world.unit_slots():
		if slot == selected:
			continue
		var view: Dictionary = world.unit_view(slot)
		if view.is_empty() or DictRead.as_int(view["hp"]) == 0 or not Fog.is_drawn(view):
			continue
		if DictRead.as_int(view["player"]) == side:
			roles[slot] = ROLE_SQUAD
	if bands.has(hover) and world.state.in_bounds(hover.x, hover.y):
		var target: int = world.state.unit_at(world.state.index_of(hover.x, hover.y))
		if target != MapState.NO_UNIT:
			var view: Dictionary = world.unit_view(target)
			if not view.is_empty() and DictRead.as_int(view["hp"]) > 0 \
					and DictRead.as_int(view["player"]) != side \
					and Fog.is_drawn(view) and not Fog.is_contact(view):
				roles[target] = ROLE_TARGET
	return roles


## Where a unit's marker lies: its cell's centre at the cell's floor height plus
## [constant LIFT] -- the height [UnitsView] stands the body at.
static func floor_point(world: World, cell: Vector2i) -> Vector3:
	var height: int = world.state.height_at(world.state.index_of(cell.x, cell.y))
	return WorldSpace.cell_centre(cell.x, cell.y, height) + Vector3(0.0, LIFT, 0.0)


## What stands round *cell*, for the acting light (sprint 79): `raised_mask`, the
## 5x5 cells round it (the shader's bit (ix + 2) + 5 (iz + 2), ix along Godot's x =
## the map's x, iz along Godot's z = minus the map's y) whose floor is higher than
## this one by more than [constant DROP] -- a crate or a wall block, never a unit
## on the floor; and `raised`, whether a direct neighbour is lower by more than
## [constant DROP] (the cell is a raised top).
static func surroundings(world: World, cell: Vector2i) -> Dictionary:
	var mask: int = 0
	var raised: bool = false
	if world == null or not world.state.in_bounds(cell.x, cell.y):
		return {"raised_mask": mask, "raised": raised}
	var own: int = world.state.height_at(world.state.index_of(cell.x, cell.y))
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var x: int = cell.x + dx
			var y: int = cell.y + dy
			if (dx == 0 and dy == 0) or not world.state.in_bounds(x, y):
				continue
			var height: int = world.state.height_at(world.state.index_of(x, y))
			if height > own + DROP:
				mask |= 1 << ((dx + 2) + 5 * (2 - dy))
			if absi(dx) + absi(dy) == 1 and height < own - DROP:
				raised = true
	return {"raised_mask": mask, "raised": raised}


## The acting material for the acting unit's cell: [constant RAISED_FIT] on a
## raised top, the look's own shape elsewhere, and the cells that stand in front.
## Answers whether the fit was taken (sprint 89: the dashed line reads it).
func _fit_acting(world: World) -> bool:
	var material_acting: ShaderMaterial = _materials[ROLE_ACTING]
	var around: Dictionary = {"raised_mask": 0, "raised": false}
	if _acting >= 0 and world != null:
		var view: Dictionary = world.unit_view(_acting)
		around = surroundings(world, Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"])))
	var fit: bool = DictRead.as_bool(around["raised"])
	for key: String in RAISED_FIT:
		material_acting.set_shader_parameter(key, RAISED_FIT[key] if fit else DictRead.as_float(LOOKS[ROLE_ACTING][key]))
	material_acting.set_shader_parameter("raised_mask", DictRead.as_int(around["raised_mask"]))
	return fit


## Sprint 89: the guides round the acting soldier (each part only when it is on):
## the reach's outline, the path to *hover* (sprint 95: no ring), the dashed line, and
## the line of fire when a creature is aimed at ([method _follow] keeps its end on
## the creature's ring). *fitted*: the acting disc took [constant RAISED_FIT].
func _lay_guides(world: World, query: MoveMapResult, hover: Vector2i, fitted: bool) -> void:
	var view: Dictionary = world.unit_view(_acting)
	var cell: Vector2i = Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"]))
	var acting_radius: float = DictRead.as_float(_materials[ROLE_ACTING].get_shader_parameter("ring_radius"))
	# The outline steps aside while a line of fire is drawn (the critic's round 1): the aim view keeps one guide.
	if part_on(OFF_REACH) and not (_target >= 0 and part_on(OFF_FIRE)):
		var lines: Array[PackedVector3Array] = XxiMarkerGuides.outline(world,
			XxiMarkerGuides.reach_cells(query, cell), LIFT)
		var outline: MeshInstance3D = _guide("guide_reach", lines, OFF_REACH)
		if outline != null:
			_laid[OFF_REACH] = lines.size()
	if part_on(OFF_PATH):
		var line: PackedVector3Array = XxiMarkerGuides.path_line(world,
			XxiMarkerGuides.path_cells(world, query, _acting, hover),
			acting_radius + PATH_CLEAR, PATH_END_CLEAR, LIFT)
		var path: MeshInstance3D = _guide("guide_path", [line] as Array[PackedVector3Array], OFF_PATH)
		if path != null:
			var path_length: float = XxiMarkerGuides.line_length(line)
			_guide_materials[OFF_PATH].set_shader_parameter("length_m", path_length)
			# Sprint 95: a short path (one step) keeps a full-strength middle: its fades share at most 70 % of it.
			var fades: Vector2 = path_fades(path_length)
			_guide_materials[OFF_PATH].set_shader_parameter("fade_in", fades.x)
			_guide_materials[OFF_PATH].set_shader_parameter("fade_out", fades.y)
			_laid[OFF_PATH] = 1
	if part_on(OFF_HIDDEN):
		var hidden_material: ShaderMaterial = _materials[ROLE_HIDDEN]
		var acting_material: ShaderMaterial = _materials[ROLE_ACTING]
		hidden_material.set_shader_parameter("ring_radius", acting_radius)
		hidden_material.set_shader_parameter("raised_mask", acting_material.get_shader_parameter("raised_mask"))
		hidden_material.set_shader_parameter("ghost_all", 1.0 if fitted else 0.0)
		hidden_material.set_shader_parameter("ghost_offset", HIDDEN_RAISED_OFFSET if fitted else 0.0)
		var at: Vector3 = floor_point(world, cell)
		var dashed: MeshInstance3D = _flat("hidden_%d" % _acting, ROLE_HIDDEN, at)
		if not _by_cell.has(cell):
			_by_cell[cell] = []
		var on_cell: Array = _by_cell[cell]
		on_cell.append(dashed)
		_bases[dashed] = at
		_laid[OFF_HIDDEN] = 1
	if part_on(OFF_FIRE) and _target >= 0:
		_fire = MeshInstance3D.new()
		_fire.name = "guide_fire"
		_fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fire.material_override = _guide_materials[OFF_FIRE]
		_fire.visible = not _held
		add_child(_fire)
		_guides.append(_fire)
		_laid[OFF_FIRE] = 1


## Sprint 95: the path's fade in and out (metres) for a line *length* long: [constant GUIDE_LOOKS]' own, scaled
## down together so they take at most [constant PATH_FADE_SHARE] of the line (a one-step path keeps a lit middle).
static func path_fades(length: float) -> Vector2:
	var look: Dictionary = GUIDE_LOOKS[OFF_PATH]
	var fades: Vector2 = Vector2(DictRead.as_float(look["fade_in"]), DictRead.as_float(look["fade_out"]))
	var room: float = maxf(length, 0.0) * PATH_FADE_SHARE
	if fades.x + fades.y > room:
		fades *= room / (fades.x + fades.y)
	return fades


## A flat quad of *role*'s material at *at* (the discs' mesh), a child named *name*.
func _flat(name: String, role: int, at: Vector3) -> MeshInstance3D:
	var quad: MeshInstance3D = MeshInstance3D.new()
	quad.mesh = _quad
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.material_override = _materials[role]
	quad.position = at
	quad.name = name
	add_child(quad)
	return quad


## A guide of *part*'s material along *lines*, a child named *name*; null when
## the lines make no ribbon.
func _guide(name: String, lines: Array[PackedVector3Array], part: String) -> MeshInstance3D:
	var look: Dictionary = GUIDE_LOOKS[part]
	var mesh: ArrayMesh = XxiMarkerGuides.ribbon(lines, DictRead.as_float(look["half_width"]))
	if mesh == null:
		return null
	var guide: MeshInstance3D = MeshInstance3D.new()
	guide.mesh = mesh
	guide.name = name
	guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guide.material_override = _guide_materials[part]
	guide.visible = not _held
	add_child(guide)
	_guides.append(guide)
	return guide


## The line of fire from the acting disc to the creature's ring centred at *to*:
## straight, from just outside the acting ring to just outside the creature's,
## each end at its own floor height; nothing when the two rings nearly touch.
func _aim_fire(to: Vector3) -> void:
	if _fire == null or _acting < 0:
		return
	_fire_to = to
	var quad: MeshInstance3D = get_node_or_null(NodePath("marker_%d" % _acting)) as MeshInstance3D
	if quad == null:
		_fire.mesh = null
		return
	var from: Vector3 = quad.position
	var flat: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	var span: float = flat.length()
	var start: float = DictRead.as_float(_materials[ROLE_ACTING].get_shader_parameter("ring_radius")) \
		+ FIRE_CLEAR_START
	var end: float = DictRead.as_float(_materials[ROLE_TARGET].get_shader_parameter("ring_radius")) \
		+ FIRE_CLEAR_END
	if span - start - end < FIRE_MIN:
		_fire.mesh = null
		return
	var dir: Vector3 = flat / span
	var a: Vector3 = Vector3(from.x, from.y, from.z) + dir * start
	var b: Vector3 = Vector3(to.x, to.y, to.z) - dir * end
	a.y = lerpf(from.y, to.y, start / span)
	b.y = lerpf(from.y, to.y, 1.0 - end / span)
	var line: PackedVector3Array = PackedVector3Array([a, b])
	_fire.mesh = XxiMarkerGuides.ribbon([line] as Array[PackedVector3Array],
		DictRead.as_float(GUIDE_LOOKS[OFF_FIRE]["half_width"]))
	_guide_materials[OFF_FIRE].set_shader_parameter("length_m", a.distance_to(b))


func _place(world: World, slot: int, role: int) -> void:
	var view: Dictionary = world.unit_view(slot)
	var cell: Vector2i = Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"]))
	if not world.state.in_bounds(cell.x, cell.y):
		return
	var quad: MeshInstance3D = MeshInstance3D.new()
	quad.mesh = _quad
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# One material per role: the shader takes the floor's height from the quad.
	quad.material_override = _materials[role]
	var at: Vector3 = floor_point(world, cell)
	quad.position = at
	quad.name = "marker_%d" % slot
	add_child(quad)
	_placed[slot] = role
	if not _by_cell.has(cell):
		_by_cell[cell] = []
	var on_cell: Array = _by_cell[cell]
	on_cell.append(quad)
	_bases[quad] = at


## Move the markers on *cells* `offset` engine units from where they were placed
## (a platform ride, as [method GroundSprites.shift_cells]); answers how many moved.
func shift_cells(cells: Array[Vector2i], offset: Vector3i) -> int:
	var by: Vector3 = WorldSpace.to_godot(offset.x, offset.y, offset.z)
	var moved: int = 0
	for cell: Vector2i in cells:
		if not _by_cell.has(cell):
			continue
		for entry: Variant in _by_cell[cell]:
			var quad: MeshInstance3D = entry
			if not is_instance_valid(quad) or not _bases.has(quad):
				continue
			quad.position = _bases[quad] + by
			moved += 1
	if _target >= 0 and cells.has(_target_cell):
		var ring: ShaderMaterial = _materials[ROLE_TARGET]
		ring.set_shader_parameter("gap_centre", _target_mark + by)
	return moved


## The acting marker's breath: a slow sine of [constant BREATH_DEPTH].
static func breath_at(seconds: float) -> float:
	return 1.0 - BREATH_DEPTH * 0.5 * (1.0 - cos(TAU * seconds / BREATH_SECONDS))


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, BREATH_SECONDS)
	_materials[ROLE_ACTING].set_shader_parameter("breath", breath_at(_clock))
	if _fire != null:
		_guide_materials[OFF_FIRE].set_shader_parameter("flow", _clock * FIRE_FLOW)
	_follow()


## The world-space box of a body's visible parts, or an empty box.
static func body_box(body: Node3D) -> AABB:
	var box: AABB = AABB()
	if body == null:
		return box
	var first: bool = true
	# Each part's transform is walked up to the body (so a body outside the tree
	# still answers), then the body's own: its global one in the tree.
	var base: Transform3D = body.global_transform if body.is_inside_tree() else body.transform
	for node: Node in body.find_children("*", "GeometryInstance3D", true, false):
		var part: GeometryInstance3D = node as GeometryInstance3D
		if part == null or not part.visible \
				or part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var local: Transform3D = Transform3D.IDENTITY
		var hidden: bool = false
		var walk: Node = part
		while walk != body and walk != null:
			var spatial: Node3D = walk as Node3D
			if spatial != null:
				local = spatial.transform * local
				hidden = hidden or not spatial.visible
			walk = walk.get_parent()
		if hidden:
			continue
		var placed_box: AABB = base * local * part.get_aabb()
		box = placed_box if first else box.merge(placed_box)
		first = false
	return box


## The creature ring's radius for a body box: [constant TARGET_RING_SHARE] of
## half its longer floor side, within the bounds.
static func target_radius(box: AABB) -> float:
	var half: float = maxf(box.size.x, box.size.z) * 0.5
	return clampf(half * TARGET_RING_SHARE, TARGET_RING_MIN, TARGET_RING_MAX)


## Where the plate stands: over the body's head (its box's top) at the unit
## node's floor point, or a fixed height over the node when it has no body.
func head_point(slot: int) -> Vector3:
	if units == null:
		return Vector3.INF
	var node: Node3D = units.get_node_or_null(NodePath("unit_%d" % slot)) as Node3D
	if node == null:
		return Vector3.INF
	var at: Vector3 = node.global_position
	var box: AABB = body_box(units.bodies[slot] if units.bodies.has(slot) else null)
	if box.size == Vector3.ZERO:
		return at + Vector3(0.0, HEAD_FALLBACK, 0.0)
	return Vector3(at.x, box.end.y + HEAD_CLEAR, at.z)


## Every frame the acting soldier is marked: the creature ring onto its body and
## the plate onto the acting soldier's head.
func _follow() -> void:
	if _target >= 0 and units != null:
		var quad: MeshInstance3D = get_node_or_null(NodePath("marker_%d" % _target)) as MeshInstance3D
		var box: AABB = body_box(units.bodies[_target] if units.bodies.has(_target) else null)
		if quad != null and box.size != Vector3.ZERO:
			var centre: Vector3 = box.get_center()
			quad.position = Vector3(centre.x, quad.position.y, centre.z)
			_materials[ROLE_TARGET].set_shader_parameter("ring_radius", target_radius(box))
	# Sprint 89: the line of fire's end on the creature's ring (built on the first
	# call after a refresh, then again when its centre or radius moves enough).
	if _fire != null and _target >= 0:
		var ring: MeshInstance3D = get_node_or_null(NodePath("marker_%d" % _target)) as MeshInstance3D
		var radius: float = DictRead.as_float(_materials[ROLE_TARGET].get_shader_parameter("ring_radius"))
		if ring != null and (_fire_to == Vector3.INF or ring.position.distance_to(_fire_to) > FIRE_FOLLOW
				or absf(radius - _fire_radius) > FIRE_FOLLOW):
			_fire_radius = radius
			_aim_fire(ring.position)
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if _acting < 0 or not active or camera == null or not is_visible_in_tree():
		_plate_layer.visible = false
		return
	var head: Vector3 = head_point(_acting)
	if head == Vector3.INF or camera.is_position_behind(head):
		_plate_layer.visible = false
		return
	var area: Rect2 = window if window.has_area() else get_viewport().get_visible_rect()
	var at: Vector2 = camera.unproject_position(head)
	var alpha: float = XxiMarkerPlate.edge_alpha(at, area, PLATE_FADE, _plate.half_width())
	_plate_layer.visible = alpha > 0.0
	_plate_clip.position = area.position
	_plate_clip.size = area.size
	_plate.size = area.size
	_plate.place(at - area.position, get_viewport().get_visible_rect().size.y, alpha)


## The plate's state, for a driver or a suite: shown, its text and points, its
## anchor in the window and its opacity.
func plate_state() -> Dictionary:
	return {"visible": _plate_layer.visible, "name": _plate.text, "points": _plate.points,
		"at": _plate.head, "alpha": _plate.alpha}
