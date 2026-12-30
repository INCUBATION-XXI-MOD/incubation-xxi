extends Node

## XXI only (audio_1218): the English audio pack of the XXI edition -- cutscene narration, the five music tracks, the
## ambient loops, the marines' and the tactical computer's voices and a few replacement effects -- played beside the
## 1997 sound layer, never through it. Preloaded, it has no `class_name`.
##
## **Presentation only and fire-and-forget.** Every call answers at once; no game rule, no random number of the
## world, no timing of the simulation reads anything here. The own random generator is seeded from the clock, as
## [SpeechPlayer]'s is, so the canonical hash cannot move (docs/22 section 3.2). Its streams are opened from
## `res://`-external ogg files the way [AudioSystem] opens the music, one [AudioStreamPlayer] per voice of the mix:
## the 1997 layer's twenty slots are not touched, so its drop-on-full behaviour is the one the original has.
##
## **One switch each.** `--xxi-off=audio` leaves the whole pack out; `audionarr`, `audiomusic`, `audioamb`,
## `audiovoice` and `audiosfx` leave one part out (listed in [constant XxiLighting.OFF_PARTS]), so the gate can bisect
## a part. A pack that is absent, of another schema or names a file it does not hold is refused by name on stderr
## and the game is exactly as before.
##
## **Levels** follow the options record as the original's channels do ([AudioSystem]): narration, ambience and the
## effects ride FX, the marines' and the computer's lines ride speech, the music rides music; the pack's own trims
## (`levels_db` in the manifest) only balance the clips against each other.

## Only a successfully started track may suppress Arack. Later tracks can fail too.
signal music_changed(playing: bool)

const FOLDER: String = "../../XXI_Century_Mod_Build/xxi_runtime/live/xxi_audio"
const MANIFEST_NAME: String = "manifest.json"
const SCHEMA: String = "xxi.audio/1"
## `AudioStreamPlayer`s for the effects. Six is the most a firefight raises at one frame (shot, impact, voice, two
## clicks, a turn chime); a seventh is dropped, as the 1997 pool drops on full.
const SFX_PLAYERS: int = 6
const SILENT_DB: float = -80.0
## fix_dzwiek: ceiling of the limiter this layer puts on the master bus while it is active. The 1997 waves reach full
## scale on their own and their sums clip. Below -1 dB to leave room for a lossy encoder's overshoot.
const CEILING_DB: float = -2.5
## fix_dzwiek: trim per music file so that the mission tracks are equally loud (all to about -13 LUFS before the
## options and pack trims; the newer m3-m8 files are about 3 dB hotter than the two older beds). The files stay.
const TRACK_DB: Dictionary[String, float] = {"music_m3_cold_corridors": -3.3, "music_m4_hive": -2.7,
	"music_m5_foundry": -3.3, "music_m6_storm": -3.4, "music_m7_reactor": -3.5, "music_m8_last_stand": -3.1}
## A cue dictionary carries this key, so [method is_cue] tells it from a 1997 cue (`wave`, `volume_id`).
const CUE_KEY: String = "xxi"
## Marine voice events that win over a line still being spoken (a lower one is dropped, a higher one cuts it): the
## original's one-voice rule (`0x0047B6F2`) with a rank, so a "Marine down!" is never lost to a "Moving".
const PRIORITY: Dictionary[String, int] = {"down": 5, "hit": 4, "wound": 4, "kill": 3, "ambush": 3, "fire": 2,
	"ready": 2, "move": 1, "grit": 0}

## The settings object whose volumes the clips follow.
var settings: GameSettings = null
## False while the layer is set aside (the 1997 look); every call then does nothing.
var active: bool = true

var _dir: String = ""
var _manifest: Dictionary = {}
var _off: PackedStringArray = PackedStringArray()
var _streams: Dictionary[String, AudioStream] = {}
var _refused: Dictionary[String, bool] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Cooldown key -> the tick (ms) it may sound again.
var _gate: Dictionary[String, int] = {}
## Pool key -> the index last played, so the same clip does not come twice running.
var _last: Dictionary[String, int] = {}

var _music: AudioStreamPlayer = null
var _ambient: AudioStreamPlayer = null
var _marine: AudioStreamPlayer = null
var _computer: AudioStreamPlayer = null
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0
var _marine_rank: int = -1

