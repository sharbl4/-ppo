extends Node

## Intervals between completed render frames, measured against a monotonic clock.
## JSON Lines keeps each result readable after restarting for the next profile.
const LOG_PATH: String = "user://aurora-performance.jsonl"
const CENTRAL: String = "res://levels/main/level_01_central.tscn"
const BUS: String = "res://levels/story/chapter_02.tscn"
const CAMPAIGN: String = "res://levels/story/chapter_"
const WARMUP_US: int = 3_000_000
const COUNTER_INTERVAL_US: int = 250_000

var route: String
var label: String
var seconds: int
var render_timers: bool

var _path: String
var _session: String
var _window: Window
var _world: Viewport
var _scene_id: int
var _first_playable_us: int
var _sample_start_us: int
var _last_frame_us: int
var _next_counters_us: int
var _frames: PackedFloat64Array = []
var _counter_totals: Dictionary[String, float] = {}
var _counter_count: int
var _finished: bool
var _entry_index: int
var _request_us: int
var _load_us: int
var _ready_us: int
var _segment: String = ""
var _segment_settings: Dictionary


func _ready() -> void:
	_path = {"central": CENTRAL, "bus": BUS}.get(route, "")
	_session = "%d-%d" % [int(Time.get_unix_time_from_system()), OS.get_process_id()]
	_window = get_tree().root
	var gpu: String = RenderingServer.get_video_adapter_name()
	var signature: String = (gpu + " " + RenderingServer.get_video_adapter_vendor()).to_lower()
	var software: String = "unknown" if gpu.is_empty() else "not_indicated"
	for marker: String in ["llvmpipe", "softpipe", "swrast", "lavapipe", "swiftshader",
			"software rasterizer", "software renderer", "basic render driver", "gdi generic"]:
		if marker in signature:
			software = "suspected"
	_write("session", {
		"godot": Engine.get_version_info()["string"], "display_backend": DisplayServer.get_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"gpu": gpu, "gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"gpu_api": RenderingServer.get_video_adapter_api_version(), "software_renderer": software,
		"cpu": OS.get_processor_name(), "armv7_export": OS.has_feature("aurora_armv7"),
		"seconds": seconds, "render_timers": render_timers,
	})
	if _path.is_empty() and route != "campaign":
		_write("invalid_route", {})
		return
	RenderingServer.frame_post_draw.connect(_on_frame)
	_window.size_changed.connect(_reset_sample.bind("window_resized"))
	Settings.graphics_changed.connect(_reset_sample.bind("graphics_changed"))


func level_requested(path: String) -> void:
	if _matches_path(path):
		_request_us = Time.get_ticks_usec()
		_load_us = 0
		_ready_us = 0


func level_loading(path: String) -> void:
	if _matches_path(path):
		_load_us = Time.get_ticks_usec()


func level_ready(path: String) -> void:
	if _matches_path(path) and _load_us > 0:
		_ready_us = Time.get_ticks_usec()


func _matches_path(path: String) -> bool:
	return path.begins_with(CAMPAIGN) if route == "campaign" else path == _path


func _on_frame() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or not _matches_path(scene.scene_file_path):
		_reset_sample("left_scene")
		return
	var now: int = Time.get_ticks_usec()
	if _ready_us > 0:
		_entry_index += 1
		var entry: Dictionary = _render_settings(scene)
		entry.merge({
			"entry_index": _entry_index,
			"request_to_first_frame_ms": (now - _request_us) / 1000.0,
			"load_and_ready_ms": (_ready_us - _load_us) / 1000.0,
			"ready_to_first_frame_ms": (now - _ready_us) / 1000.0,
		})
		_write("entry", entry)
		_ready_us = 0
	if (_path == BUS and scene.get("place") != 0) or get_tree().paused or UiRouter.is_busy():
		_reset_sample("paused_or_left_route")
		return
	if _scene_id != scene.get_instance_id():
		_reset_sample("restarted_level")
		_scene_id = scene.get_instance_id()
		_first_playable_us = now
	if route == "campaign":
		var segment: String = "%s:%s" % [scene.scene_file_path, scene.get("place")]
		if segment != _segment:
			if _sample_start_us > 0 and not _frames.is_empty():
				_finish_sample(_last_frame_us, "place_changed")
			_clear_sample()
			_segment = segment
			_finished = false
	if _finished or (route != "campaign" and now - _first_playable_us < WARMUP_US):
		return
	if _sample_start_us == 0:
		_start_sample(scene)
		return
	_frames.append((now - _last_frame_us) / 1000.0)
	_last_frame_us = now
	if now >= _next_counters_us:
		_sample_counters()
		_next_counters_us = now + COUNTER_INTERVAL_US
	if now - _sample_start_us >= seconds * 1_000_000:
		_finish_sample(now)


func _start_sample(scene: Node) -> void:
	_world = _scaled_target(scene)
	_set_render_timers(render_timers)
	_segment_settings = _render_settings(scene)
	_write("sample_start", _segment_settings)
	_sample_start_us = Time.get_ticks_usec()
	_last_frame_us = _sample_start_us
	_next_counters_us = _sample_start_us


