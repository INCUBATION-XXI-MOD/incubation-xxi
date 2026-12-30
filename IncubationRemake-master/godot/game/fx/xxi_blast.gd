class_name XxiBlast
extends MeshInstance3D

## Sprint 301, `--xxi-fx` part `fxexplo`: the volumes of an explosion -- a flame that is hot at its core and cool
## at its edge, and smoke lit from inside that thins away (`xxi_blast.gdshader`). The effects layer owns it, throws into it
## and steps it; presentation only, every random value from the generator handed to [method burst].

const SHADER: String = "res://game/fx/shaders/xxi_blast.gdshader"
## One explosion is 107 puffs: room for four at once, so a later blast does not cut an earlier fireball short.
const MAX_PUFFS: int = 440
## The record column of the 1997 explosion (nine rings, 0.6 m apart) is drawn at this share of its height.
const HEIGHT_SHARE: float = 0.4
const FLAME_PULL: float = 0.7


class Puff:
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var age: float = 0.0
	var life: float = 1.0
	var from: float = 0.3
	var to: float = 1.0
	var glow: float = 0.0
	var opacity: float = 1.0
	var flame: bool = false
	var small_burst: bool = false
	var seed_value: float = 0.0


var puffs: Array[Puff] = []
var _mesh: ImmediateMesh = ImmediateMesh.new()


## False when the shader did not load.
func setup() -> bool:
	var shader: Shader = load(SHADER) as Shader
	if shader == null:
		return false
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.render_priority = 2
	material_override = material
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1000, -100, -1000), Vector3(2000, 300, 2000))
	return true


## One explosion about `centre` (on the floor). `records` are the 1997 fire records, `(x, y, z)` in the world and
## `w` the seconds until each shows: the flame follows where and when the game throws them.
func burst(centre: Vector3, records: Array[Vector4], rng: RandomNumberGenerator) -> void:
	for record: Vector4 in records:
		var at: Vector3 = Vector3(lerpf(centre.x, record.x, FLAME_PULL),
			centre.y + maxf(0.25, (record.y - centre.y) * HEIGHT_SHARE), lerpf(centre.z, record.z, FLAME_PULL))
		var out: Vector3 = Vector3(at.x - centre.x, 0.0, at.z - centre.z)
		_add(true, at, out * rng.randf_range(0.6, 1.4) + Vector3.UP * rng.randf_range(0.3, 1.1), record.w,
			rng.randf_range(0.42, 0.75), rng.randf_range(0.35, 0.5), rng.randf_range(0.75, 1.15), 0.0, 0.95, rng)
	# The first instant: a tight hot body.
	for i: int in 4:
		var at: Vector3 = centre + _round(rng) * 0.25 + Vector3.UP * rng.randf_range(0.3, 0.7)
		_add(true, at, _round(rng) * 1.2, 0.0, rng.randf_range(0.25, 0.35), 0.35, rng.randf_range(0.9, 1.2),
			0.0, 1.0, rng)
	# The column of smoke, lit from the fire under it.
	for i: int in 30:
		var side: Vector3 = _round(rng) * rng.randf_range(0.1, 0.75)
		var at: Vector3 = centre + side + Vector3.UP * rng.randf_range(0.3, 1.4)
		_add(false, at, side * 0.5 + Vector3.UP * rng.randf_range(0.35, 0.95), rng.randf_range(0.04, 0.4),
			rng.randf_range(2.2, 4.8), 0.4, rng.randf_range(0.8, 1.7), 1.0, rng.randf_range(0.55, 0.85), rng)
	# Dust and smoke thrown out along the floor.
	for i: int in 10:
		var dir: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * (float(i) + rng.randf()) / 10.0)
		_add(false, centre + dir * 0.4 + Vector3.UP * 0.25, dir * rng.randf_range(2.2, 3.4), 0.02,
			rng.randf_range(0.9, 1.4), 0.25, rng.randf_range(0.55, 0.85), 0.35, 0.5, rng)
	# What is still smouldering after.
	for i: int in 22:
		var at: Vector3 = centre + _round(rng) * rng.randf_range(0.0, 1.0) + Vector3.UP * 0.12
		_add(false, at, Vector3.UP * rng.randf_range(0.25, 0.55) + _round(rng) * 0.08, rng.randf_range(0.9, 6.5),
			rng.randf_range(1.8, 3.2), 0.1, rng.randf_range(0.35, 0.7), 0.8, 0.5, rng)
	# Small flames that go on burning in what is left.
	for i: int in 14:
		var at: Vector3 = centre + _round(rng) * rng.randf_range(0.1, 0.9) + Vector3.UP * 0.12
		_add(true, at, Vector3.UP * rng.randf_range(0.15, 0.4), rng.randf_range(0.5, 3.6),
			rng.randf_range(0.4, 0.9), 0.08, rng.randf_range(0.14, 0.26), 0.0, 0.9, rng)