var _context: String = ""
var _tracks: PackedStringArray = PackedStringArray()
var _track: int = 0
var _loops: bool = true
var _then: String = ""
var _world_set: String = ""
var _mission: String = ""
## The mission whose music was last started: another one starts its own track even over a playing list.
var _music_mission: String = ""
var _ambient_file: String = ""
var _muted: bool = false
## The master bus limiter while this layer holds one there, else null.
var _limiter: AudioEffectHardLimiter = null
## What the part checks counted, for a run log and for the tests.
var played: Dictionary[String, int] = {}


## The absolute folder the pack is read from.
static func folder() -> String:
	return ProjectSettings.globalize_path("res://").path_join(FOLDER).simplify_path()


## Whether `--xxi-off=` (already parsed by [method XxiLighting.off_from_args]) leaves *part* out; `audio` leaves all.
static func part_off(off: PackedStringArray, part: String) -> bool:
	return off.has(XxiLighting.OFF_AUDIO) or off.has(part)


## Whether a pack is to be looked for at all: `audio` is not off and the folder holds a manifest.
static func can_open(where: String, off: PackedStringArray) -> bool:
	return not off.has(XxiLighting.OFF_AUDIO) and not where.is_empty() \
		and FileAccess.file_exists(where.path_join(MANIFEST_NAME))


## Read the pack in *where* and take up the players. `""` when it stands; else why it is refused, by name (the caller
## names it on stderr and frees this node, and the game plays the 1997 sound alone).
func setup(where: String, off: PackedStringArray, game_settings: GameSettings) -> String:
	_dir = where
	_off = off
	settings = game_settings
	_manifest = CacheLoader.read_json(where.path_join(MANIFEST_NAME))
	if DictRead.as_string(_manifest.get("schema", "")) != SCHEMA:
		return "schema is not %s" % SCHEMA
	for rel: String in _all_files():
		if not FileAccess.file_exists(where.path_join(rel)):
			return "%s is missing" % rel
	if _contexts().is_empty() or DictRead.as_dict(_manifest.get("narration", {})).is_empty():
		return "no music contexts or no narration"
	# A marine's archetype is his slot modulo their number ([method _archetype]).
	if DictRead.as_dict(DictRead.as_dict(_manifest.get("voice", {})).get("marine", {})).is_empty():
		return "voice.marine names no marine voice"
	_rng.randomize()
	_music = _player("music")
	var _joined: int = _music.finished.connect(_on_music_finished)
	_ambient = _player("ambient")
	_marine = _player("marine")
	_computer = _player("computer")
	for index: int in range(SFX_PLAYERS):
		_sfx.append(_player("sfx_%d" % index))
	return ""


func _player(player_name: String) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = player_name
	add_child(player)
	return player


## Every file the manifest names, for the one check at open.
func _all_files() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for rel: Variant in DictRead.as_dict(_manifest.get("narration", {})).values():
		out.append(DictRead.as_string(rel))
	for rel: Variant in DictRead.as_dict(DictRead.as_dict(_manifest.get("music", {})).get("files", {})).values():
		out.append(DictRead.as_string(rel))
	for rel: Variant in DictRead.as_dict(DictRead.as_dict(_manifest.get("ambient", {})).get("files", {})).values():
		out.append(DictRead.as_string(rel))
	var marine: Dictionary = DictRead.as_dict(DictRead.as_dict(_manifest.get("voice", {})).get("marine", {}))
	for archetype: Variant in marine.values():
		for pool: Variant in DictRead.as_dict(archetype).values():
			for rel: Variant in DictRead.as_array(pool):
				out.append(DictRead.as_string(rel))
	for pool: Variant in DictRead.as_dict(DictRead.as_dict(_manifest.get("voice", {})).get("ai", {})).values():
		for rel: Variant in DictRead.as_array(pool):
			out.append(DictRead.as_string(rel))
	for pool: Variant in DictRead.as_dict(_manifest.get("sfx", {})).values():
		for rel: Variant in DictRead.as_array(pool):
			out.append(DictRead.as_string(rel))
	return out


