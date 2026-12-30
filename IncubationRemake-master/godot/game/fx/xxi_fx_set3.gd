class_name XxiBursts
extends RefCounted

## Sprint 330, part `fxset3` of the effects layer: which of a frame's births are the other explosions of the game -- a mine's
## plume, the debris of `Explosion2`, a barrel bursting, its shrapnel and the shock wave's ring. Recognition only
## (pure: the same births, the same answer); the layer draws them. The records themselves are only read.

const OFF: String = "fxset3"

const MINE: int = 0
const DEBRIS: int = 1
const BARREL: int = 2
const SHRAPNEL: int = 3
const SHOCK: int = 4

const PLUME_KIND: int = 0x4B
## The three plume records of `BlobPrograms.mine_plume`: life -> rise.
const PLUME_RISE: Dictionary[int, int] = {10: 0x280, 6: 0x1E0, 5: 0x140}
const TUMBLE_KIND: int = 5
const TUMBLE_LIFE: int = 100
const SHRAPNEL_KIND: int = 0x27
const SHRAPNEL_LIFE: int = 0x32
const SHOCK_KIND: int = 0x0D
## A sprite explosion of sprint 301 born this near (engine units) already tells this one.
const COVERED_REACH: float = 3200.0

## Per type: the fireball's size (metres), its smoke puffs, the light's gain and reach, the scorch's width.
const SIZE: Array[float] = [0.9, 1.2, 1.6, 1.1, 0.0]
const SMOKE: Array[int] = [8, 10, 16, 10, 0]
const LIGHT: Array[Vector2] = [Vector2(1.5, 5.5), Vector2(2.1, 7.0), Vector2(3.0, 8.0), Vector2(1.8, 6.5),
	Vector2(1.2, 6.0)]
const SCORCH: Array[float] = [1.3, 1.7, 2.6, 1.8, 0.0]


class Burst:
	var type: int = 0
	## Engine units.
	var pos: Vector3 = Vector3.ZERO
	var records: Array[Blob] = []
	## False where another burst of the spot gives the light.
	var lit: bool = true
	## False where another burst of the spot is the bigger fireball.
	var fire: bool = true

	## The longest of its records, delay included, in pool ticks: what we draw for them lasts no longer.
	func ticks() -> int:
		var most: int = 0
		for blob: Blob in records:
			most = maxi(most, blob.delay + blob.life)
		return most


## `name_of` answers a record's model name ("" where unknown); `covered` are the places (engine units) of this
## frame's sprite explosions.
static func classify(born: Array[Blob], name_of: Callable, covered: Array[Vector3] = []) -> Array[Burst]:
	var out: Array[Burst] = []
	var by_key: Dictionary[Vector4i, Burst] = {}
	for blob: Blob in born:
		var type: int = _type_of(blob, name_of)
		if type < 0:
			continue
		var at: Vector3 = Vector3(float(blob.x), float(blob.y), float(blob.z))
		var told: bool = false
		for other: Vector3 in covered:
			if absf(at.x - other.x) <= COVERED_REACH and absf(at.y - other.y) <= COVERED_REACH:
				told = true
		if told and type != SHOCK:
			continue
		var key: Vector4i = Vector4i(type, blob.x, blob.y, blob.z)
		var burst: Burst = by_key.get(key)
		if burst == null:
			burst = Burst.new()
			burst.type = type
			burst.pos = at
			burst.lit = not told
			burst.fire = not told
			by_key[key] = burst
			out.append(burst)
		burst.records.append(blob)
	# Bursts born together on one spot are one explosion: its light and its fireball are the strongest one's
	# (a mine's plume and its debris, the debris and its shrapnel, a barrel and its pieces).
	for own: Burst in out:
		for other: Burst in out:
			if other == own or absf(own.pos.x - other.pos.x) > COVERED_REACH \
					or absf(own.pos.y - other.pos.y) > COVERED_REACH:
				continue
			if _stronger(other, own, out):
				own.lit = false
				if SIZE[own.type] <= SIZE[other.type]:
					own.fire = false
	return out


## True where `a` beats `b` for the spot's light: the bigger gain, the earlier of two equal ones.
static func _stronger(a: Burst, b: Burst, all: Array[Burst]) -> bool:
	var ga: float = LIGHT[a.type].x
	var gb: float = LIGHT[b.type].x
	return ga > gb or (ga == gb and all.find(a) < all.find(b))


static func _type_of(blob: Blob, name_of: Callable) -> int:
	if blob.class_id == 2:
		if blob.kind == PLUME_KIND and blob.vx == 0 and blob.vy == 0 and PLUME_RISE.get(blob.life, -1) == blob.vz:
			return MINE
		return -1
	if blob.class_id != 0:
		return -1
	var tumbling: bool = blob.kind == TUMBLE_KIND and blob.life == TUMBLE_LIFE
	var shrapnel: bool = blob.kind == SHRAPNEL_KIND and blob.life == SHRAPNEL_LIFE
	if not (tumbling or shrapnel or blob.kind == SHOCK_KIND):
		return -1
	var model: String = str(name_of.call(blob))
	if tumbling and model.begins_with("A_BDEBI"):
		return BARREL
	if tumbling and model.begins_with("A_DEBRIS"):
		return DEBRIS
	if shrapnel and model.begins_with("A_DEBRIS"):
		return SHRAPNEL
	if blob.kind == SHOCK_KIND and model.begins_with("A_EXPL05"):
		return SHOCK
	return -1
