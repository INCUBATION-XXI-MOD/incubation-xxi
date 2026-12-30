class_name XxiFire
extends RefCounted

## Set 4. A view of the current pool, including persistent scenery on the first
## observation after a preset switch. There is no birth replay or free-running tail.
const OFF: String = "fxset4"
const STREAM: int = 49
const CINDER: int = BlobKinds.MORPH_TO
const CROWN: int = 44
const SPOKE: int = 36
const CIRCLE: int = 67
const VENT: int = 58
const HEARTH: int = 54
## Sprint 337 round 1: the draft's flames read as thin dim threads beside today's; one lift for the additive streaks.
const LIFT: float = 3.4
const BODY: float = 1.9


class Flame:
	var record: Blob
	var first_life: int
	var kind: int
	var lift: float = 0.0
	var cell: Vector3i


var _live: Dictionary[int, Flame] = {}
var _shown: Array[Flame] = []
var _density: Dictionary[Vector3i, int] = {}


## The two-file patch cannot extend the lighting registry. Honour both buckets
## so the same switch still works after the name moves into OFF_PARTS.
static func disabled(parsed: Dictionary) -> bool:
	var off: PackedStringArray = parsed["off"]
	var unknown: PackedStringArray = parsed["unknown"]
	return off.has(OFF) or unknown.has(OFF)


## Only these class/kind pairs occur in the five creators. Never claim a bare
## kind 7 on a resync. The stream must have held this exact record before.
static func matches(b: Blob, name_of: Callable, was_stream: bool) -> bool:
	match b.class_id:
		2:
			return b.kind == STREAM or b.kind == CROWN or b.kind == CIRCLE \
				or (b.kind == CINDER and was_stream)
		3:
			return b.kind == VENT
		0:
			if b.kind == SPOKE:
				var model: String = str(name_of.call(b)).get_basename()
				return model == "A_EXPL03" or model == "A_EXPL04"
		1:
			if b.kind == HEARTH:
				return str(name_of.call(b)).get_basename() == "A_FIRE3"
	return false


func clear() -> void:
	_live.clear()
	_shown.clear()
	_density.clear()


func count() -> int:
	return _shown.size()


## The circle starts one field below the placed object. Lift a buried root
## once, preserving every subsequent rise. No search for a different cell.
static func _lift(b: Blob, floor_of: Callable) -> float:
	if not floor_of.is_valid():
		return 0.0
	var field: float = float(WorldSpace.WORLD_UNITS_PER_FIELD)
	var floor_m: float = DictRead.as_float(floor_of.call(roundi(b.x / field), roundi(b.y / field)))
	if not is_finite(floor_m):
		return 0.0
	return maxf(0.0, floor_m - WorldSpace.to_godot(b.x, b.y, b.z).y)


static func _visible(b: Blob) -> bool:
	# Life zero can still be on screen until the next pool tick. Only a
	# zero sprite half-extent, delay or actual removal makes it invisible.
	return b.alive and b.delay == 0 and (not b.is_sprite() or b.aux != 0)


## The host prunes absent IDs and clears all masks on deactivation. Also release
## our own IDs here for a still-present record that ceases to qualify.
## False means a fire needed a colour missing from the mission.
func observe(blobs: Array[Blob], name_of: Callable, floor_of: Callable, sprites: Dictionary,
		models: Dictionary, halos: Dictionary, have_colours: bool) -> bool:
	var complete: bool = true
	var scale: float = 2.0 / WorldSpace.WORLD_UNITS_PER_METRE
	var current: Dictionary[int, Flame] = {}
	_shown.clear()
	_density.clear()
	for b: Blob in blobs:
		var id: int = b.get_instance_id()
		var f: Flame = _live.get(id)
		var stream: bool = f != null and (f.kind == STREAM or f.kind == CINDER)
		var fire: bool = b.alive and matches(b, name_of, stream)
		if f != null and (not fire or not have_colours or not _visible(b)):
			sprites.erase(id)
			halos.erase(id)
			models.erase(id)
		if not fire:
			continue
		if not have_colours:
			complete = false
			continue
		if f == null or f.kind != b.kind:
			f = Flame.new()
			f.record = b
			f.kind = b.kind
			f.first_life = maxi(1, b.life)
			if b.kind == CIRCLE:
				f.lift = _lift(b, floor_of)
		current[id] = f
		if not _visible(b):
			continue
		if b.is_sprite():
			sprites[id] = true
			halos[id] = 0.0
		else:
			models[id] = true
		# Half-metre bins keep coincident spokes and stacked jets from
		# adding up to white. Distant fires never share one global gain.
		f.cell = Vector3i(roundi(b.x * scale), roundi(b.y * scale), roundi(b.z * scale))
		var crowd: int = _density.get(f.cell, 0)
		_density[f.cell] = crowd + 1
		_shown.append(f)
	_live = current
	return complete


