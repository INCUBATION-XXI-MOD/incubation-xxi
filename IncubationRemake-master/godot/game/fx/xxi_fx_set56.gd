class_name XxiBeams
extends RefCounted

## Sprint 335, part `fxset56` of the effects layer: the lasers (set 5: `Laser`, `LaserHit2`, `LaserBarrier`) and the
## plasma and energy weapons (set 6: `EnergyCannon`, `PlasmaBallImpact`, `PlasmaExplosion2`) of the 21st Century
## Edition. The game's own dots, shards and sparks are left out of the picture, the layer draws a beam with a hot
## core and a falloff, a strike with a flare and thin sparks, plasma as a dense, cold fire. Presentation only:
## what is recognised is a pure function of the births ([method classify], from the creators' own signatures); the
## records themselves are only read. Nothing here draws a random number out of the game's generator (own seed), and
## nothing lives longer than the longest of the records it stands for.
##
## | Birth | Creator | What it is |
## |---|---|---|
## | `A_LASERG` kind 1 life 4 | `LaserGreen` (weapon 10) | a green beam |
## | `A_BLASER` kind 38 life 5 | `BlueLaser` (weapon 45) | a blue beam |
## | sprites kind 63 x6 + 64 | `Laser` (weapon 14) | a bolt: the lead runs a field a tick |
## | sprites kind 70 x n + 71 | `Laser` (weapon 47) | a beam that grows from the muzzle |
## | `A_LASERG` kind 1 life 9 | `LaserBarrier` | three beams at three heights |
## | `A_PLSMA1` kind 1 x3 + `A_BLIZ02/03` kind 12 | `PlasmaBeam` (weapon 43) | a plasma beam |
## | `A_BLIZ02/03` kind 61 life 100 | `EnergyCannon` (weapon 9) | two seeking plasma shards: a comet each |
## | `A_PLSMA1` kind 8 life 10 | `PlasmaExplosion2` (weapon 9's impact) | a plasma burst |
## | `A_FUNKE` kind 24 life 60 x40 | `PlasmaBallImpact` (weapon 43's impact) | embers of plasma |
## | `A_SPARK` kind 34 x50 (+ sprite kind 51) | `LaserHit2` / sparks | a strike |

## The effects layer's script, by path: the isolation suite lets only the hook file and the layer name the layer's class.
const Layer := preload("res://game/fx/xxi_fx.gd")
const OFF: String = "fxset56"
## The explicit flag that turns the parked set 6 (plasma beam, energy cannon, plasma impacts) on.
const PLASMA_ON_ARG: String = "--xxi-fxset6"
## The layer's own particle kind (after [constant Layer.P_BRIDGE] = 19); [member Layer.Particle.spin] is its style.
const P_BEAM: int = 20
const SEED: int = 20261213

const GREEN: int = 0
const BLUE: int = 1
const BOLT: int = 2
const DOTS: int = 3
const BARRIER: int = 4
const PLASMA_BEAM: int = 5
const CANNON: int = 6
const PLASMA_HIT: int = 7
const EMBERS: int = 8
const STRIKE: int = 9
const TYPES: int = 10

const LASERG_KIND: int = 1
const LASERG_LIFE: int = 4
const BARRIER_LIFE: int = 9
const BLASER_KIND: int = 0x26
const BOLT_KIND: int = 0x3F
const BOLT_LEAD_KIND: int = 0x40
const DOTS_KIND: int = 0x46
const DOTS_TAIL_KIND: int = 0x47
const PLASMA_HEAD_KIND: int = 1
const PLASMA_TRAIL_KIND: int = 12
const CANNON_KIND: int = 0x3D
const CANNON_LIFE: int = 100
const HIT_KIND: int = 8
const HIT_LIFE: int = 10
const EMBER_KIND: int = 0x18
const EMBER_LIFE: int = 0x3C
const SPARK_KIND: int = 0x22
const EMITTER_KIND: int = 0x33
## A strike has (at least) this many sparks of one spot; the emitter that lights it stands on the same point.
const STRIKE_SPARKS: int = 8
## Engine units: a beam's strike this near its end is its own.
const STRIKE_REACH: float = 4800.0
const TICKS_PER_SECOND: float = 20.0
## How long a shard's glow stays behind where the record was.
const COMET_SECONDS: float = 0.22
## fxfix: how far along the beam a bolt's head is born, and how long before the records end its end flare is up.
const BOLT_HEAD: float = 1.8
const BOLT_FLARE_LEAD: float = 0.1
## fxfix: metres per second squared for a record that loses `units` of z a tick (1600 units a metre, 20 ticks a
## second): kind 34 (laser sparks) loses 1, kind 24 (plasma embers) loses 0x32.
const SPARK_GRAVITY: float = (1.0 / 1600.0) * TICKS_PER_SECOND * TICKS_PER_SECOND
const EMBER_GRAVITY: float = (50.0 / 1600.0) * TICKS_PER_SECOND * TICKS_PER_SECOND

## Particle styles ([member Layer.Particle.spin]).
const S_LINE: int = 0
const S_SPARK: int = 1
const S_FLARE: int = 2
const S_EMBER: int = 3
const S_RING: int = 4
const S_COMET: int = 5

## Metres, half widths: the beam's glow, its body and its white-hot core.
const HALO_WIDTH: float = 0.13
const BODY_WIDTH: float = 0.055
const CORE_WIDTH: float = 0.02
const HALO_LEVEL: float = 0.55
const BODY_LEVEL: float = 1.1
## How much of the page's own colour the layer's colour keeps; the rest of the lift is towards white.
const PAGE_LIFT: float = 1.9
const COOL: Color = Color(0.25, 0.62, 1.0)
## The grade of the blue laser: its page's colour pulled this far towards blue (the page is shared and reads green).
const BLUE_GRADE: Color = Color(0.3, 0.55, 1.0)
const BLUE_SHARE: float = 0.8