func _contexts() -> Dictionary:
	return DictRead.as_dict(DictRead.as_dict(_manifest.get("music", {})).get("contexts", {}))


## Whether *part* is playing: the layer is active and neither `audio` nor the part is off.
func on(part: String) -> bool:
	return active and not part_off(_off, part)


func release() -> void:
	for child: Node in get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null:
			player.stop()
			player.stream = null
	_streams.clear()


func _enter_tree() -> void:
	_limit(active)


func _exit_tree() -> void:
	release()
	_limit(false)


## Put the limiter on the master bus (`true`) or take exactly that one off; a game without this layer has none.
func _limit(value: bool) -> void:
	if value == (_limiter != null):
		return
	if value:
		_limiter = AudioEffectHardLimiter.new()
		_limiter.ceiling_db = CEILING_DB
		AudioServer.add_bus_effect(0, _limiter)
		return
	for index: int in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, index) == _limiter:
			AudioServer.remove_bus_effect(0, index)
	_limiter = null


## The layer is set aside (`false`) or taken up again; set aside, everything it plays stops.
func set_active(value: bool) -> void:
	if value == active:
		return
	active = value
	_muted = false
	_limit(active and is_inside_tree())
	if not active:
		stop_all()
		_context = ""
		music_changed.emit(false)


func stop_all() -> void:
	for child: Node in get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null:
			player.stop()
	_marine_rank = -1


# --- levels ----------------------------------------------------------------

## Volume of one channel in dB: the options record's value (`fx`, `speech`, `music`) plus the pack's trim.
func level_db(channel: String, trim: String) -> float:
	var base: int = 0
	if settings != null:
		match channel:
			"fx":
				base = settings.fx_volume
			"speech":
				base = settings.speech_volume
			"music":
				base = settings.music_volume
	return AudioTables.volume_db(base) \
		+ DictRead.as_float(DictRead.as_dict(_manifest.get("levels_db", {})).get(trim, 0.0))


## The options changed: the loops that are sounding follow.
func refresh_levels() -> void:
	if _music != null and _music.playing:
		_music.volume_db = music_db()
	if _ambient != null and _ambient.playing:
		_ambient.volume_db = level_db("fx", "ambient")
	if _marine != null and _marine.playing:
		_marine.volume_db = level_db("speech", "marine")
	if _computer != null and _computer.playing:
		_computer.volume_db = level_db("speech", "ai")
	for player: AudioStreamPlayer in _sfx:
		if player.playing:
			player.volume_db = level_db("fx", "sfx")


## The music channel's level for the track the list stands on.
func music_db() -> float:
	var track: String = "" if _tracks.is_empty() else _tracks[_track]
	return level_db("music", "music") + TRACK_DB.get(track, 0.0)


# --- streams ---------------------------------------------------------------

func _stream(rel: String, loop: bool) -> AudioStream:
	if _refused.has(rel):
		return null
	var key: String = rel + ("|loop" if loop else "")
	var cached: Variant = _streams.get(key)
	var stream: AudioStreamOggVorbis = null
	if cached is AudioStreamOggVorbis:
		stream = cached
	if stream == null:
		stream = AudioStreamOggVorbis.load_from_file(_dir.path_join(rel))
		if stream == null:
			_refused[rel] = true
			push_warning("xxi audio: %s did not open" % rel)
			return null
		stream.loop = loop
		_streams[key] = stream
	return stream


## One of *pool*'s files, never the one played last from the same *key*; "" for an empty pool.
func _pick(key: String, pool: Array) -> String:
	if pool.is_empty():
		return ""
	var index: int = _rng.randi_range(0, pool.size() - 1)
	if pool.size() > 1 and index == _last.get(key, -1):
		index = (index + 1) % pool.size()
	_last[key] = index
	return DictRead.as_string(pool[index])


## Only arm the cooldown once the chosen stream has loaded.
func _allow(key: String, chance: float = 1.0) -> bool:
	var now: int = Time.get_ticks_msec()
	if now < _gate.get(key, 0):
		return false
	if chance < 1.0 and _rng.randf() > chance:
		return false
	return true


func _count(key: String) -> void:
	played[key] = DictRead.as_int(played.get(key, 0)) + 1


# --- A. narration ----------------------------------------------------------

