extends TestSuite

## Oracle boundary: specification-only. audio_1218, the XXI edition's audio pack ([code]game/audio/xxi_audio.gd[/code])
## and main's hooks into it. No sound is played (a suite's nodes are not in the tree): what is checked is when the layer
## may exist and what reaches the 1997 layer.
## * **The flags.** The six `--xxi-off=` names are known parts; `audio` leaves all out, a part leaves itself out.
## * **A missing or bad pack** is no layer: no manifest is not opened; a bad one is refused by name.
## * **The preset.** A closed reading gate drops the layer and gives the 1997 music back; XXI cues queued before it are
##   dropped, the 1997 cues beside them are kept.

const XxiAudio = preload("res://game/audio/xxi_audio.gd")
const PACK: String = "user://test_xxi_audio"
## The one clip every entry of the fixture names; only its presence is read at open.
const CLIP: String = "clip.ogg"


func run(h: TestHarness) -> void:
	h.begin("xxi_audio", TestHarness.ORACLE_SPEC)
	_flags(h)
	_pack(h)
	_preset(h)
	_retry_and_advance(h)
	_ui_routes(h)
	_shots(h)
	_music(h)
	_video(h)
	_intro(h)
	_remove_pack()


func _manifest() -> Dictionary:
	return {
		"schema": XxiAudio.SCHEMA,
		"music": {"contexts": {"frontend": {"tracks": []}}},
		"narration": {"01_intro": CLIP},
		"voice": {"marine": {"a": {}}},
		"sfx": {"marine_hurt": [CLIP]},
	}


func _write_pack(manifest: Dictionary) -> String:
	var _made: int = DirAccess.make_dir_recursive_absolute(PACK)
	for name: String in [XxiAudio.MANIFEST_NAME, CLIP]:
		var file: FileAccess = FileAccess.open(PACK.path_join(name), FileAccess.WRITE)
		if name == XxiAudio.MANIFEST_NAME:
			var _stored: bool = file.store_string(JSON.stringify(manifest))
		file.close()
	return PACK


func _remove_pack() -> void:
	for name: String in [XxiAudio.MANIFEST_NAME, CLIP]:
		var _file: int = DirAccess.remove_absolute(PACK.path_join(name))
	var _dir: int = DirAccess.remove_absolute(PACK)


## What [method XxiAudio.setup] says of *manifest* written as the pack.
func _refusal(manifest: Dictionary) -> String:
	var layer: XxiAudio = XxiAudio.new()
	var problem: String = layer.setup(_write_pack(manifest), PackedStringArray(), null)
	layer.free()
	return problem


func _flags(h: TestHarness) -> void:
	var parts: PackedStringArray = [XxiLighting.OFF_AUDIO_NARRATION, XxiLighting.OFF_AUDIO_MUSIC,
		XxiLighting.OFF_AUDIO_AMBIENT, XxiLighting.OFF_AUDIO_VOICE, XxiLighting.OFF_AUDIO_SFX]
	var read: PackedStringArray = XxiLighting.off_from_args(
		PackedStringArray(["--xxi-off=audio," + ",".join(parts)]))
	h.equal("flags.all_six_known", read.size(), 6)
	var master: PackedStringArray = [XxiLighting.OFF_AUDIO]
	for part: String in parts:
		h.check("flags.master_" + part, XxiAudio.part_off(master, part))
		h.check("flags.default_" + part, not XxiAudio.part_off(PackedStringArray(), part))
	var where: String = _write_pack(_manifest())
	h.check("flags.pack_opens", XxiAudio.can_open(where, PackedStringArray()))
	h.check("flags.audio_off_no_layer", not XxiAudio.can_open(where, master))
	var layer: XxiAudio = XxiAudio.new()
	h.equal("flags.setup", layer.setup(where, PackedStringArray([XxiLighting.OFF_AUDIO_NARRATION]), null), "")
	h.equal("flags.part_off_silent", layer.narration_path("01_intro"), "")
	h.check("flags.other_parts_on", layer.on(XxiLighting.OFF_AUDIO_MUSIC) and layer.on(XxiLighting.OFF_AUDIO_SFX))
	layer.free()