## Per type: the light's gain and reach (metres), the scorch's width (metres), the strike's flare (metres).
const LIGHT: Array[Vector2] = [Vector2(1.5, 6.0), Vector2(1.5, 6.0), Vector2(1.6, 6.0), Vector2(1.3, 5.0),
	Vector2(0.0, 0.0), Vector2(1.0, 5.0), Vector2(0.0, 0.0), Vector2(1.5, 6.0), Vector2(0.7, 4.5),
	Vector2(1.4, 5.0)]
const SCORCH: Array[float] = [0.5, 0.5, 0.55, 0.45, 0.0, 0.5, 0.0, 1.4, 1.1, 0.5]


class Feature:
	var type: int = 0
	## Engine units: where it starts (a beam's muzzle) and where it ends; for a point effect both are its place.
	var origin: Vector3 = Vector3.ZERO
	var end: Vector3 = Vector3.ZERO
	## A moving thing's velocity per pool tick (engine units); zero for a still one.
	var step: Vector3 = Vector3.ZERO
	var wait: int = 0
	## The longest of its records, delay included, in pool ticks: what we draw for them lasts no longer.
	var ticks: int = 0
	var records: Array[Blob] = []
	## A barrier's height index, a beam's colour page.
	var level: int = 0
	var model: String = ""
	## For a beam of sprites (no model page): the effect-atlas tile its records are drawn from (-1: none).
	var tile: Vector2i = Vector2i(-1, -1)
	## Pool ticks between its first record's delay and its last's.
	var spread: int = 0


## What a frame's births are, out of the creators' signatures. `name_of` answers a record's model name ("" where
## unknown). Only reads.
static func classify(born: Array[Blob], name_of: Callable) -> Array[Feature]:
	var out: Array[Feature] = []
	var lines: Dictionary[Vector2i, Array] = {}
	var barrier: Array[Blob] = []
	var blue: Array[Blob] = []
	var bolts: Array[Blob] = []
	var lead: Array[Blob] = []
	var dots: Array[Blob] = []
	var tail: Array[Blob] = []
	var heads: Array[Blob] = []
	var trail: Array[Blob] = []
	var cannon: Array[Blob] = []
	var hits: Array[Blob] = []
	var embers: Array[Blob] = []
	var sparks: Array[Blob] = []
	var emitters: Array[Blob] = []
	for blob: Blob in born:
		if blob.class_id == 2:
			if blob.kind == BOLT_KIND and blob.life > 0:
				bolts.append(blob)
			elif blob.kind == BOLT_LEAD_KIND and blob.life > 0:
				lead.append(blob)
			elif blob.kind == DOTS_KIND:
				dots.append(blob)
			elif blob.kind == DOTS_TAIL_KIND:
				tail.append(blob)
			elif blob.kind == EMITTER_KIND:
				emitters.append(blob)
			continue
		if blob.class_id != 0:
			continue
		match blob.kind:
			LASERG_KIND:
				if blob.life == LASERG_LIFE and str(name_of.call(blob)).begins_with("A_LASERG"):
					var key: Vector2i = Vector2i(blob.rot_x, blob.rot_z)
					if not lines.has(key):
						lines[key] = []
					lines[key].append(blob)
				elif blob.life == BARRIER_LIFE and str(name_of.call(blob)).begins_with("A_LASERG"):
					barrier.append(blob)
				elif str(name_of.call(blob)).begins_with("A_PLSMA1"):
					heads.append(blob)
			BLASER_KIND:
				if str(name_of.call(blob)).begins_with("A_BLASER"):
					blue.append(blob)
			PLASMA_TRAIL_KIND:
				if str(name_of.call(blob)).begins_with("A_BLIZ0"):
					trail.append(blob)
			CANNON_KIND:
				if blob.life == CANNON_LIFE and str(name_of.call(blob)).begins_with("A_BLIZ0"):
					cannon.append(blob)
			HIT_KIND:
				if blob.life == HIT_LIFE and str(name_of.call(blob)).begins_with("A_PLSMA1"):
					hits.append(blob)
			EMBER_KIND:
				if blob.life == EMBER_LIFE and str(name_of.call(blob)).begins_with("A_FUNKE"):
					embers.append(blob)
			SPARK_KIND:
				if str(name_of.call(blob)).begins_with("A_SPARK"):
					sparks.append(blob)
	# The strikes first: a beam's end is known by the strike that stands on it.
	var strikes: Array[Feature] = _strikes(sparks, emitters)
	for key: Vector2i in lines:
		var row: Array[Blob] = []
		row.assign(lines[key])
		var beam: Feature = _line(row, GREEN, strikes)
		if beam != null:
			beam.model = "A_LASERG"
			out.append(beam)
	if not blue.is_empty():
		var shot: Feature = _line(blue, BLUE, strikes)
		if shot != null:
			shot.model = "A_BLASER"
			out.append(shot)
	for feature: Feature in _barrier(barrier):
		out.append(feature)
	var bolt: Feature = _find_bolt(bolts, lead)
	if bolt != null:
		out.append(bolt)
	var growing: Feature = _find_growing(dots, tail)
	if growing != null:
		out.append(growing)
	var plasma: Feature = _find_plasma_beam(heads, trail)
	if plasma != null:
		out.append(plasma)
	if not cannon.is_empty():
		var shards: Feature = _point(CANNON, cannon)
		shards.model = "A_BLIZ03"
		out.append(shards)
	for blob: Blob in hits:
		var one: Array[Blob] = [blob]
		var burst: Feature = _point(PLASMA_HIT, one)
		burst.model = "A_PLSMA1"
		out.append(burst)
	if embers.size() >= STRIKE_SPARKS:
		var dense: Feature = _point(EMBERS, embers)
		dense.model = "A_FUNKE"
		out.append(dense)
	out.append_array(strikes)
	return out