## The narration file of the cutscene part *stem* (`01_intro` ...), absolute, or "" (off or none).
func narration_path(stem: String) -> String:
	if not on(XxiLighting.OFF_AUDIO_NARRATION):
		return ""
	var rel: String = DictRead.as_string(DictRead.as_dict(_manifest.get("narration", {})).get(stem, ""))
	return "" if rel.is_empty() else _dir.path_join(rel)


func narration_db() -> float:
	return level_db("fx", "narration")


## A cutscene is on screen (`true`) or gone: the music and the ambience stand still beneath it, as the 1997 music
## gave way to the cutscene's own track.
func hold_beds(value: bool) -> void:
	if value == _muted:
		return
	_muted = value
	if _music != null:
		_music.stream_paused = value
	if _ambient != null:
		_ambient.stream_paused = value


# --- B. music --------------------------------------------------------------

## The music of *name* (`frontend`, `mission`, `win`, `loss`), unless it is already the one playing.
func set_context(name: String) -> void:
	if not active:
		return
	var contexts: Dictionary = _contexts()
	if not contexts.has(name):
		stop_music()
		push_warning("xxi audio: no music context '%s'" % name)
		return
	if name == _context and _music.playing and (name != "mission" or _mission == _music_mission):
		_apply_ambient()
		return
	_context = name
	var context: Dictionary = DictRead.as_dict(contexts[name])
	_tracks = DictRead.to_strings(context.get("tracks", []))
	_loops = DictRead.as_bool(context.get("loop", true))
	_then = DictRead.as_string(context.get("then", ""))
	_track = 0
	if name == "mission":
		_track = start_track(_mission, _tracks.size())
		_music_mission = _mission
	_play_track()
	_apply_ambient()


## The list entry a mission opens with: fixed by its place among the missions, no random draw. Neighbours are
## consecutive places, so they differ with any list of two or more.
static func start_track(mission: String, count: int) -> int:
	if count < 2:
		return 0
	var place: int = mission.to_int()
	# The numbers have gaps (134-139, _S_006, _S_010-069); close them, the _S_ missions after the 74 _C_ ones.
	if mission.begins_with("_C_"):
		place -= 100 if place < 140 else 106
	elif mission.begins_with("_S_"):
		place += 70 if place < 6 else (69 if place < 70 else 9)
	return posmod(place, count)


func replacing_music() -> bool:
	return on(XxiLighting.OFF_AUDIO_MUSIC) and _music != null and _music.playing


func _play_track() -> void:
	_music.stop()
	if not on(XxiLighting.OFF_AUDIO_MUSIC) or _tracks.is_empty():
		music_changed.emit(false)
		return
	var files: Dictionary = DictRead.as_dict(DictRead.as_dict(_manifest.get("music", {})).get("files", {}))
	var rel: String = DictRead.as_string(files.get(_tracks[_track], ""))
	var stream: AudioStream = null if rel.is_empty() else _stream(rel, _tracks.size() == 1 and _loops)
	if stream == null:
		music_changed.emit(false)
		return
	_music.stream = stream
	_music.volume_db = music_db()
	_music.play()
	_music.stream_paused = _muted
	music_changed.emit(replacing_music())
	if _music.playing:
		_count("music")


func _on_music_finished() -> void:
	if not active or _tracks.is_empty():
		return
	if _track + 1 < _tracks.size() or (_loops and _tracks.size() > 1):
		_track = (_track + 1) % _tracks.size()
		_play_track()
	elif not _loops and not _then.is_empty():
		set_context(_then)
	else:
		stop_music()


func stop_music() -> void:
	_context = ""
	_tracks.clear()
	music_changed.emit(false)
	if _music != null:
		_music.stop()
	stop_ambient()


## The mission began: its music and its ambience (the world set and the mission's number pick the loop).
func enter_mission(mission: String, world_set: String) -> void:
	_mission = mission
	_world_set = world_set
	set_context("mission")


## A debriefing: the stinger of the outcome (`true` a win), then the front end's music.
func debrief(won: bool) -> void:
	set_context("win" if won else "loss")


# --- C. ambience -----------------------------------------------------------