## The existing depth-tested smoke and streak batches. No disc, light slot,
## separate material, particle limit or random draw. All lengths are metres.
func draw(view: Basis, liquid: RefCounted, added: RefCounted, quad: Callable, fire: Color, smoke: Color) -> void:
	var ember: Color = fire * Color(0.95, 0.30, 0.10)
	var heart: Color = fire.lerp(Color(1.0, 0.69, 0.29), 0.55)
	for f: Flame in _shown:
		var b: Blob = f.record
		if not _visible(b):
			continue
		var at: Vector3 = WorldSpace.to_godot(b.x, b.y, b.z) + Vector3.UP * f.lift
		var heat: float = clampf(float(b.life) / float(f.first_life), 0.0, 1.0)
		var size: float = clampf(float(b.aux) * 0.03, 0.09, 0.46)
		var phase: float = float(b.slot_tag * 13 + b.rot_x * 7 + b.rot_y * 3 + b.aux)
		var curl: float = sin(phase * 0.73)
		var axis: Vector3 = view.y + view.x * (curl * 0.24)
		var length: float = size * 1.6
		var width: float = size * 0.60
		var power: float = 0.24
		match b.kind:
			STREAM, SPOKE:
				# Project the actual motion. The hot end leads the wake.
				var step: Vector3 = WorldSpace.to_godot(b.x + b.vx, b.y + b.vy, b.z + b.vz) - at
				var flat: Vector3 = step.slide(view.z)
				if flat.length_squared() > 0.0001:
					axis = flat.normalized()
				if b.kind == STREAM:
					length = 0.5 + flat.length() * 0.66
					width = 0.2 + size * 1.25
					power = 0.17
				else:
					length = 0.3 + flat.length() * 0.3
					width = 0.2
					power = 0.5
				at -= axis * (length * 0.48)
			CINDER:
				# The same stream ID has changed direction and is losing heat.
				length = size * 0.76
				width = size * 0.41
				power = 0.085
			CROWN:
				axis += view.x * (float(b.vx - b.vy) * 0.0015)
				length *= 0.9 + heat * 0.5
				width *= 2.1
				power = 0.3
			CIRCLE:
				length = 0.21 + 0.31 * heat
				width = 0.07 + 0.085 * heat
				at += Vector3.UP * (length * 0.40)
				power = 0.29
			VENT:
				# The expanding head cools to soot above the narrow foot.
				length = 0.24 + size * 0.52
				width = 0.07 + size * 0.33
				power = 0.27 * heat + 0.035
			HEARTH:
				# The two headings written by the model arm drive two tongues.
				heat = 0.90 + 0.10 * cos(float(b.angle5) * TAU / 4096.0)
				curl = sin(float(b.angle2) * TAU / 4096.0)
				axis = view.y + view.x * (curl * 0.37)
				length = 0.54 * heat
				width = 0.23
				at += Vector3.UP * 0.36
				power = 0.40
		axis = axis.normalized()
		var across: Vector3 = axis.cross(-view.z)
		var share: float = 1.0 / float(_density[f.cell])
		var gain: float = power * LIFT * (0.22 + heat * 0.78) * share
		var soot: Color = smoke.lerp(ember, 0.19 * heat)
		soot.a = (0.12 + 0.29 * (1.0 - heat)) * sqrt(share)
		var plume: Vector3 = at + view.y * width + across * (width * curl * 0.4)
		if b.kind == STREAM or b.kind == SPOKE:
			plume -= axis * (length * 0.35)
		quad.call(liquid, plume, view.x * width * 1.8, view.y * length, soot, Vector2(1.0, 1.0))
		# Broad copper skirt, short off-centre straw core. Fold the second
		# tongue back across the first on the permanent two-part fire.
		var hot: Color = ember.lerp(heart, heat)
		_streak(quad, added, at, axis, across, length, width, ember, gain * 0.86)
		var lean: float = curl * 0.19
		if b.kind == HEARTH:
			lean = sin(float(b.angle5) * TAU / 4096.0) * 0.58 - curl * 0.37
		var core: Vector3 = (axis + across * lean).normalized()
		_streak(quad, added, at + across * (width * curl * 0.42), core, core.cross(-view.z),
			length * 0.63, width * 0.43, hot, gain)


static func _streak(quad: Callable, batch: RefCounted, at: Vector3, axis: Vector3,
		across: Vector3, length: float, width: float, tint: Color, gain: float) -> void:
	var colour: Color = Color(tint.r * gain, tint.g * gain, tint.b * gain, 1.0)
	quad.call(batch, at, axis * length, across * width, colour, Vector2(length / width, 0.0))