static func _point(type: int, records: Array[Blob]) -> Feature:
	var feature: Feature = Feature.new()
	feature.type = type
	feature.records = records
	var sum: Vector3 = Vector3.ZERO
	var least: int = 1 << 30
	for blob: Blob in records:
		sum += Vector3(float(blob.x), float(blob.y), float(blob.z))
		feature.ticks = maxi(feature.ticks, blob.delay + blob.life)
		least = mini(least, blob.delay)
	feature.origin = sum / float(maxi(records.size(), 1))
	feature.end = feature.origin
	feature.wait = least
	return feature


## The sparks of one spot, with the sprite emitter that stands on it, are one strike.
static func _strikes(sparks: Array[Blob], emitters: Array[Blob]) -> Array[Feature]:
	var out: Array[Feature] = []
	var by_spot: Dictionary[Vector3i, Array] = {}
	for blob: Blob in sparks:
		var spot: Vector3i = Vector3i(blob.x, blob.y, blob.z)
		if not by_spot.has(spot):
			by_spot[spot] = []
		by_spot[spot].append(blob)
	for spot: Vector3i in by_spot:
		var group: Array[Blob] = []
		for blob: Blob in by_spot[spot]:
			group.append(blob)
		if group.size() < STRIKE_SPARKS:
			continue
		var feature: Feature = _point(STRIKE, group)
		feature.origin = Vector3(spot)
		feature.end = feature.origin
		for emitter: Blob in emitters:
			if emitter.x == spot.x and emitter.y == spot.y and emitter.z == spot.z:
				feature.records.append(emitter)
				feature.ticks = maxi(feature.ticks, emitter.delay + emitter.life)
		out.append(feature)
	return out


## The two extremes of a row of still dots: the pair farthest apart.
static func _extremes(records: Array[Blob]) -> Array[Vector3]:
	var first: Vector3 = _at(records[0])
	var far: Vector3 = first
	for blob: Blob in records:
		if _at(blob).distance_squared_to(first) > far.distance_squared_to(first):
			far = _at(blob)
	var other: Vector3 = far
	for blob: Blob in records:
		if _at(blob).distance_squared_to(far) > other.distance_squared_to(far):
			other = _at(blob)
	return [other, far]


static func _at(blob: Blob) -> Vector3:
	return Vector3(float(blob.x), float(blob.y), float(blob.z))


static func _life(feature: Feature, records: Array[Blob]) -> void:
	feature.records = records
	var least: int = 1 << 30
	var most: int = 0
	for blob: Blob in records:
		feature.ticks = maxi(feature.ticks, blob.delay + blob.life)
		least = mini(least, blob.delay)
		most = maxi(most, blob.delay)
	feature.wait = least
	feature.spread = most - least


## A row of still dots as one beam. Its muzzle end is the one far from a strike of the frame; with none, the end
## of the row the creator starts from (its first record in the pool's order).
static func _line(records: Array[Blob], type: int, strikes: Array[Feature]) -> Feature:
	if records.size() < 2:
		return null
	var ends: Array[Vector3] = _extremes(records)
	var start: Vector3 = ends[0]
	var stop: Vector3 = ends[1]
	var near: float = INF
	for strike: Feature in strikes:
		var to_stop: float = strike.origin.distance_to(stop)
		var to_start: float = strike.origin.distance_to(start)
		if minf(to_stop, to_start) < STRIKE_REACH and minf(to_stop, to_start) < near:
			near = minf(to_stop, to_start)
			if to_start < to_stop:
				start = ends[1]
				stop = ends[0]
			else:
				start = ends[0]
				stop = ends[1]
	if near == INF and _at(records[0]).distance_to(stop) < _at(records[0]).distance_to(start):
		start = ends[1]
		stop = ends[0]
	if start.distance_to(stop) < 1.0:
		return null
	var feature: Feature = Feature.new()
	feature.type = type
	feature.origin = start
	feature.end = stop
	_life(feature, records)
	return feature


## `LaserBarrier`: three rows at three heights, each a beam.
static func _barrier(records: Array[Blob]) -> Array[Feature]:
	var out: Array[Feature] = []
	if records.is_empty():
		return out
	var heights: Array[int] = []
	for blob: Blob in records:
		if not heights.has(blob.z):
			heights.append(blob.z)
	heights.sort()
	for index: int in heights.size():
		var row: Array[Blob] = []
		for blob: Blob in records:
			if blob.z == heights[index]:
				row.append(blob)
		if row.size() < 2:
			continue
		var ends: Array[Vector3] = _extremes(row)
		if ends[0].distance_to(ends[1]) < 1.0:
			continue
		var feature: Feature = Feature.new()
		feature.type = BARRIER
		feature.origin = ends[0]
		feature.end = ends[1]
		feature.level = index
		feature.model = "A_LASERG"
		_life(feature, row)
		out.append(feature)
	return out


## `Laser` (weapon 14): six dots of kind 63 and a lead of kind 64, all flying a field a tick along one line, as
## many ticks as the whole flight. The bolt runs from the muzzle (the dot nearest behind) to where the lead lands.
static func _find_bolt(dots: Array[Blob], lead: Array[Blob]) -> Feature:
	if lead.is_empty():
		return null
	var head: Blob = lead[0]
	var step: Vector3 = Vector3(float(head.vx), float(head.vy), float(head.vz))
	if step.length() < 1.0:
		return null
	var way: Vector3 = step.normalized()
	var muzzle: Vector3 = _at(head)
	for blob: Blob in dots:
		if _at(blob).dot(way) < muzzle.dot(way):
			muzzle = _at(blob)
	var feature: Feature = Feature.new()
	feature.type = BOLT
	feature.origin = muzzle
	feature.end = _at(head) + step * float(head.life)
	feature.step = step
	feature.tile = Vector2i(head.rot_x, head.rot_y)
	var all: Array[Blob] = dots.duplicate()
	all.append_array(lead)
	_life(feature, all)
	return feature