func _apply_ambient() -> void:
	if _ambient == null:
		return
	var rel: String = ""
	var ambient: Dictionary = DictRead.as_dict(_manifest.get("ambient", {}))
	var files: Dictionary = DictRead.as_dict(ambient.get("files", {}))
	if on(XxiLighting.OFF_AUDIO_AMBIENT):
		if _context == "frontend":
			rel = DictRead.as_string(files.get(DictRead.as_string(ambient.get("frontend", "")), ""))
		elif _context == "mission":
			var pool: Array = DictRead.as_array(DictRead.as_dict(ambient.get("worlds", {})).get(_world_set, []))
			if not pool.is_empty():
				var digits: String = ""
				for letter: String in _mission:
					if letter >= "0" and letter <= "9":
						digits += letter
				rel = DictRead.as_string(files.get(DictRead.as_string(pool[digits.to_int() % pool.size()]), ""))
	if rel.is_empty():
		stop_ambient()
		return
	if rel == _ambient_file and _ambient.playing:
		return
	var stream: AudioStream = _stream(rel, true)
	if stream == null:
		stop_ambient()
		return
	_ambient_file = rel
	_ambient.stream = stream
	_ambient.volume_db = level_db("fx", "ambient")
	_ambient.play()
	_ambient.stream_paused = _muted
	_count("ambient")


func stop_ambient() -> void:
	_ambient_file = ""
	if _ambient != null:
		_ambient.stop()


# --- D. voices and effects -------------------------------------------------

## Whether the unit speaks with a marine's voice is the caller's: the layer takes the slot and keeps its archetype.
func _archetype(slot: int) -> String:
	var names: Array = DictRead.as_dict(DictRead.as_dict(_manifest.get("voice", {})).get("marine", {})).keys()
	names.sort()
	return DictRead.as_string(names[posmod(slot, names.size())])


func _marine_pool(slot: int, event: String) -> Array:
	return DictRead.as_array(DictRead.as_dict(DictRead.as_dict(DictRead.as_dict(DictRead.as_dict(
		_manifest.get("voice", {})).get("marine", {})).get(_archetype(slot), {}))).get(event, []))


func _voice_rule(event: String, field: String, fallback: float) -> float:
	return DictRead.as_float(DictRead.as_dict(DictRead.as_dict(_manifest.get("voice_events", {})).get(field, {}))
		.get(event, fallback))


## One marine line for *event* (`ready`, `move`, `fire`, `kill`, `hit`, and the banter `wound`, `down`, `grit`,
## `ambush`) from unit *slot*'s voice. False when the part is off or the event has no lines; true when the layer owns
## the event (even if the cooldown or the chance kept it quiet), so the caller leaves the 1997 line out.
func marine_event(event: String, slot: int) -> bool:
	if not on(XxiLighting.OFF_AUDIO_VOICE):
		return false
	var pool: Array = _marine_pool(slot, event)
	if pool.is_empty():
		return false
	var rank: int = PRIORITY.get(event, 0)
	if _marine.playing and rank < _marine_rank:
		return true
	if not _allow("voice_" + event, _voice_rule(event, "chance", 1.0)):
		return true
	var stream: AudioStream = _stream(_pick("m%d_%s" % [posmod(slot, 3), event], pool), false)
	if stream == null:
		# The clip is missing or unreadable (_stream warned once): the 1997 line plays instead of silence.
		return false
	_gate["voice_" + event] = Time.get_ticks_msec() + int(_voice_rule(event, "cooldown_ms", 2000.0))
	_marine.stream = stream
	_marine.volume_db = level_db("speech", "marine")
	_marine_rank = rank
	_marine.play()
	_count("voice_" + event)
	return true


## The tactical computer's line for *event* (`turn`).
func computer_event(event: String) -> bool:
	if not on(XxiLighting.OFF_AUDIO_VOICE):
		return false
	var pool: Array = DictRead.as_array(DictRead.as_dict(DictRead.as_dict(_manifest.get("voice", {})).get("ai", {})).get(event, []))
	if pool.is_empty() or not _allow("ai_" + event, _voice_rule(event, "chance", 1.0)):
		return false
	var stream: AudioStream = _stream(_pick("ai_" + event, pool), false)
	if stream == null:
		return false
	_gate["ai_" + event] = Time.get_ticks_msec() + int(_voice_rule(event, "cooldown_ms", 4000.0))
	_computer.stream = stream
	_computer.volume_db = level_db("speech", "ai")
	_computer.play()
	_count("ai_" + event)
	return true