func _pack(h: TestHarness) -> void:
	h.check("pack.missing_not_opened", not XxiAudio.can_open("user://no_such_xxi_audio", PackedStringArray()))
	h.check("pack.no_folder_not_opened", not XxiAudio.can_open("", PackedStringArray()))
	h.equal("pack.good", _refusal(_manifest()), "")
	var other: Dictionary = _manifest()
	other["schema"] = "xxi.audio/2"
	h.equal("pack.schema_refused", _refusal(other), "schema is not " + XxiAudio.SCHEMA)
	var hole: Dictionary = _manifest()
	hole["sfx"] = {"marine_hurt": ["gone.ogg"]}
	h.equal("pack.missing_file_refused", _refusal(hole), "gone.ogg is missing")
	var mute: Dictionary = _manifest()
	mute["voice"] = {}
	h.equal("pack.no_marine_voice_refused", _refusal(mute), "voice.marine names no marine voice")


func _retry_and_advance(h: TestHarness) -> void:
	var document: Dictionary = _manifest()
	document["voice"] = {"marine": {"a": {"ready": [CLIP]}}, "ai": {"turn": [CLIP]}}
	var layer: XxiAudio = XxiAudio.new()
	h.equal("retry.setup", layer.setup(_write_pack(document), PackedStringArray(), null), "")
	layer.set_active(true)
	layer._refused[CLIP] = true
	for attempt: int in range(2):
		h.check("retry.marine%d" % attempt, not layer.marine_event("ready", 0))
		h.check("retry.ai%d" % attempt, not layer.computer_event("turn"))
		h.check("retry.sfx%d" % attempt, not layer.sfx("marine_hurt", 60000))
	h.check("retry.no_cooldown", layer._gate.is_empty())
	layer._tracks = PackedStringArray(["one", "two", "three"])
	layer._loops = false
	layer._then = "frontend"
	layer._on_music_finished()
	h.equal("music.once_second", layer._track, 1)
	layer._on_music_finished()
	h.equal("music.once_third", layer._track, 2)
	layer._on_music_finished()
	h.equal("music.once_then", layer._context, "frontend")
	layer._tracks = PackedStringArray(["one", "two"])
	layer._track = 1
	layer._loops = true
	layer._on_music_finished()
	h.equal("music.wrap", layer._track, 0)
	layer._loops = false
	layer._then = ""
	layer._on_music_finished()
	layer._on_music_finished()
	h.check("music.once_stop", layer._tracks.is_empty())
	layer.free()


func _preset(h: TestHarness) -> void:
	var layer: XxiAudio = XxiAudio.new()
	var _problem: String = layer.setup(_write_pack(_manifest()), PackedStringArray(), null)
	var queued: Dictionary = layer.hurt_cue(false, "Marine", false)
	h.check("preset.cue_is_xxi", XxiAudio.is_cue(queued))
	var cues: Array[Dictionary] = [queued, {"wave": "w.wav"}]
	var main: SliceMain = SliceMain.new()
	main._audio = AudioSystem.new()
	# No `--hd`: the reading gate is shut, so no layer is made whatever the preset.
	main.settings.graphics = GraphicsMode.ENHANCED
	main._xxi_audio_follow_graphics()
	h.check("preset.flags_off_no_layer", main._xxi_audio == null and not main._audio.xxi_replaces_music)
	# A layer that was playing, then ORIGINAL chosen.
	main._hd_dir = "user://test_xxi_hd"
	main._xxi_audio = layer
	main._audio.xxi_replaces_music = true
	main.settings.graphics = GraphicsMode.ORIGINAL
	main._xxi_audio_follow_graphics()
	h.check("preset.original_drops_layer", not layer.active and main._xa() == null)
	h.check("preset.original_returns_1997_music", not main._audio.xxi_replaces_music)
	h.equal("preset.queued_cue_dropped", main._xxi_route(cues), [{"wave": "w.wav"}])
	main._xxi_audio = null
	h.equal("preset.queued_cue_no_layer", main._xxi_route(cues), [{"wave": "w.wav"}])
	main._audio.free()
	main.free()
	layer.free()


