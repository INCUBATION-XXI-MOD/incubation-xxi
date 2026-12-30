class_name XxiAmbient
extends RefCounted

## Set 8, --xxi-off=fxset8. The pool supplies the entire animation, including
## the zero-life frame before deletion. No births to replay, timers or tails.
## The layer owns visibility, the per-record omissions and both depth-tested batches.

const Layer := preload("res://game/fx/xxi_fx.gd")

const OFF: String = "fxset8"
const TUBE: int = 0
const DUST: int = 1
const WARNING: int = 2
const PANEL: int = 3
const SPOT: int = 4
const HEAL: int = 5
const POISON: int = 6

var enabled: bool = false
## In pool order. Keys are actual records, never the wrapping slot_tag.
var shown: Dictionary[Blob, int] = {}


func setup(requested: bool, off: PackedStringArray, unknown: PackedStringArray) -> void:
	# XxiLighting currently puts fxset8 in unknown. Also accept it after registration.
	enabled = requested and not off.has(OFF) and not unknown.has(OFF)


## Only stable fields, so a late bind or preset change also works halfway through.
static func classify(blob: Blob, name_of: Callable) -> int:
	if not blob.alive or blob.delay != 0:
		return -1
	if blob.class_id == 2 and blob.kind == 9 and blob.rot_x == 4 and blob.aux == 10:
		return DUST
	if blob.class_id == 0:
		if blob.kind == 31 and BlobPrograms.TUBE_SMOKE_MODELS.has(str(name_of.call(blob))):
			return TUBE
		if blob.kind == 37:
			var model: String = str(name_of.call(blob))
			if BlobPrograms.CROSS_MODELS.has(model):
				return HEAL
			if model == BlobPrograms.SKULL_MODEL:
				return POISON
	elif blob.class_id == 1:
		match blob.kind:
			41:
				if str(name_of.call(blob)) == BlobPrograms.BGB_WARNING_MODEL:
					return WARNING
			42:
				if str(name_of.call(blob)) == BlobPrograms.BGB_PANEL_MODEL:
					return PANEL
			55:
				if str(name_of.call(blob)) == BlobPrograms.BGB_SPOT_MODEL:
					return SPOT
	return -1


## Called inside the active, bound observe pass, including the first resync.
## The layer prunes its three dictionaries on disappearance and clears them on disable.
func observe(fx: Layer, blobs: Array[Blob]) -> void:
	shown.clear()
	if not enabled or not fx.active:
		return
	var name_of: Callable = Callable(fx, &"_model_name")
	for blob: Blob in blobs:
		var style: int = classify(blob, name_of)
		if style < 0:
			continue
		shown[blob] = style
		if style == TUBE:
			fx._debris_hidden[blob.get_instance_id()] = true
		elif style == DUST:
			fx._hidden[blob.get_instance_id()] = true
			fx._halo_gain[blob.get_instance_id()] = 0.0


## No independent mesh, surface or light per record. The practical fixtures
## and status silhouettes stay visible under their optical detail.
func draw(liquid: Layer.Batch, added: Layer.Batch, view: Basis) -> void:
	for blob: Blob in shown:
		if not blob.alive or blob.delay != 0:
			continue
		var at: Vector3 = WorldSpace.to_godot(blob.x, blob.y, blob.z)
		var style: int = shown[blob]
		match style:
			TUBE:
				_tube(liquid, added, view, at, blob)
			DUST:
				_dust(liquid, at, blob)
			WARNING, PANEL, SPOT:
				_fixture(added, view, at, blob, style)
			HEAL, POISON:
				_orbit(added, view, at, blob, style)


## A dark rolling fold and the warmer underside it uncovers. Six records
## can start together. Only one in three catches a reflected coal glint.
static func _tube(liquid: Layer.Batch, added: Layer.Batch, view: Basis, at: Vector3, b: Blob) -> void:
	var heat: float = float(b.life) / (float(b.life) + 2.0)
	var shear: float = clampf(float(b.vx - b.vy) / 96.0, -1.0, 1.0)
	var size: float = 0.23 + 0.34 * (1.0 - heat) + 0.07 * absf(shear)
	var side: Vector3 = view.x * size
	var lift: Vector3 = view.y * size
	var centre: Vector3 = at + lift * 0.35 + side * shear * 0.62
	var smoke: Vector2 = Vector2(1.0, Layer.SHAPE_SMOKE)
	Layer._quad(liquid, centre, side, lift * 1.28, Color(0.27, 0.28, 0.30, 0.22 + heat * 0.40), smoke)
	var lip: Vector3 = centre - lift * 0.41 - side * shear * 0.44
	Layer._quad(liquid, lip, side * 0.82, lift * 0.46, Color(0.62, 0.42, 0.28, 0.10 + heat * 0.34), smoke)
	if b.slot_tag % 3 == 0 and heat > 0.0:
		_soft(added, lip, side * 0.52, lift * 0.77, Color(0.026, 0.008, 0.002) * heat * heat)