## `Laser` (weapon 47): still dots, laid a few at a tick from the muzzle, and the last of them of kind 71.
static func _find_growing(dots: Array[Blob], tail: Array[Blob]) -> Feature:
	if dots.is_empty() or tail.is_empty():
		return null
	var first: Blob = dots[0]
	for blob: Blob in dots:
		if blob.delay < first.delay:
			first = blob
	var feature: Feature = Feature.new()
	feature.type = DOTS
	feature.origin = _at(first)
	feature.end = _at(tail[0])
	feature.tile = Vector2i(first.rot_x, first.rot_y)
	var all: Array[Blob] = dots.duplicate()
	all.append_array(tail)
	_life(feature, all)
	if feature.origin.distance_to(feature.end) < 1.0:
		return null
	return feature


## `PlasmaBeam` (weapon 43): three heads at one point flying on, and a trail of pairs of shards along the line.
static func _find_plasma_beam(heads: Array[Blob], trail: Array[Blob]) -> Feature:
	if heads.is_empty() or trail.size() < 2:
		return null
	var away: Vector3 = Vector3(float(heads[0].vx), float(heads[0].vy), float(heads[0].vz))
	if away.length() < 1.0:
		return null
	var way: Vector3 = away.normalized()
	var low: Vector3 = _at(trail[0])
	var high: Vector3 = low
	for blob: Blob in trail:
		if _at(blob).dot(way) < low.dot(way):
			low = _at(blob)
		if _at(blob).dot(way) > high.dot(way):
			high = _at(blob)
	if low.distance_to(high) < 1.0:
		return null
	var feature: Feature = Feature.new()
	feature.type = PLASMA_BEAM
	feature.origin = _at(heads[0]).lerp(low, 0.0)
	feature.end = high
	feature.step = away
	var all: Array[Blob] = heads.duplicate()
	all.append_array(trail)
	_life(feature, all)
	feature.model = "A_PLSMA1"
	return feature


# --- the layer ----------------------------------------------------------------------------------------

## Whether the part is on (off with `--xxi-off=fxset56`).
var enabled: bool = true
## How many of each type were played.
var played: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
## Model name -> its colour (`a == 0`: unreadable), read once from the cache's own pages; a suite may fill it.
## Set 6 (plasma and energy weapons) is PARKED (two rounds below the bar, supervisor 12-13): off unless `--xxi-fxset6`.
var plasma: bool = false
var primed: bool = false
var paint: Dictionary[String, Color] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The shards in flight and where they were drawn last, by record.
var _flying: Dictionary[int, Vector3] = {}


func _init() -> void:
	_rng.seed = SEED


func setup(off: PackedStringArray, args: PackedStringArray = PackedStringArray()) -> void:
	enabled = not off.has(OFF)
	plasma = args.has(PLASMA_ON_ARG)


## A frame's births, played, and the shards still in the air followed. `fx` is the layer; reads records only.
func observe(fx: Layer, fresh: Array[Blob], blobs: Array[Blob]) -> void:
	if not enabled:
		return
	if not primed:
		# The four pages' colours are read once, on the first frame, not on the frame of the first shot.
		primed = true
		# Set 6's pages (plasma, cannon, embers) only when set 6 is on (sprint 337: the parked set reads nothing).
		var pages: Array[String] = ["A_LASERG", "A_BLASER"]
		if plasma:
			pages.append_array(["A_PLSMA1", "A_BLIZ03", "A_FUNKE"])
		for model: String in pages:
			var _read: Color = colour_of(fx, model)
	if not fresh.is_empty():
		for feature: Feature in classify(fresh, Callable(fx, &"_model_name")):
			if not plasma and feature.type in [PLASMA_BEAM, CANNON, PLASMA_HIT, EMBERS]:
				continue
			play(fx, feature)
	_follow(fx, blobs)


## The colour a model's page is drawn with, lifted to what a glow wants, or `a == 0` when it cannot be read.
func colour_of(fx: Layer, model: String) -> Color:
	if paint.has(model):
		return paint[model]
	var out: Color = Color(0.0, 0.0, 0.0, 0.0)
	var host: Node = fx.get_parent() if fx != null else null
	while host != null and not host.has_method(&"prototype_page"):
		host = host.get_parent()
	if host != null:
		var page: Image = host.call(&"prototype_page", model + ".3DI")
		var read: Color = Layer._page_colour(page, model + ".3DI", "set 5 and 6 effects")
		if read.a > 0.0:
			out = Layer._lit(read, PAGE_LIFT)
	paint[model] = out
	return out


## The colour of a sprite tile of the effect atlas (the game's own `anim` sheet, read once), or `a == 0` when the
## sheet cannot be read.
func colour_of_tile(fx: Layer, tile: Vector2i) -> Color:
	var key: String = "tile%d,%d" % [tile.x, tile.y]
	if paint.has(key):
		return paint[key]
	var out: Color = Color(0.0, 0.0, 0.0, 0.0)
	var host: Node = fx.get_parent() if fx != null else null
	while host != null and not host.has_method(&"effect_atlas"):
		host = host.get_parent()
	if host != null:
		var atlas: Image = host.call(&"effect_atlas")
		if atlas != null:
			var grid: int = BlobSprites.GRID
			var tiles: PackedColorArray = EffectLights.tile_colours(atlas, atlas.get_width() / grid, grid)
			var read: Color = tiles[posmod(tile.x, grid) * grid + posmod(tile.y, grid)]
			if read.a > 0.0:
				out = Layer._lit(read, 1.25)
	paint[key] = out
	return out