class UiCapture extends AudioSystem:
	var received: Array[Dictionary] = []

	func play_cue(cue: Dictionary, _tag: String = "") -> int:
		received.append(cue)
		return 0


func _ui_routes(h: TestHarness) -> void:
	var main: SliceMain = SliceMain.new()
	var audio: UiCapture = UiCapture.new()
	audio.xxi_ui = main._xxi_ui_sound
	var cue: Dictionary = BriefingText.blip_cue("test")
	audio.play_ui_cue(cue)
	h.equal("ui.no_layer", audio.received, [cue])
	var layer: XxiAudio = XxiAudio.new()
	var document: Dictionary = _manifest()
	var routes: Dictionary = {"click_1.wav": "ui_hover_blip", "click_2.wav": "ui_click_primary",
		"click_3.wav": "ui_scroll_tick", "click_4.wav": "ui_click_secondary",
		"textbeep.wav": "ui_scroll_tick", "progress.wav": "ui_scroll_tick"}
	var effects: Dictionary = {}
	for key: String in routes.values():
		effects[key] = [CLIP]
	document["sfx"] = effects
	h.equal("ui.setup", layer.setup(_write_pack(document), PackedStringArray(), null), "")
	main._xxi_audio = layer
	# Simulate cooldown for just the expected key. No audio device or valid stream required.
	for wave: String in routes:
		layer._gate.clear()
		layer._gate["sfx_" + DictRead.as_string(routes[wave])] = Time.get_ticks_msec() + 60000
		audio.play_ui_cue({"wave": wave})
		h.equal("ui.claimed." + wave, audio.received.size(), 1)
	h.check("ui.unrelated", not main._xxi_ui_sound("door.wav"))
	layer._off = PackedStringArray(["audiosfx"])
	audio.play_ui_cue(cue)
	layer._off.clear()
	layer.set_active(false)
	audio.play_ui_cue(cue)
	h.equal("ui.off.original", audio.received, [cue, cue, cue])
	audio.free()
	main.free()
	layer.free()


class CaptureAudio extends AudioSystem:
	var received: Array[Dictionary] = []
	var programs: Array[String] = []

	func play_cues(cues: Array[Dictionary], _tag: String = "") -> PackedInt32Array:
		received = cues
		return PackedInt32Array([7])

	func start_program(program: String, family: String = AudioTables.FAMILY_ARACK) -> int:
		_music_source = AudioSystem.program_source(program, family)
		programs.append(_music_source)
		return 1


class TestMain extends SliceMain:
	var gate_open: bool = true

	func _xxi_reading() -> bool:
		return gate_open


class TestVideo extends "res://game/sequence/xxi_video_sequence.gd":
	func _start_narration(stem: String) -> bool:
		return narration_files.has(stem)