## Sprint 330: a lesser burst about `centre`: a white-hot heart, a few tongues cooling around it, `smoke` puffs
## and dust along the floor. `size` in metres; nothing outlives `seconds`.
func pop(centre: Vector3, size: float, smoke: int, seconds: float, rng: RandomNumberGenerator) -> void:
	var heart: Vector3 = centre + Vector3.UP * (0.48 + size * 0.64)
	_add(true, heart, Vector3.UP * 0.5, 0.0, minf(0.36, seconds), size * 0.6, size * 1.47, 0.0, 1.0, rng, true)
	for i: int in 9:
		var side: Vector3 = _round(rng) * size * 0.65
		var vel: Vector3 = side * 2.2 + Vector3.UP * rng.randf_range(0.5, 1.6)
		var delay: float = minf(rng.randf_range(0.0, 0.08), seconds * 0.5)
		_add(true, heart + side + Vector3.UP * rng.randf_range(-0.4, size * 0.78), vel, delay,
			minf(rng.randf_range(0.35, 0.8), seconds - delay), size * 0.3, size * rng.randf_range(0.68, 1.04), 0.0, 0.95, rng, true)
	for i: int in smoke:
		var side: Vector3 = _round(rng) * size * 0.65
		var at: Vector3 = centre + side + Vector3.UP * rng.randf_range(0.48, size * 1.88)
		var vel: Vector3 = side + Vector3.UP * rng.randf_range(0.65, 1.28)
		var delay: float = minf(rng.randf_range(0.03, 0.18), seconds * 0.5)
		_add(false, at, vel, delay, minf(rng.randf_range(1.2, 2.8), seconds - delay), size * 0.35,
			size * rng.randf_range(0.8, 1.4), 0.8, rng.randf_range(0.55, 0.85), rng, true)
	for i: int in smoke / 2:
		var dir: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * (float(i) + rng.randf()) / float(maxi(1, smoke / 2)))
		_add(false, centre + dir * size * 0.3 + Vector3.UP * 0.2, dir * size * rng.randf_range(2.2, 3.2), 0.02,
			minf(rng.randf_range(0.7, 1.2), seconds - 0.02), size * 0.2, size * rng.randf_range(0.45, 0.75), 0.25, 0.45, rng, true)


static func _round(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))


func _add(flame: bool, at: Vector3, vel: Vector3, delay: float, life: float, from: float, to: float, glow: float,
		opacity: float, rng: RandomNumberGenerator, small_burst: bool = false) -> void:
	var p: Puff = Puff.new()
	p.flame = flame
	p.small_burst = small_burst
	p.pos = at
	p.vel = vel
	p.age = -delay
	p.life = life
	p.from = from
	p.to = to
	p.glow = glow
	p.opacity = opacity
	p.seed_value = rng.randf()
	if puffs.size() >= MAX_PUFFS:
		puffs.remove_at(0)
	puffs.append(p)


func clear() -> void:
	puffs.clear()
	_mesh.clear_surfaces()


func step(delta: float) -> void:
	var live: Array[Puff] = []
	for p: Puff in puffs:
		p.age += delta
		if p.age >= p.life:
			continue
		if p.age > 0.0:
			# Thrown fast, braked by the air, and the smoke goes on rising.
			p.vel.x *= exp(-delta * 2.6)
			p.vel.z *= exp(-delta * 2.6)
			p.vel.y *= exp(-delta * 0.5)
			p.pos += p.vel * delta
		live.append(p)
	puffs = live


## The frame's quads, facing the camera, far before near.
func draw_for(view: Basis, eye: Vector3) -> void:
	_mesh.clear_surfaces()
	var forward: Vector3 = -view.z
	var shown: Array[Puff] = []
	for p: Puff in puffs:
		if p.age >= 0.0:
			shown.append(p)
	if shown.is_empty():
		return
	shown.sort_custom(func(a: Puff, b: Puff) -> bool: return (a.pos - eye).dot(forward) > (b.pos - eye).dot(forward))
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Puff in shown:
		var t: float = p.age / p.life
		var size: float = lerpf(p.from, p.to, 1.0 - pow(1.0 - t, 2.5))
		var dx: Vector3 = view.x * size
		var dy: Vector3 = view.y * size
		var fade_in: float = clampf(p.age / (0.02 if p.flame else 0.15), 0.0, 1.0)
		_mesh.surface_set_color(Color(1.0 if p.small_burst else 0.0, p.glow, 0.0, p.opacity * fade_in))
		_mesh.surface_set_uv2(Vector2(t, p.seed_value * 0.99 + (2.0 if p.flame else 0.0)))
		var corners: Array[Vector3] = [p.pos - dx + dy, p.pos + dx + dy, p.pos + dx - dy, p.pos - dx - dy]
		var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			_mesh.surface_set_uv(uvs[i])
			_mesh.surface_add_vertex(corners[i])
	_mesh.surface_end()