## The hot end of a colour: most of the way to white.
static func hot(colour: Color, share: float = 0.7) -> Color:
	return Color(colour.r, colour.g, colour.b, 1.0).lerp(Color.WHITE, share)


func _leave_out(fx: Layer, records: Array[Blob]) -> void:
	for blob: Blob in records:
		var id: int = blob.get_instance_id()
		if blob.class_id == 0:
			fx._debris_hidden[id] = true
		else:
			fx._hidden[id] = true
			fx._halo_gain[id] = 0.0


func _put(fx: Layer, style: int, pos: Vector3, vel: Vector3, life: float, size: float, colour: Color,
		wait: float, gravity: float = 0.0) -> Layer.Particle:
	var p: Layer.Particle = fx._particle(P_BEAM, pos, vel, life, size, colour, gravity, wait)
	if p != null:
		p.spin = float(style)
	return p


func play(fx: Layer, feature: Feature) -> void:
	var type: int = feature.type
	var body: Color = Color(0.0, 0.0, 0.0, 0.0)
	if type != STRIKE:
		body = colour_of_tile(fx, feature.tile) if feature.tile.x >= 0 else colour_of(fx, feature.model)
		if body.a <= 0.0:
			fx._refuse("set56", "the colour it takes from the game's own page could not be read")
			return
	if type == BLUE:
		body = body.lerp(BLUE_GRADE, BLUE_SHARE)
	var origin: Vector3 = WorldSpace.to_godot_v(feature.origin)
	var end: Vector3 = WorldSpace.to_godot_v(feature.end)
	var wait: float = float(feature.wait) / TICKS_PER_SECOND
	var seconds: float = float(feature.ticks - feature.wait) / TICKS_PER_SECOND
	var cell: Vector3 = fx._ground(feature.end)
	var floor_y: float = cell.y if cell != Vector3.INF else end.y - 1.0
	fx._floor_now = floor_y
	match type:
		GREEN, BLUE, BARRIER, DOTS, BOLT:
			_leave_out(fx, feature.records)
			_beam(fx, feature, origin, end, body, wait, seconds, cell, floor_y)
		PLASMA_BEAM:
			_leave_out(fx, feature.records)
			_plasma_beam(fx, feature, origin, end, body, wait, seconds)
		CANNON:
			for blob: Blob in feature.records:
				fx._debris_hidden[blob.get_instance_id()] = true
		PLASMA_HIT:
			_leave_out(fx, feature.records)
			_plasma_hit(fx, feature, end, body, cell, floor_y)
		EMBERS:
			_leave_out(fx, feature.records)
			_embers(fx, feature, body, cell, floor_y)
		STRIKE:
			_leave_out(fx, feature.records)
			_strike(fx, feature, end, cell, floor_y)
	played[type] += 1


## A beam: halo, body and core from the muzzle to the end for the records' life; at the muzzle a small flare, at the
## end a bigger one, a light and a scorch.
func _beam(fx: Layer, feature: Feature, origin: Vector3, end: Vector3, body: Color, wait: float, seconds: float,
		cell: Vector3, floor_y: float) -> void:
	var way: Vector3 = (end - origin)
	var reach: float = way.length()
	if reach < 0.05:
		return
	way = way / reach
	var vel: Vector3 = Vector3.ZERO
	var start: Vector3 = end
	if feature.type == BOLT:
		vel = WorldSpace.to_godot_v(feature.step) * TICKS_PER_SECOND
		start = origin + way * BOLT_HEAD
	elif feature.type == DOTS:
		# The dots are laid a few a tick: the beam grows from the muzzle to the end as they come.
		var growth: float = maxf(float(feature.spread) / TICKS_PER_SECOND, 0.05)
		vel = way * reach / growth
		start = origin
	var line: Layer.Particle = _put(fx, S_LINE, start, vel, seconds, 1.0, body, wait)
	if line != null:
		line.origin = origin
		line.dir = way
		line.cap = reach
		line.flight = 4.0 if feature.type == BOLT else reach
		line.speck = null
	_last_beam_end = feature.end
	_last_beam_colour = body
	_last_beam_until = fx._clock + wait + seconds + 0.1
	var level: Vector2 = LIGHT[feature.type]
	if feature.type == BARRIER:
		# The three rows of a barrier are one fence: its glare is one soft glow beside the line, no light of its own.
		var _w: Layer.Particle = _put(fx, S_FLARE, end, Vector3.ZERO, minf(seconds, 0.25), 0.1, body, wait)
		return
	var flare: float = 0.25 if feature.type == BOLT else 0.3
	var _muzzle: Layer.Particle = _put(fx, S_FLARE, origin, Vector3.ZERO, minf(seconds, 0.12), flare * 0.5, body,
		wait)
	var arrive: float = _flight(feature, reach)
	if feature.type == BOLT:
		# fxfix: up a little before the records end, so the strike flare is not gated out.
		arrive = minf(arrive, maxf(seconds - BOLT_FLARE_LEAD, 0.0))
	if seconds - arrive > 0.02:
		var _strike: Layer.Particle = _put(fx, S_FLARE, end, Vector3.ZERO, seconds - arrive, flare, body,
			wait + arrive)
	fx._pulse(end + Vector3.UP * 0.25, body, level.x, level.y, 0.2, wait + arrive, 1.0)
	if cell != Vector3.INF:
		fx._ground_light(end, floor_y, Vector3(level.y * 0.35, 0.35, 0.35), body, wait + arrive)
		if SCORCH[feature.type] > 0.0 and end.y - floor_y < 2.6:
			var width: float = SCORCH[feature.type]
			fx._add_mark(fx._new_mark(Vector3(end.x, floor_y, end.z), _rng.randf() * TAU, width, width,
				Color(0.05, 0.047, 0.044), Layer.M_BLAST, _rng.randf(), false, false), wait)