## An interface effect by key (`ui_click_primary` ...). False when the part is off or the key unknown.
func sfx(key: String, gap_ms: int = 40) -> bool:
	if not on(XxiLighting.OFF_AUDIO_SFX):
		return false
	var pool: Array = DictRead.as_array(DictRead.as_dict(_manifest.get("sfx", {})).get(key, []))
	if pool.is_empty():
		return false
	if not _allow("sfx_" + key):
		return true
	var stream: AudioStream = _stream(_pick("sfx_" + key, pool), false)
	if stream == null:
		return false
	_gate["sfx_" + key] = Time.get_ticks_msec() + gap_ms
	# Repeated pointer crossings and word boundaries can fill every slot
	# before the first tick ends. Claim duplicates without replaying them.
	if key == "ui_hover_blip" or key == "ui_scroll_tick":
		for busy: AudioStreamPlayer in _sfx:
			if busy.playing and busy.stream == stream:
				return true
	var player: AudioStreamPlayer = null
	for step: int in _sfx.size():
		var slot: int = (_sfx_next + step) % _sfx.size()
		if not _sfx[slot].playing:
			player = _sfx[slot]
			_sfx_next = (slot + 1) % _sfx.size()
			break
	if player == null:
		# All players busy: drop the effect, never cut one still sounding (the layer still owns the event).
		return true
	player.stream = stream
	player.volume_db = level_db("fx", "sfx")
	player.play()
	_count("sfx")
	return true


## The mission screen's interface *action* ([constant AudioTables.INTERFACE_ORDER_MOVE] ...): true when this layer
## sounded (or deliberately skipped) the click in the 1997 click's place.
func ui_action(action: String) -> bool:
	var key: String = DictRead.as_string(DictRead.as_dict(_manifest.get("ui_actions", {})).get(action, ""))
	return not key.is_empty() and sfx(key)


## The player's turn is handed back: the chime and the computer's line.
func turn_start() -> void:
	var _chime: bool = sfx("ui_turn_start", 500)
	var _line: bool = computer_event("turn")


func turn_end() -> void:
	var _chime: bool = sfx("ui_turn_end", 500)


## The pain or death effect of a unit: an alien by its name (`Ray'Coo`), a marine, or a plain alien. Answers a cue (see
## [method play_cue]) or an empty dictionary when the layer has nothing for it.
func hurt_cue(alien: bool, unit_name: String, killed: bool) -> Dictionary:
	if not on(XxiLighting.OFF_AUDIO_SFX):
		return {}
	var what: String = "death" if killed else "hurt"
	var key: String = "marine_" + what
	if alien:
		key = "alien_" + what
		var folded: String = ""
		for letter: String in unit_name.to_lower():
			if letter >= "a" and letter <= "z":
				folded += letter
		var special: String = DictRead.as_string(DictRead.as_dict(_manifest.get("aliens", {})).get(folded, ""))
		if not special.is_empty():
			key = "%s_%s" % [special, what]
	if not DictRead.as_dict(_manifest.get("sfx", {})).has(key):
		return {}
	return {CUE_KEY: "sfx", "key": key, "gap": 150}


## A marine line as a cue, played later by [method play_cue] (a shot's muzzle or impact frame).
func marine_cue(event: String, slot: int) -> Dictionary:
	if not on(XxiLighting.OFF_AUDIO_VOICE) or _marine_pool(slot, event).is_empty():
		return {}
	return {CUE_KEY: "marine", "event": event, "slot": slot}


static func is_cue(cue: Dictionary) -> bool:
	return cue.has(CUE_KEY)


func play_cue(cue: Dictionary) -> bool:
	match DictRead.as_string(cue.get(CUE_KEY, "")):
		"marine":
			return marine_event(DictRead.as_string(cue["event"]), DictRead.as_int(cue["slot"]))
		"sfx":
			return sfx(DictRead.as_string(cue["key"]), DictRead.as_int(cue.get("gap", 40)))
	return false
