extends SequencePlayer

## XXI only (FB1217_26): a cutscene played from `.ogv` files in place of the 3D. Preloaded, it has no `class_name`.
##
## One file per part of the logical sequence, named after the part's directory ([constant FILES]). The videos are
## silent: each part's CD program is announced exactly as the 3D player announces it. Any file missing or refusing to
## play leaves the 3D sequence exactly as it was. The way out (any key or click) stays [SequenceScreen]'s.

const Surface = preload("res://game/screens/xxi_video.gd")

## audio_1218: a part's narration has begun, in place of the part's CD program (which is then not announced).
signal voice_over

## Part directory -> file name without `.ogv`.
const FILES: Dictionary[String, String] = {
	"Seq_1": "01_intro", "Seq_3": "02_seq3", "Seq_4": "03_seq4", "Seq_5": "04_seq5", "Extro": "05_extro",
	"Dialog_02": "06_dialog02", "Dialog_03": "07_dialog03", "Dialog_07": "08_dialog07", "Dialog_09": "09_dialog09",
	"Dialog_14": "10_dialog14", "Dialog_15": "11_dialog15", "Dialog_16": "12_dialog16",
}

## Where the files are, set before [method create].
var video_dir: String = ""
## audio_1218 (XXI audio layer): the narration of each part by its file stem (`01_intro`), absolute paths, and its
## level in dB. Empty (the layer or `audionarr` off, or no pack) leaves the video silent and the CD program announced
## as before. A part with a narration plays it from the video's first frame, **instead of** the part's CD program (the
## 1997 soundtrack carries 1997's voices, which the new picture does not show), and the last frame is held until the
## narration ends: the voice is longer than the clip.
var narration_files: Dictionary[String, String] = {}
var narration_db: float = 0.0:
	set(value):
		narration_db = value
		if _voice != null:
			_voice.volume_db = value
		if _in_intro and _video != null and not narration_files.is_empty():
			_video.volume_db = value
## With original music selected, defer only the current narrated part's Track until teardown.
var resume_cd: bool = false
var deferred_program: String = ""

## filmint_1220: the sound intro (20 s, picture plus its own sound) played before part 0 of `Seq_1`, XXI only. The key or
## click that ends the sequence ends it too. Set in [method create] when the file is there, dropped in [method start]
## when the narration layer is off (a silent 20 s intro would only delay the game).
const INTRO_FILE: String = "intro_sound.ogv"
var _intro_path: String = ""
var _in_intro: bool = false

var _paths_by_part: PackedStringArray = PackedStringArray()
var _stems_by_part: PackedStringArray = PackedStringArray()
var _voice: AudioStreamPlayer = null
var _layer: CanvasLayer = null
var _video: VideoStreamPlayer = null


func create(cache: String, document: Dictionary, id: int,
		viewport: Rect2, render_size: Vector2) -> bool:
	if not super.create(cache, document, id, viewport, render_size):
		return false
	_paths_by_part = PackedStringArray()
	_stems_by_part = PackedStringArray()
	for entry: Variant in _parts:
		var directory: String = DictRead.as_string(DictRead.as_dict(entry).get("directory", ""))
		var stem: String = FILES.get(directory, "")
		var path: String = video_dir.path_join(stem + ".ogv")
		if video_dir.is_empty() or not FILES.has(directory) or not FileAccess.file_exists(path):
			_paths_by_part = PackedStringArray()
			_stems_by_part = PackedStringArray()
			break
		_paths_by_part.append(path)
		_stems_by_part.append(stem)
	_intro_path = ""
	if not _paths_by_part.is_empty() and _stems_by_part[0] == "01_intro":
		var intro: String = video_dir.path_join(INTRO_FILE)
		if FileAccess.file_exists(intro):
			_intro_path = intro
	return true


func start() -> bool:
	if not active or running:
		return false
	if not _paths_by_part.is_empty():
		running = true
		if not narration_files.is_empty() and not _intro_path.is_empty() and _play_intro():
			return true
		return _start_part(0)
	return super.start()


## Only exhaustion ends the sequence. A refused file switches to 3D at that
## part, without replaying earlier parts or resuming their deferred soundtrack.
func _start_part(index: int) -> bool:
	if index >= _paths_by_part.size():
		return false
	_intro_path = ""
	if _play_part(index):
		return true
	_drop_video()
	_paths_by_part = PackedStringArray()
	_stems_by_part = PackedStringArray()
	deferred_program = ""
	return _install_part(index)