func _finish_sample(now: int, reason: String = "duration") -> void:
	_set_render_timers(false)
	var elapsed: float = (now - _sample_start_us) / 1_000_000.0
	var summary: Dictionary = summarize(_frames, elapsed)
	var means: Dictionary[String, float] = {}
	for counter: String in _counter_totals:
		means[counter] = _counter_totals[counter] / _counter_count
	summary["counters_mean_ms"] = means
	summary["counter_samples"] = _counter_count
	summary["sample_seconds"] = elapsed
	summary["sample_end"] = reason
	summary.merge(_segment_settings)
	_write("summary", summary)
	_finished = true
	_clear_sample()


func _reset_sample(reason: String) -> void:
	if _sample_start_us > 0:
		if route == "campaign" and not _frames.is_empty():
			_finish_sample(_last_frame_us, reason)
		else:
			_set_render_timers(false)
			_write("interrupted", {"reason": reason, "frames": _frames.size()})
			_clear_sample()
	_scene_id = 0
	_segment = ""
	_finished = false


func _clear_sample() -> void:
	_sample_start_us = 0
	_world = null
	_frames.clear()
	_counter_totals.clear()
	_counter_count = 0


func _set_render_timers(enabled: bool) -> void:
	if not render_timers:
		return
	RenderingServer.viewport_set_measure_render_time(_window.get_viewport_rid(), enabled)
	if is_instance_valid(_world):
		RenderingServer.viewport_set_measure_render_time(_world.get_viewport_rid(), enabled)


func _sample_counters() -> void:
	_counter_count += 1
	_add_counter("process_cpu", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_add_counter("physics_cpu", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	_add_counter("render_setup_cpu", RenderingServer.get_frame_setup_time_cpu())
	if render_timers:
		_sample_viewport("window", _window)
		if is_instance_valid(_world):
			_sample_viewport("world", _world)


func _sample_viewport(prefix: String, viewport: Viewport) -> void:
	var rid: RID = viewport.get_viewport_rid()
	_add_counter(prefix + "_render_cpu", RenderingServer.viewport_get_measured_render_time_cpu(rid))
	_add_counter(prefix + "_render_gpu", RenderingServer.viewport_get_measured_render_time_gpu(rid))


func _add_counter(key: String, value: float) -> void:
	_counter_totals[key] = _counter_totals.get(key, 0.0) + value


func _scaled_target(scene: Node) -> Viewport:
	var target := scene.get_node_or_null("WorldRender/WorldTarget") as SubViewport
	return target if target != null and target.render_target_update_mode != SubViewport.UPDATE_DISABLED else null


func _render_settings(scene: Node) -> Dictionary:
	var target: Viewport = _scaled_target(scene)
	var logical: Vector2 = _window.get_visible_rect().size
	var root_size := Vector2i((logical * _window.get_stretch_transform().get_scale()).round())
	var world_size := Vector2i(target.get_texture().get_size()) if target != null else root_size
	return {
		"scene": scene.scene_file_path, "place": scene.get("place"),
		"graphics_preset": Settings.GRAPHICS_NAMES[Settings.graphics_preset],
		"background_animations": Settings.background_animations, "decorative_effects": Settings.decorative_effects,
		"world_profile": AuroraPerformance.world_profile, "window_px": str(_window.size),
		"backend_window_px": str(DisplayServer.window_get_size()),
		"window_render_px": str(root_size), "world_render_px": str(world_size),
		"logical_view_px": str(logical),
		"vsync": DisplayServer.window_get_vsync_mode(), "fps_cap": Engine.max_fps,
		"display_refresh_hz": DisplayServer.screen_get_refresh_rate(),
		"physics_ticks": Engine.physics_ticks_per_second, "game_speed": Engine.time_scale,
		"battery_saver": Settings.battery_saver, "screen_filter": Settings.screen_filter.visible,
	}


func _write(event: String, values: Dictionary) -> void:
	values.merge({"event": event, "session": _session, "route": route, "label": label})
	var line: String = JSON.stringify(values)
	print("AURORA_PERF ", line)
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(LOG_PATH)
			else FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line(line)
	else:
		push_warning("Aurora performance: could not write " + LOG_PATH)


static func summarize(frames: PackedFloat64Array, elapsed: float) -> Dictionary:
	var sorted: PackedFloat64Array = frames.duplicate()
	sorted.sort()
	var count: int = sorted.size()
	var slow: int = 0
	for frame: float in sorted:
		slow += int(frame > 50.0)
	return {
		"frames": count, "elapsed_s": elapsed, "mean_fps": count / elapsed,
		"p95_ms": sorted[ceili(count * 0.95) - 1], "p99_ms": sorted[ceili(count * 0.99) - 1],
		"max_ms": sorted[-1], "over_50ms_percent": 100.0 * slow / count,
	}