func _shots(h: TestHarness) -> void:
	var main: SliceMain = SliceMain.new()
	main.world = TestFixtures.tiny_world()
	var layer: XxiAudio = XxiAudio.new()
	var document: Dictionary = _manifest()
	document["voice"] = {"marine": {"a": {"fire": [CLIP], "kill": [CLIP], "move": [CLIP],
		"down": [CLIP], "ambush": [CLIP], "hit": [CLIP]}, "b": {}}}
	var _ok: String = layer.setup(_write_pack(document), PackedStringArray(), null)
	main._xxi_audio = layer
	var audio: CaptureAudio = CaptureAudio.new()
	main._audio = audio
	var muzzle: Array[Dictionary] = []
	var impact: Array[Dictionary] = []
	var alien: Dictionary = {"marker": Combat.MARKER_KILLED, "species": AudioEvents.SPECIES_ALIEN}
	var hit: Dictionary = {"marker": Combat.MARKER_HIT, "species": AudioEvents.SPECIES_HUMAN, "slot": 0}
	var down: Dictionary = hit.duplicate()
	down["marker"] = Combat.MARKER_KILLED
	main._xxi_shot_lines(layer, 0, false, [alien, alien], muzzle, impact)
	h.equal("shot.fire", muzzle, [layer.marine_cue("fire", 0)])
	h.equal("shot.one_kill", impact, [layer.marine_cue("kill", 0)])
	muzzle.clear()
	impact.clear()
	main._xxi_shot_lines(layer, -1, false, [hit, alien], muzzle, impact)
	h.check("blast.no_shooter", muzzle.is_empty() and impact == [layer.marine_cue("hit", 0)])
	impact.clear()
	main._xxi_shot_lines(layer, -1, true, [hit, down], muzzle, impact)
	h.equal("shot.same_slot", impact, [layer.marine_cue("ambush", 0), layer.marine_cue("down", 0)])
	impact.clear()
	layer._off = PackedStringArray(["audiovoice"])
	main._xxi_shot_lines(layer, 0, true, [hit, alien, down], muzzle, impact)
	main._xxi_unit_event("move", 0)
	h.check("voice.off", muzzle.is_empty() and impact.is_empty() and layer._gate.is_empty()
		and not main._xxi_speak("attack", 0))
	var original: Dictionary = {"wave": "pain.wav"}
	var queued: Dictionary = main._xxi_shot_voice(layer, [hit], original)
	h.check("voice.off_keeps_sfx", XxiAudio.is_cue(queued))
	h.equal("shot.original_retained", queued.get("original"), original)
	layer._off = PackedStringArray(["audiosfx"])
	h.check("sfx.off", main._xxi_shot_voice(layer, [hit], original) == original)
	h.equal("sfx.off_keeps_original", main._xxi_route([queued]), [original])
	var bark: Dictionary = layer.marine_cue("fire", 0)
	h.check("sfx.off_keeps_voice", XxiAudio.is_cue(bark))
	layer.set_active(false)
	var host: SliceMain.MainShotHost = SliceMain.MainShotHost.new(main)
	var cues: Array[Dictionary] = [bark, queued, {"wave": "gun.wav"}]
	h.equal("shot.slots", host.play_cues_slots(cues), PackedInt32Array([7]))
	h.equal("shot.closed_gate", audio.received, [original, {"wave": "gun.wav"}])
	audio.received = []
	host.play_cues(cues)
	h.equal("shot.plain", audio.received, [original, {"wave": "gun.wav"}])
	main.free()
	audio.free()
	layer.free()


func _music(h: TestHarness) -> void:
	var main: TestMain = TestMain.new()
	var audio: CaptureAudio = CaptureAudio.new()
	main._audio = audio
	main._cache_dir = PACK
	var layer: XxiAudio = XxiAudio.new()
	var _ok: String = layer.setup(_write_pack(_manifest()), PackedStringArray(["audioamb"]), main.settings)
	main._xxi_audio = layer
	var _linked: int = layer.music_changed.connect(main._xxi_music_changed)
	main._xxi_audio_sync()
	h.check("music.no_speculative_mute", not audio.xxi_replaces_music)
	audio.xxi_replaces_music = true
	layer.set_context("frontend")
	h.check("music.empty_playlist", not audio.xxi_replaces_music)
	var contexts: Dictionary = layer._contexts()
	contexts["mission"] = {"tracks": ["missing"]}
	contexts["win"] = {"tracks": ["unreadable"]}
	contexts["loss"] = {"tracks": []}
	DictRead.as_dict(layer._manifest["music"])["files"] = {"unreadable": CLIP}
	layer._refused[CLIP] = true
	for key: String in ["mission", "win"]:
		audio.xxi_replaces_music = true
		layer.set_context(key)
		h.check("music.fallback_" + key, not audio.xxi_replaces_music)
	layer.stop_music()
	main._play_frontend_program("menu")
	main._play_map_music()
	h.check("music.empty_requests", layer._context.is_empty() and audio.programs.is_empty())
	main._frontend = {"cd_programs": {"debriefing": "8"}}
	main._play_frontend_program("debriefing", GameControl.RESULT_DEFEAT)
	h.equal("music.loss", layer._context, "loss")
	layer.set_context("frontend")
	main._play_frontend_program("debriefing", GameControl.RESULT_DEFEAT)
	h.check("music.no_stinger_replay", layer._context == "frontend" and audio.programs.size() == 1)
	main.gate_open = false
	main._xxi_audio_follow_graphics()
	main.gate_open = true
	main._xxi_audio_follow_graphics()
	h.equal("music.debrief_restore", layer._context, "loss")
	main._backdrop_music = "8"
	main._play_map_music()
	h.equal("music.map_already_playing", layer._context, "loss")
	main._xxi_bed_mission = "_C_141"
	main._xxi_world_set = "A00"
	main._xxi_request_bed("mission")
	main.gate_open = false
	main._xxi_audio_follow_graphics()
	var _track: int = audio.start_program("10", AudioTables.FAMILY_TRACK)
	main.gate_open = true
	main._xxi_audio_follow_graphics()
	h.check("music.dialogue", layer._context == "mission" and layer._mission == "_C_141")
	main._xxi_request_bed("")
	layer._on_music_finished()
	h.check("music.static_extro", layer._context.is_empty() and layer._tracks.is_empty()
		and not layer._ambient.playing and not audio.xxi_replaces_music)
	main.free()
	audio.free()
	layer.free()