## Whether this run shows the files rather than the 3D.
func video_playing() -> bool:
	return _video != null


func update(delta: float) -> bool:
	if _video == null:
		return super.update(delta)
	if not active or not running:
		return false
	frame += delta * FRAME_RATE
	if _in_intro:
		if _video.is_playing():
			return true
		return _start_part(0)
	if _video.is_playing():
		return true
	# The picture is shorter than the voice: the last frame stays until the narration ends (audio_1218).
	if _voice != null and _voice.playing:
		return true
	return _start_part(part + 1)


func destroy() -> void:
	_drop_video()
	super.destroy()


func view() -> Dictionary:
	var out: Dictionary = super.view()
	if _video != null:
		out["video"] = INTRO_FILE if _in_intro else _paths_by_part[part].get_file()
		if _in_intro:
			out["intro"] = true
		elif not narration_files.is_empty():
			out["narration"] = _voice != null and _voice.playing
	return out


func _play_part(index: int) -> bool:
	if index < 0 or index >= _paths_by_part.size():
		return false
	_drop_video()
	var area: Rect2 = Rect2(window.position / render, window.size / render)
	_layer = CanvasLayer.new()
	# Under the screen that carries the plate and takes the key or click.
	_layer.layer = CampaignScreen.SCREEN_LAYER - 1
	add_child(_layer)
	var back: Control = Surface.surface(_paths_by_part[index], area, false)
	_layer.add_child(back)
	_video = Surface.player_of(back)
	_video.play()
	if not _video.is_playing():
		return false
	part = index
	frame = 0.0
	_part_audio(_stems_by_part[index])
	return true


## The sound intro: the picture carries its own sound, so music stops as under a narration and no CD program is announced.
func _play_intro() -> bool:
	_drop_video()
	var area: Rect2 = Rect2(window.position / render, window.size / render)
	_layer = CanvasLayer.new()
	_layer.layer = CampaignScreen.SCREEN_LAYER - 1
	add_child(_layer)
	var back: Control = Surface.surface(_intro_path, area, false)
	_layer.add_child(back)
	_video = Surface.player_of(back)
	_video.volume_db = narration_db
	_video.play()
	if not _video.is_playing():
		_drop_video()
		return false
	_in_intro = true
	part = 0
	frame = 0.0
	voice_over.emit()
	return true


func _part_audio(stem: String) -> void:
	deferred_program = ""
	if _start_narration(stem):
		if resume_cd:
			deferred_program = _program()
		voice_over.emit()
	else:
		_announce_program()


func _program() -> String:
	return DictRead.as_string(DictRead.as_dict(_parts[part]).get("cd_program", ""))


func _announce_program() -> void:
	var program: String = _program()
	if program != "":
		cd_program.emit(program)


## audio_1218: the XXI reading gate closed under a playing cutscene. The later parts are not narrated, and a part whose
## voice is sounding (or held on its last frame) drops it and announces its CD program as an unnarrated part does.
func drop_narration() -> void:
	narration_files.clear()
	if _in_intro and _video != null:
		_video.volume_db = -80.0
		return
	if _voice == null:
		return
	var sounding: bool = _voice.playing
	_drop_voice()
	if sounding:
		deferred_program = ""
		_announce_program()


## Play the part's narration, if the layer gave one and it opens. Answers whether it sounds.
func _start_narration(stem: String) -> bool:
	var path: String = narration_files.get(stem, "")
	if path.is_empty():
		return false
	var stream: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(path)
	if stream == null:
		push_warning("xxi audio: narration %s did not open" % path.get_file())
		return false
	_voice = AudioStreamPlayer.new()
	_voice.name = "Narration"
	_voice.stream = stream
	_voice.volume_db = narration_db
	add_child(_voice)
	_voice.play()
	if not _voice.playing:
		_drop_voice()
		return false
	var _linked: int = _voice.finished.connect(_voice_finished)
	return true


func _voice_finished() -> void:
	_voice.queue_free()
	_voice = null


func _drop_voice() -> void:
	if _voice != null:
		_voice.stop()
		_voice.stream = null
		remove_child(_voice)
		_voice.free()
		_voice = null


func _drop_video() -> void:
	_in_intro = false
	_drop_voice()
	if _layer != null:
		remove_child(_layer)
		_layer.free()
	_layer = null
	_video = null
