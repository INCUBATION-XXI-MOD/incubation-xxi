extends RefCounted

## Audit phase 3b: texture memory per step of a mission build, behind `--xxi-memlog` (nothing is created, read or printed
## without it, so the ORIGINAL and flags-off paths never reach this file). Presentation tooling only: it reads
## `Performance.RENDER_TEXTURE_MEM_USED` and prints, it changes no state and nothing here enters a save or the hash.
##
## Output, one line per mark, greppable:
## `memlog build=N mission=M step=S tex_mb=<now> d_mb=<delta since the previous mark> video_mb=.. static_mb=.. ms=<since build start>`
## and, from the second build on, the step `begin` shows what the previous build left behind (see [method begin_build]).
## Two marks are not part of a build: `first_draw` and `frame_60`, the memory after the first and the sixtieth drawn frame
## (shadow atlases and other lazily made textures appear there).
##
## No `class_name`: main loads it by path only when the switch is given (R1), so a build needs no class cache refresh.

## The command-line switch.
const ARG: String = "--xxi-memlog"
const _MB: float = 1048576.0

var _build_no: int = 0
var _mission: String = ""
var _last: int = 0
var _started_us: int = 0
var _frames_after_build: int = 0
var _rows: Array[Dictionary] = []


## True when `args` carry [constant ARG].
static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


## The texture memory the renderer holds now, in bytes.
static func texture_bytes() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))


## Start a build. The first mark `begin` is taken BEFORE the previous mission is cleared: on the second build of one
## process it is what the first build left; `cleared` (taken by [method mark] after the clear) is what survives it.
func begin_build(mission: String) -> void:
	assert(not mission.is_empty(), "XxiMemLog.begin_build: the mission name is empty")
	_build_no += 1
	_mission = mission
	_rows.clear()
	_started_us = Time.get_ticks_usec()
	_last = texture_bytes()
	_emit("begin", 0)
	_frames_after_build = 0
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and not RenderingServer.frame_post_draw.is_connected(_on_frame):
		RenderingServer.frame_post_draw.connect(_on_frame)


## One step done: print its delta against the previous mark.
func mark(step: String) -> void:
	assert(not step.is_empty(), "XxiMemLog.mark: the step name is empty")
	_emit(step, texture_bytes() - _last)
	_last = texture_bytes()


## A free-text line about the current build (a subsystem's own counters), printed as `memlog build=N mission=M note=...`.
func note(text: String) -> void:
	print("memlog build=%d mission=%s note=%s" % [_build_no, _mission, text])


## The rows of the current build as `{"step", "d_mb", "tex_mb"}` (for tests and the proof scripts).
func rows() -> Array[Dictionary]:
	return _rows.duplicate()


func _emit(step: String, delta: int) -> void:
	var now: int = texture_bytes()
	var row: Dictionary = {"step": step, "d_mb": float(delta) / _MB, "tex_mb": float(now) / _MB}
	_rows.append(row)
	print("memlog build=%d mission=%s step=%s tex_mb=%.1f d_mb=%.1f video_mb=%.1f static_mb=%.1f ms=%d" % [
		_build_no, _mission, step, float(now) / _MB, float(delta) / _MB,
		float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / _MB,
		float(Performance.get_monitor(Performance.MEMORY_STATIC)) / _MB,
		(Time.get_ticks_usec() - _started_us) / 1000])


func _on_frame() -> void:
	_frames_after_build += 1
	if _frames_after_build == 1:
		mark("first_draw")
	elif _frames_after_build == 60:
		mark("frame_60")