class RefusedPart extends "res://game/sequence/xxi_video_sequence.gd":
	var installed: int = -1

	func _play_part(_index: int) -> bool:
		return false

	func _install_part(index: int) -> bool:
		installed = index
		return true


func _intro(h: TestHarness) -> void:
	var video: RefusedPart = RefusedPart.new()
	video.active = true
	video.running = true
	video._paths_by_part = PackedStringArray(["test.ogv"])
	video._stems_by_part = PackedStringArray(["01_intro"])
	video._video = VideoStreamPlayer.new()
	video.add_child(video._video)
	video._in_intro = true
	video.narration_files["01_intro"] = CLIP
	video.narration_db = -18.0
	h.check("intro.live_fx", is_equal_approx(video._video.volume_db, -18.0))
	video.drop_narration()
	video.narration_db = -3.0
	h.check("intro.stays_muted", is_equal_approx(video._video.volume_db, -80.0))
	# The idle player models the end of the intro. Part zero refuses video.
	h.check("intro.fallback", video.update(0.0) and video.installed == 0
		and video.running and not video.video_playing() and not video._in_intro)
	video.free()


func _video(h: TestHarness) -> void:
	var main: SliceMain = SliceMain.new()
	var audio: CaptureAudio = CaptureAudio.new()
	main._audio = audio
	main._cache_dir = PACK
	var video: TestVideo = TestVideo.new()
	main.add_child(video)
	main._sequence = video
	video._parts = [{"cd_program": "10"}, {"cd_program": "11"}]
	video.part = 0
	video._paths_by_part = PackedStringArray(["test.ogv"])
	video._video = VideoStreamPlayer.new()
	video.add_child(video._video)
	var _linked: int = video.cd_program.connect(main._on_sequence_program)
	h.check("video.snapshot_off", not video.view().has("narration"))
	video.narration_files["a"] = CLIP
	video.resume_cd = true
	video._part_audio("a")
	h.check("video.deferred", video.deferred_program == "10" and audio.programs.is_empty())
	video._voice = AudioStreamPlayer.new()
	video.add_child(video._voice)
	var layer: XxiAudio = XxiAudio.new()
	layer.settings = main.settings
	main._xxi_audio = layer
	main.settings.fx_volume = -1500
	main.apply_audio_options()
	h.check("video.live_volume", is_equal_approx(video._voice.volume_db, layer.narration_db()))
	video.drop_narration()
	h.check("video.finished_no_restart", audio.programs.is_empty() and not video.view().has("narration"))
	video.part = 1
	video._part_audio("b")
	video.drop_narration()
	h.check("video.next_part_once", audio.programs.size() == 1 and video.deferred_program.is_empty())
	video.part = 0
	video.narration_files["a"] = CLIP
	video._part_audio("a")
	main._drop_sequence()
	h.equal("video.original_music_after_skip", audio.programs, [
		AudioSystem.program_source("11", AudioTables.FAMILY_TRACK),
		AudioSystem.program_source("10", AudioTables.FAMILY_TRACK)])
	main.free()
	layer.free()
	audio.free()