## The seconds a bolt takes to reach its end: the beam of a still row is there at once.
static func _flight(feature: Feature, reach: float) -> float:
	if feature.type == BOLT:
		var speed: float = WorldSpace.to_godot_v(feature.step).length() * TICKS_PER_SECOND
		# fxfix: the head is born BOLT_HEAD along the beam, so only the rest of the way is flown.
		return minf(maxf(reach - BOLT_HEAD, 0.0) / maxf(speed, 0.01),
			float(feature.ticks - feature.wait) / TICKS_PER_SECOND)
	if feature.type == DOTS:
		return float(feature.spread) / TICKS_PER_SECOND
	return 0.0


## Plasma beam: the same line, braided and cold, with a blue-white core.
func _plasma_beam(fx: Layer, feature: Feature, origin: Vector3, end: Vector3, body: Color, wait: float,
		seconds: float) -> void:
	var way: Vector3 = end - origin
	var reach: float = way.length()
	if reach < 0.05:
		return
	way = way / reach
	var cool: Color = body.lerp(COOL, 0.8) * 0.65
	var line: Layer.Particle = _put(fx, S_LINE, end, Vector3.ZERO, seconds, 1.0, cool, wait)
	if line != null:
		line.origin = origin
		line.dir = way
		line.cap = reach
		line.flight = reach
		line.spin = float(S_LINE) + 0.5
	var _m: Layer.Particle = _put(fx, S_FLARE, origin, Vector3.ZERO, minf(seconds, 0.2), 0.3, cool, wait)
	var _e: Layer.Particle = _put(fx, S_FLARE, end, Vector3.ZERO, seconds, 0.3, cool, wait)
	fx._pulse(end + Vector3.UP * 0.25, cool, LIGHT[PLASMA_BEAM].x, LIGHT[PLASMA_BEAM].y, 0.25, wait, 1.0)


## Plasma burst (weapon 9's impact): a cold-white core, a ring running out on the deck, a dozen thin sparks, a light
## and a wide scorch.
func _plasma_hit(fx: Layer, feature: Feature, at: Vector3, body: Color, cell: Vector3, floor_y: float) -> void:
	var cool: Color = body.lerp(COOL, 0.7)
	var seconds: float = float(feature.ticks - feature.wait) / TICKS_PER_SECOND
	var centre: Vector3 = Vector3(at.x, floor_y, at.z) if cell != Vector3.INF else at
	var heart: Vector3 = centre + Vector3.UP * 0.55
	var _core: Layer.Particle = _put(fx, S_FLARE, heart, Vector3.ZERO, seconds, 0.5, cool, 0.0)
	if cell != Vector3.INF:
		var ring: Layer.Particle = _put(fx, S_RING, centre, Vector3.ZERO, seconds, 0.05, cool, 0.0)
		if ring != null:
			ring.cap = 2.4
	for i: int in 16:
		var way: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.1, 1.2),
			_rng.randf_range(-1.0, 1.0)).normalized()
		var _s: Layer.Particle = _put(fx, S_SPARK, heart, way * _rng.randf_range(2.0, 6.0),
			minf(_rng.randf_range(0.25, 0.7), seconds), _rng.randf_range(0.012, 0.022), cool,
			_rng.randf_range(0.0, 0.06), 7.0)
	var level: Vector2 = LIGHT[PLASMA_HIT]
	fx._pulse(heart, cool, level.x, level.y, 0.3, 0.0, 1.0)
	fx._pulse(centre + Vector3.UP * 0.3, body, level.x * 0.2, level.y * 0.5, 0.7, 0.2, 0.6)
	if cell != Vector3.INF:
		fx._ground_light(centre, floor_y, Vector3(level.y * 0.35, 0.5, 0.4), cool, 0.0)
		var width: float = SCORCH[PLASMA_HIT]
		fx._add_mark(fx._new_mark(centre, _rng.randf() * TAU, width, width, Color(0.045, 0.05, 0.06),
			Layer.M_BLAST, _rng.randf(), false, false))


## Plasma ball's impact (weapon 43): the forty embers rise and drift as the game throws them; each is a thin hot
## streak along its own flight for its own life, under one cold core and a light.
func _embers(fx: Layer, feature: Feature, body: Color, cell: Vector3, floor_y: float) -> void:
	var cool: Color = body.lerp(COOL, 0.65)
	var at: Vector3 = WorldSpace.to_godot_v(feature.origin)
	var centre: Vector3 = Vector3(at.x, floor_y, at.z) if cell != Vector3.INF else at
	var heart: Vector3 = centre + Vector3.UP * 0.4
	var seconds: float = float(feature.ticks) / TICKS_PER_SECOND
	var _core: Layer.Particle = _put(fx, S_FLARE, heart, Vector3.ZERO, minf(seconds, 0.5), 0.3, cool, 0.0)
	for blob: Blob in feature.records:
		var from: Vector3 = WorldSpace.to_godot(blob.x, blob.y, blob.z)
		var vel: Vector3 = WorldSpace.to_godot_v(Vector3(float(blob.vx), float(blob.vy), float(blob.vz))) \
			* TICKS_PER_SECOND
		from.y = maxf(from.y, centre.y + 0.2)
		var _e: Layer.Particle = _put(fx, S_EMBER, from, vel, float(blob.life) / TICKS_PER_SECOND * 0.55,
			_rng.randf_range(0.012, 0.024), cool, float(blob.delay) / TICKS_PER_SECOND, EMBER_GRAVITY)
	var level: Vector2 = LIGHT[EMBERS]
	fx._pulse(heart, cool, level.x, level.y, 0.35, 0.0, 1.0)
	if cell != Vector3.INF:
		fx._ground_light(centre, floor_y, Vector3(level.y * 0.35, 0.8, 0.35), cool, 0.0)
		var width: float = SCORCH[EMBERS]
		fx._add_mark(fx._new_mark(centre, _rng.randf() * TAU, width, width, Color(0.045, 0.05, 0.06),
			Layer.M_BLAST, _rng.randf(), false, false))