## Thrown grit flattens into a fanned skirt. The actual atlas column opens
## the fan. The remaining life thins it, even when the floor cuts it short.
static func _dust(liquid: Layer.Batch, at: Vector3, b: Blob) -> void:
	var out: Vector3 = WorldSpace.to_godot(b.vx, b.vy, 0).normalized()
	if out.is_zero_approx():
		out = Vector3.RIGHT
	var side: Vector3 = Vector3.UP.cross(out)
	var spread: float = float(b.rot_y) / 7.0
	var weight: float = float(b.life) / (float(b.life) + 3.0)
	var grain: float = float((b.slot_tag * 13) % 17) / 16.0
	var width: float = (0.17 + 0.46 * spread) * (0.8 + 0.4 * grain)
	var centre: Vector3 = at + Vector3.UP * 0.045
	var smoke: Vector2 = Vector2(1.0, Layer.SHAPE_SMOKE)
	Layer._quad(liquid, centre, side * width, out * (0.22 + spread * 0.25) + Vector3.UP * 0.11,
		Color(0.33, 0.30, 0.26, 0.16 + 0.50 * weight), smoke)
	Layer._quad(liquid, centre + out * width * 0.27, out * width * 0.53, side * width * 0.28,
		Color(0.46, 0.40, 0.31, 0.08 + 0.36 * weight * grain), smoke)


## Use the model renderer's basis. The face catches the eye as the reflector
## sweeps past it. RGB controls intensity in xxi_glow, whose alpha is radial.
static func _fixture(added: Layer.Batch, view: Basis, at: Vector3, b: Blob, style: int) -> void:
	var frame: Basis = WorldSpace.joint_basis(b.rot_x, b.rot_y, b.rot_z)
	var aim: Vector3 = -frame.z
	var side: Vector3 = frame.x
	var face: float = maxf(0.0, aim.dot(view.z))
	var lens: Vector3 = at + aim * 0.095 + Vector3.UP * 0.075
	if style == PANEL:
		var level: float = 0.18 if b.angle1 == 0x400 else 1.0
		var glass: Color = Color(0.032, 0.185, 0.155) * level
		_soft(added, lens, side * 0.24, Vector3.UP * 0.105, glass * 0.32)
		_soft(added, lens - side * 0.048, side * 0.096, Vector3.UP * 0.026, glass)
		_soft(added, lens + side * 0.097, side * 0.032, Vector3.UP * 0.026, glass * 0.65)
		return
	var warning: bool = style == WARNING
	var tint: Color = Color(0.32, 0.081, 0.012) if warning else Color(0.14, 0.21, 0.25)
	var gain: float = 0.38 + 0.62 * pow(face, 4.0)
	_soft(added, lens, view.x * 0.12, view.y * 0.085, tint * gain)
	_soft(added, lens + aim * 0.12, aim * 0.31, side * 0.14, tint * 0.23)
	if warning:
		_soft(added, lens + aim * 0.47, aim * 0.49, side * 0.12, tint * 0.085)
	else:
		# A cool shaft spreading in suspended dust, stopping short of a tile.
		var slope: Vector3 = aim - Vector3.UP * 0.23
		_soft(added, lens + slope * 0.49, slope * 0.55, side * 0.21, tint * 0.14)
		_soft(added, lens + slope * 1.04, slope * 0.71, side * 0.34, tint * 0.07)


## Half-height status markers. A continuous mint edge for a cross, two
## separated sulphur cuts for a skull. The axis follows the actual radius.
static func _orbit(added: Layer.Batch, view: Basis, at: Vector3, b: Blob, style: int) -> void:
	var radial: Vector3 = at - WorldSpace.to_godot(b.vx, b.vy, b.z)
	var along: Vector3 = Vector3.UP.cross(radial).normalized()
	if along.is_zero_approx():
		along = view.x
	var across: Vector3 = view.z.cross(along).normalized()
	if across.is_zero_approx():
		across = view.y
	var size: float = clampf(radial.length() * 0.25, 0.105, 0.23)
	var level: float = 0.45 + 0.55 * smoothstep(0.0, 4.0, float(b.life))
	var edge: Vector3 = at - Vector3.UP * 0.085
	if style == HEAL:
		_soft(added, edge, along * size, across * 0.047, Color(0.028, 0.186, 0.144) * level)
	else:
		var acid: Color = Color(0.21, 0.167, 0.017) * level
		for sign_value: float in [-1.0, 1.0]:
			_soft(added, edge + along * size * sign_value * 0.62, along * size * 0.47, across * 0.06, acid)


static func _soft(batch: Layer.Batch, at: Vector3, dx: Vector3, dy: Vector3, colour: Color) -> void:
	Layer._quad(batch, at, dx, dy, colour, Vector2(1.0, Layer.SHAPE_LIGHT))
