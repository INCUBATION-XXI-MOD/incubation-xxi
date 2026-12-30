class_name XxiReadability
extends RefCounted
## Readability layer of the XXI look (qa/api_1219/recipe_readability.md, the two parts the game lacked):
## * a stronger rim on the selected unit: the body shaders (xxi_unit_body / xxi_unit_lamps) already carry a constant
##   cool rim; each gains an `instance uniform float sel_rim` that this class eases 0 -> 1 on the selected unit's parts
##   (instance uniform: the shared twin materials stay shared, nothing is cloned);
## * fading of the foreground walls: an XXI scenery chunk ("bo146_*" mesh) that stands between the camera and the
##   selected unit and is wall-tall dissolves to a dithered ghost, and is put back when it no longer hides the unit.
##   The tone stays dark: the ghost keeps 30 % of the wall. The project renderer is gl_compatibility, which ignores
##   GeometryInstance3D.transparency, so the dither is the scene shader's own (`uniform float xxi_wall_fade`, 0 = off,
##   the share of fragments dropped). A material is shared by many chunks, so a fading chunk takes a private copy of its
##   surface materials for as long as it is faded and gets the originals back at 0 (no instance uniform: the scenery
##   would overflow the Compatibility renderer's 4096-slot instance buffer).
## Presentation only: no game state is read but the selected unit's node position and the camera; nothing is written
## but the two properties above, and [method reset] restores both. The caller creates this only in XXI mode (enhanced
## preset), so ORIGINAL and flags-off never run it, and the uniform stays 0 everywhere else. Cost: one segment/AABB
## test per wall chunk, only while a unit is selected; the AABBs are cached.

const WALL_PREFIX: String = "bo146_"
const MIN_HEIGHT: float = 1.0
## A mesh wider than this is one merged "nochunk" mesh: it cannot fade in part, so it is left alone.
const MAX_SPAN: float = 24.0
const GHOST: float = 0.7
const FADE_PER_SECOND: float = 5.0
const RIM_PER_SECOND: float = 4.0
const CHEST: float = 1.0
const HEAD: float = 1.7
## the segment stops this far short of the unit, so the wall it stands against does not fade.
const STOP_SHORT: float = 0.35
const SEL_PARAM: StringName = &"sel_rim"
const FADE_PARAM: StringName = &"xxi_wall_fade"


## One surface of a faded chunk: the override it had (null: none) and the private copy standing in for it.
class FadeSlot extends RefCounted:
	var surface: int = 0
	var original: Material = null
	var copy: ShaderMaterial = null


## The private copies of one wall chunk, empty while it is not faded.
class Fade extends RefCounted:
	var slots: Array[FadeSlot] = []


var _walls: Array[MeshInstance3D] = []
var _boxes: Array[AABB] = []
var _fade: Array[float] = []
var _fades: Array[Fade] = []
var _scenery_id: int = 0
var _scenery_count: int = -1
var _rim_unit_id: int = 0
var _rim_parts: Array[MeshInstance3D] = []
var _rim: float = 0.0


## One frame. `on`: XXI units and scenery are both drawn; `unit`: the selected unit's node (null: none);
## `camera`: the game camera; `scenery`: the XxiScenery node.
func tick(delta: float, on: bool, unit: Node3D, camera: Camera3D, scenery: Node3D) -> void:
	if not on or unit == null or camera == null or not is_instance_valid(unit):
		_ease_all_back(delta)
		return
	_tick_rim(delta, unit)
	if scenery != null and is_instance_valid(scenery):
		_tick_walls(delta, unit, camera, scenery)


func _tick_rim(delta: float, unit: Node3D) -> void:
	var id: int = unit.get_instance_id()
	if id != _rim_unit_id:
		_set_rim(0.0)
		_rim_parts.clear()
		for child: Node in unit.find_children("*", "MeshInstance3D", true, false):
			_rim_parts.append(child as MeshInstance3D)
		_rim_unit_id = id
		_rim = 0.0
	_rim = move_toward(_rim, 1.0, delta * RIM_PER_SECOND)
	_set_rim(_rim)