## A laser strike: a small hot flare, the fifty sparks each as a thin streak along its own flight, a light and a
## small scorch. Its colour is the beam's of the frame that ends on it (white-hot with its tint), else metal sparks.
func _strike(fx: Layer, feature: Feature, at: Vector3, cell: Vector3, floor_y: float) -> void:
	var tint: Color = Color(1.0, 0.82, 0.55)
	if fx._colours.fire.a > 0.0:
		tint = Layer._lit(fx._colours.fire, 1.4)
	else:
		fx._refuse("set56_fire", "the fire colour could not be read: laser strikes use the metal-spark tint")
	if _last_beam_end.distance_to(feature.origin) < STRIKE_REACH and fx._clock <= _last_beam_until:
		tint = _last_beam_colour
	var point: Vector3 = WorldSpace.to_godot_v(feature.origin)
	var seconds: float = float(feature.ticks) / TICKS_PER_SECOND
	var _flare: Layer.Particle = _put(fx, S_FLARE, point, Vector3.ZERO, minf(seconds, 0.3), 0.2, tint, 0.0)
	for blob: Blob in feature.records:
		if blob.class_id != 0:
			continue
		var vel: Vector3 = WorldSpace.to_godot_v(Vector3(float(blob.vx), float(blob.vy), float(blob.vz))) \
			* TICKS_PER_SECOND
		var _s: Layer.Particle = _put(fx, S_SPARK, point, vel, float(blob.life) / TICKS_PER_SECOND,
			_rng.randf_range(0.01, 0.018), tint, float(blob.delay) / TICKS_PER_SECOND, SPARK_GRAVITY)
	var level: Vector2 = LIGHT[STRIKE]
	fx._pulse(point, tint, level.x, level.y, 0.15, 0.0, 1.0)
	if cell != Vector3.INF and point.y - floor_y < 2.6:
		var width: float = SCORCH[STRIKE]
		fx._add_mark(fx._new_mark(Vector3(point.x, floor_y, point.z), _rng.randf() * TAU, width, width,
			Color(0.05, 0.047, 0.044), Layer.M_BLAST, _rng.randf(), false, false))


## Where the last beam of the frame ended (for the strike's colour).
var _last_beam_end: Vector3 = Vector3(INF, INF, INF)
var _last_beam_colour: Color = Color.WHITE
## fxfix: the clock until which that beam is alive (a strike of a later frame still takes its tint).
var _last_beam_until: float = -INF


## The shards of the plasma gun, each frame at the record's place: a hot core and a cold trail, the trail a
## particle left behind each time the record has moved.
func _follow(fx: Layer, blobs: Array[Blob]) -> void:
	var live: Dictionary[int, Vector3] = {}
	for blob: Blob in blobs:
		if blob.kind != CANNON_KIND or blob.class_id != 0:
			continue
		var id: int = blob.get_instance_id()
		if not fx._debris_hidden.has(id):
			continue
		var at: Vector3 = WorldSpace.to_godot(blob.x, blob.y, blob.z)
		live[id] = at
		var body: Color = colour_of(fx, "A_BLIZ03")
		if body.a <= 0.0:
			continue
		if _flying.has(id) and _flying[id].distance_to(at) < 0.01:
			continue
		var cool: Color = body.lerp(COOL, 0.7)
		var before: Vector3 = _flying.get(id, at)
		fx._floor_now = at.y - 1.0
		var comet: Layer.Particle = _put(fx, S_COMET, at, Vector3.ZERO, COMET_SECONDS, 1.0, cool, 0.0)
		if comet != null:
			comet.origin = before
			comet.dir = (at - before).normalized() if at.distance_to(before) > 0.001 else Vector3.UP
	_flying = live


# --- drawing ------------------------------------------------------------------------------------------

