class_name XxiSpores
extends RefCounted

## Set 7 follows the pool like the blood cards. No birth queue, integration or
## independent expiry. A preset change can join an arc already in progress.
const OFF: String = "fxset7"
## Set 7 is PARKED (two judge rounds, impact scene below the bar; s337): off unless this flag is given.
const ON_ARG: String = "--xxi-fxset7"
const CANNON: int = BlobPrograms.SPORE_KIND
const SPORES: int = 40
const SPORE_SPARKS: int = 23
const STING_SPARKS: int = 33
const CLOUD_ROW: int = BlobPrograms.SPORE_ROW
const SPARK_ROW: int = 6

## UV2.y of the existing liquid batch (xxi_drop). No additive pass.
const DROP: float = 0.0
const VEIL: float = 5.0
const SEED: float = 6.0
const POLLEN: float = 7.0
const SOLID: float = 3.0

var live: Array[Blob] = []
var _sap: Color
var _pollen: Color


## Also honour the raw token in builds whose lighting list does not yet
## advertise this part. Never treat a longer name as a match.
static func disabled(args: PackedStringArray, off: PackedStringArray) -> bool:
	if off.has(OFF):
		return true
	for arg: String in args:
		if arg.begins_with("--xxi-off="):
			for part: String in arg.trim_prefix("--xxi-off=").split(","):
				if part.strip_edges() == OFF:
					return true
	return false


## Match stable creator fields, including the growing size of kind 33.
## Life and delay may already have counted down at the first observation.
static func matches(b: Blob) -> bool:
	if b.class_id != 2:
		return false
	match b.kind:
		CANNON:
			return b.rot_x == CLOUD_ROW and b.aux == BlobPrograms.SPORE_AUX
		SPORES:
			return b.rot_x == CLOUD_ROW and b.aux == 3
		SPORE_SPARKS:
			return b.rot_x == SPARK_ROW and b.aux == 3
		STING_SPARKS:
			return b.rot_x == CLOUD_ROW and b.vz == 0 and b.aux >= 5 and b.aux <= 13
	return false


## The host prunes ids missing from this observation and clears both maps
## on deactivation. Only take a sprite when its row colour is available.
func observe(blobs: Array[Blob], hidden: Dictionary, halo: Dictionary, tiles: PackedColorArray) -> void:
	live.clear()
	var cloud: Color = Color.TRANSPARENT
	var spark: Color = Color.TRANSPARENT
	if tiles.size() >= BlobSprites.GRID * BlobSprites.GRID:
		cloud = tiles[CLOUD_ROW * BlobSprites.GRID]
		spark = tiles[SPARK_ROW * BlobSprites.GRID]
	_sap = cloud.lerp(Color(0.42, 0.66, 0.26), 0.92)
	_pollen = spark.lerp(Color(0.46, 0.80, 0.30), 1.0)
	for b: Blob in blobs:
		if not matches(b):
			continue
		var id: int = b.get_instance_id()
		var available: bool = spark.a > 0.0 if b.kind == SPORE_SPARKS else cloud.a > 0.0
		if not available or not b.alive or b.delay != 0:
			# A rebind can lose a row while its records are still in the pool.
			hidden.erase(id)
			halo.erase(id)
			continue
		live.append(b)
		hidden[id] = true
		halo[id] = 0.0


## The caller supplies its own quad writer and liquid batch. Project the
## velocity into the image so an end-on shot still has a finite silhouette.
## Keep the life-zero pose until the pool actually releases the record.
func draw(view: Basis, liquid: RefCounted, quad: Callable) -> void:
	for b: Blob in live:
		if not b.alive or b.delay != 0:
			continue
		var at: Vector3 = WorldSpace.to_godot(b.x, b.y, b.z)
		var motion: Vector3 = WorldSpace.to_godot_v(Vector3(float(b.vx), float(b.vy), float(b.vz)))
		var axis: Vector3 = motion.slide(view.z)
		axis = axis.normalized() if axis.length_squared() > 0.000001 else view.y
		var side: Vector3 = view.z.cross(axis)
		var column: int = posmod(b.rot_y, BlobSprites.GRID)
		var phase: float = float(column) / float(BlobSprites.GRID - 1)
		var offset: float = float(posmod(b.slot_tag * 17, 41)) / 41.0
		var swirl: float = offset * 11.0 + phase * 2.0
		var end: float = 0.72 if b.life == 0 else 1.0
		match b.kind:
			CANNON:
				# A lobed seed with a ragged trailing sheath and an exposed
				# wet seam. The seam rolls with the original flip-book.
				var roll: float = cos(TAU * float(column) / float(BlobSprites.GRID))
				var husk: Color = _sap.darkened(0.55)
				var seam: Color = _sap.lightened(0.22)
				quad.call(liquid, at - axis * 0.34, axis * 1.37, side * 0.68,
					Color(_sap, 0.66 * end), Vector2(swirl, VEIL))
				quad.call(liquid, at, axis * 0.29, side * 0.21,
					Color(husk, 0.98 * end), Vector2(swirl, SEED))
				quad.call(liquid, at + axis * 0.08 + side * (0.12 * roll), axis * 0.20,
					side * 0.11, Color(seam, 0.75 * end), Vector2(swirl + 1.5, SEED))
			SPORES, SPORE_SPARKS:
				# Records spawn in tight groups. Spread each parcel by its own
				# velocity and slot, then let its eddy turn with pool age.
				var seed: float = float(posmod(b.slot_tag * 137 + b.vx * 13 + b.vy * 31, 997)) / 997.0
				var turn: float = TAU * seed + phase * 1.65
				var bulk: bool = b.kind == SPORES
				var spread: float = 0.52 + 0.37 * offset + 0.24 * phase
				var density: float = (1.0 - 0.62 * phase) * end
				if not bulk:
					# Mist and grain share one centred card. UV2.y carries radial spread.
					quad.call(liquid, at, view.x * spread, view.y * spread * 0.83,
						Color(_pollen, density), Vector2(turn, POLLEN + offset))
					continue
				quad.call(liquid, at, view.x * spread, view.y * spread * 0.83,
					Color(_sap, density * 0.24), Vector2(turn + swirl, VEIL))
				var reach: float = (0.12 + 0.43 * offset) * (0.82 + 0.58 * phase)
				var centre: Vector3 = at + view.x * (cos(turn) * reach) + view.y * (sin(turn) * reach * 0.78)
				var radius: float = (0.018 + 0.045 * seed * seed) * 1.35
				var pigment: Color = _sap.darkened(0.55).lerp(_pollen.lightened(0.27), offset)
				quad.call(liquid, centre, axis * radius * 1.2, side * radius,
					Color(pigment, (0.95 - 0.44 * phase) * end), Vector2(swirl, SEED))
			STING_SPARKS:
				# The caller already gives the pair opposing headings.
				# A thin keratin barb, pale on its leading edge.
				var length: float = 0.018 * float(b.aux)
				var width: float = 0.036 - 0.012 * phase
				quad.call(liquid, at, axis * length, side * width,
					Color(_sap.darkened(0.30), 0.93 * end), Vector2(length / width, SOLID))
				quad.call(liquid, at + axis * (length * 0.65), axis * (length * 0.35), side * width,
					Color(_sap.lightened(0.33), 0.90 * end), Vector2(length * 0.35 / width, SOLID))