func _set_rim(value: float) -> void:
	for part: MeshInstance3D in _rim_parts:
		if is_instance_valid(part):
			part.set_instance_shader_parameter(SEL_PARAM, value)


func _collect(scenery: Node3D) -> void:
	_restore_all()
	_walls.clear()
	_boxes.clear()
	_fade.clear()
	_fades.clear()
	for child: Node in scenery.get_children():
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi == null or not String(mi.name).begins_with(WALL_PREFIX) or mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		if box.size.y < MIN_HEIGHT or maxf(box.size.x, box.size.z) > MAX_SPAN:
			continue
		_walls.append(mi)
		_boxes.append(box)
		_fade.append(0.0)
		_fades.append(Fade.new())
	_scenery_id = scenery.get_instance_id()
	_scenery_count = scenery.get_child_count()


func _tick_walls(delta: float, unit: Node3D, camera: Camera3D, scenery: Node3D) -> void:
	if scenery.get_instance_id() != _scenery_id or scenery.get_child_count() != _scenery_count:
		_collect(scenery)
	var eye: Vector3 = camera.global_position
	var base: Vector3 = unit.global_position
	var targets: Array[Vector3] = [base + Vector3(0.0, CHEST, 0.0), base + Vector3(0.0, HEAD, 0.0)]
	var ends: Array[Vector3] = []
	for t: Vector3 in targets:
		var dir: Vector3 = t - eye
		var dist: float = dir.length()
		ends.append(eye if dist < 0.01 else t - dir / dist * minf(STOP_SHORT, dist))
	var step: float = delta * FADE_PER_SECOND * GHOST
	for i: int in _walls.size():
		var hides: bool = false
		for e: Vector3 in ends:
			if _boxes[i].intersects_segment(eye, e) != null:
				hides = true
				break
		var goal: float = GHOST if hides else 0.0
		var now: float = move_toward(_fade[i], goal, step)
		if now != _fade[i]:
			_fade[i] = now
			_set_fade(i, now)


func _ease_all_back(delta: float) -> void:
	if _rim > 0.0:
		_rim = move_toward(_rim, 0.0, delta * RIM_PER_SECOND)
		_set_rim(_rim)
	var step: float = delta * FADE_PER_SECOND * GHOST
	for i: int in _walls.size():
		if _fade[i] > 0.0:
			_fade[i] = move_toward(_fade[i], 0.0, step)
			_set_fade(i, _fade[i])


## Wall chunk *i* dithers away [param amount] (0..1) of its fragments; 0 puts its own materials back.
func _set_fade(i: int, amount: float) -> void:
	var wall: MeshInstance3D = _walls[i]
	if not is_instance_valid(wall):
		return
	if amount <= 0.0:
		_restore(i)
		return
	var fade: Fade = _fades[i]
	if fade.slots.is_empty() and wall.mesh != null:
		for surface: int in wall.mesh.get_surface_count():
			var source: ShaderMaterial = wall.get_active_material(surface) as ShaderMaterial
			if source == null:
				continue
			var slot: FadeSlot = FadeSlot.new()
			slot.surface = surface
			slot.original = wall.get_surface_override_material(surface)
			slot.copy = source.duplicate() as ShaderMaterial
			wall.set_surface_override_material(surface, slot.copy)
			fade.slots.append(slot)
	for slot: FadeSlot in fade.slots:
		slot.copy.set_shader_parameter(FADE_PARAM, amount)


## Give chunk *i* its own materials back (only a surface still holding our copy: something else may have re-styled it).
func _restore(i: int) -> void:
	var fade: Fade = _fades[i]
	var wall: MeshInstance3D = _walls[i]
	if is_instance_valid(wall):
		for slot: FadeSlot in fade.slots:
			if wall.get_surface_override_material(slot.surface) == slot.copy:
				wall.set_surface_override_material(slot.surface, slot.original)
	fade.slots.clear()


func _restore_all() -> void:
	for i: int in _walls.size():
		_restore(i)


## Put every touched property back at once (mission teardown, XXI switched off).
func reset() -> void:
	_set_rim(0.0)
	_rim = 0.0
	_rim_parts.clear()
	_rim_unit_id = 0
	_restore_all()
	for i: int in _walls.size():
		_fade[i] = 0.0