## A particle of the layer's own kind, `t` (0..1) through its life; `right`, `forward` the camera's, `grow`
## (`fxreach`) its size factor. One additive batch.
func draw(added: Layer.Batch, p: Layer.Particle, t: float, right: Vector3, forward: Vector3, grow: float) -> void:
	var style: int = int(p.spin)
	var up: Vector3 = right.cross(forward).normalized()
	var phase: float = p.spin - float(style)
	match style:
		S_LINE:
			_draw_line(added, p, t, forward, right, grow, phase > 0.25)
		S_SPARK:
			if p.pos.y < p.floor_y:
				return
			var speed: float = p.vel.length()
			var axis: Vector3 = p.vel / maxf(speed, 0.001)
			var across: Vector3 = axis.cross(forward)
			across = across.normalized() if across.length() > 0.001 else right
			var half: float = minf(maxf(speed * 0.006 * grow, p.size * 6.0), 0.3)
			var k: float = pow(1.0 - t, 1.2)
			var ramp: Color = hot(p.colour, 0.5).lerp(p.colour, minf(t * 1.6, 1.0))
			Layer._quad(added, p.pos, axis * half, across * p.size * grow, Color(ramp.r * k, ramp.g * k, ramp.b * k,
				1.0), Vector2(half / (p.size * grow), 0.0))
		S_FLARE:
			var k2: float = pow(1.0 - t, 1.6)
			var s: float = p.size * sqrt(grow) * (0.8 + 0.5 * t)
			var warm: Color = hot(p.colour, 0.65)
			Layer._quad(added, p.pos, right * s * 2.6, up * s * 2.6, Color(p.colour.r * k2 * 0.4,
				p.colour.g * k2 * 0.4, p.colour.b * k2 * 0.4, 1.0), Vector2(1.0, Layer.SHAPE_LIGHT))
			Layer._quad(added, p.pos, right * s * 0.55, up * s * 0.55, Color(warm.r * k2, warm.g * k2, warm.b * k2,
				1.0), Vector2(1.0, 0.0))
		S_EMBER:
			if p.pos.y < p.floor_y:
				return
			var flicker: float = 0.7 + 0.3 * sin(p.age * 38.0 + p.size * 900.0)
			var k3: float = pow(1.0 - t, 1.3) * flicker
			var ember: Color = hot(p.colour, 0.55).lerp(p.colour, t)
			Layer._quad(added, p.pos, right * p.size * grow * 1.8, up * p.size * grow * 1.8, Color(ember.r * k3,
				ember.g * k3, ember.b * k3, 1.0), Vector2(1.0, 0.0))
		S_RING:
			var radius: float = p.cap * (1.0 - pow(1.0 - t, 2.2))
			var k4: float = pow(1.0 - t, 1.4)
			var ring: Color = hot(p.colour, 0.4)
			var count: int = 28
			for i: int in count:
				var angle: float = TAU * float(i) / float(count)
				var around: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				var width: float = 0.07 * grow
				Layer._quad(added, p.pos + around * radius + Vector3.UP * 0.04, around * 0.12 + Vector3.ZERO,
					Vector3(-around.z, 0.0, around.x) * width, Color(ring.r * k4 * 0.6, ring.g * k4 * 0.6,
					ring.b * k4 * 0.6, 1.0), Vector2(1.0, 0.0))
		S_COMET:
			var back: float = minf(p.origin.distance_to(p.pos), 1.2)
			var k5: float = pow(1.0 - t, 1.5)
			var core: Color = hot(p.colour, 0.75)
			var width2: float = 0.075 * sqrt(grow)
			Layer._quad(added, p.pos, right * width2 * 1.6, up * width2 * 1.6, Color(p.colour.r * k5 * 0.5,
				p.colour.g * k5 * 0.5, p.colour.b * k5 * 0.5, 1.0), Vector2(1.0, Layer.SHAPE_LIGHT))
			Layer._quad(added, p.pos, right * width2 * 0.45, up * width2 * 0.45, Color(core.r * k5, core.g * k5,
				core.b * k5, 1.0), Vector2(1.0, 0.0))
			if back > 0.02:
				var across2: Vector3 = p.dir.cross(forward)
				across2 = across2.normalized() if across2.length() > 0.001 else right
				Layer._quad(added, (p.pos + p.origin) * 0.5, (p.pos - p.origin) * 0.5, across2 * width2 * 0.6,
					Color(p.colour.r * k5 * 0.6, p.colour.g * k5 * 0.6, p.colour.b * k5 * 0.6, 1.0),
					Vector2(back * 0.5 / (width2 * 0.6), 0.0))


## A beam from [member Particle.origin] along [member Particle.dir]: its head is where the particle is (clamped to
## the reach, [member Particle.cap]), its tail [member Particle.flight] metres behind it (all of it for a still
## beam). Halo, body and a white-hot core, each a pair of streaks facing opposite ways so the shader's hotter head
## cancels out along the length.
func _draw_line(added: Layer.Batch, p: Layer.Particle, t: float, forward: Vector3, right: Vector3, grow: float,
		braid: bool) -> void:
	var travelled: float = clampf((p.pos - p.origin).dot(p.dir), 0.0, p.cap)
	if p.vel.length() < 0.01:
		travelled = p.cap
	var length: float = minf(p.flight, travelled)
	if length < 0.04:
		return
	var head: Vector3 = p.origin + p.dir * travelled
	var tail: Vector3 = head - p.dir * length
	var mid: Vector3 = (head + tail) * 0.5
	var across: Vector3 = p.dir.cross(forward)
	across = across.normalized() if across.length() > 0.05 else right
	var fade: float = pow(1.0 - minf(t, 1.0), 0.8) * minf(0.4 + t * 40.0, 1.0)
	var shimmer: float = 1.0 + 0.1 * sin(p.age * 90.0 + p.size * 3.0)
	var wide: float = sqrt(grow)
	var half: Vector3 = p.dir * length * 0.5
	var body: Color = p.colour
	var core: Color = hot(body, 0.78)
	var widths: Array[float] = [HALO_WIDTH * wide * shimmer, BODY_WIDTH * wide, CORE_WIDTH * wide]
	var colours: Array[Color] = [body, body, core]
	var levels: Array[float] = [HALO_LEVEL, BODY_LEVEL, 1.0]
	for layer: int in 3:
		var width: float = widths[layer]
		var colour: Color = colours[layer]
		var level: float = levels[layer] * fade * 0.8
		var shade: Color = Color(colour.r * level, colour.g * level, colour.b * level, 1.0)
		var shape: Vector2 = Vector2(length * 0.5 / width, 0.0)
		Layer._quad(added, mid, half, across * width, shade, shape)
		Layer._quad(added, mid, -half, across * width, shade, shape)
	if braid:
		# Plasma: two strands winding round the core, a few quads a metre.
		var steps: int = clampi(int(length * 7.0), 4, 90)
		for strand: int in 2:
			for i: int in steps:
				var along: float = (float(i) + 0.5) / float(steps)
				var swing: float = sin(along * length * 9.0 - p.age * 26.0 + float(strand) * PI)
				var at: Vector3 = tail + p.dir * length * along + across * swing * 0.07 * wide
				var colour2: Color = body.lerp(core, 0.35)
				var level2: float = fade * 0.55
				Layer._quad(added, at, right * 0.034 * wide, right.cross(forward).normalized() * 0.034 * wide,
					Color(colour2.r * level2, colour2.g * level2, colour2.b * level2, 1.0), Vector2(1.0, 0.0))
