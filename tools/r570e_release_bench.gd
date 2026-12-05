extends SceneTree
## Run against the exported Aurora PCK with --script. Each sample begins at a
## reproducible location and drives normal input while the renderer presents.

const PLACES := {
	"metro_transfer": [6, "FLIGHT", 180],
	"arena_transfer": [5, "RIDE", 320],
	"neformals": [0, "", 1030],
	"bus1": [1, "BUS", 300],
	"room1": [1, "ROOM", 300],
	"court1": [1, "COURT", 350],
	"kosmos": [1, "KOSMOS", 420],
	"garages": [1, "GARAGES", 340],
	"cafe": [1, "CAFE", 300],
	"private1": [1, "PRIVATE", 380],
	"valya": [1, "VALYA", 390],
	"stop1": [1, "STOP", 290],
	"letov": [1, "LETOV", 360],
	"dead_end": [1, "DEAD_END", 310],
	"passage0": [1, "PASSAGE", 240],
	"passage1": [1, "PASSAGE", 240],
	"passage2": [1, "PASSAGE", 240],
	"passage3": [1, "PASSAGE", 240],
	"passage4": [1, "PASSAGE", 240],
	"chase1": [1, "GARAGES", 340],
	"bus2": [2, "BUS", 320],
	"refinery": [2, "REFINERY", 510],
	"nefte": [2, "NEFTE", 450],
	"april": [2, "APRIL", 910],
	"khimik": [2, "KHIMIK", 435],
	"korolev": [2, "KOROLEV", 820],
	"zaozernaya": [2, "ZAOZERNAYA", 620],
	"nefte_crossing": [2, "CROSSING", 550],
	"telecenter": [2, "TELECENTER", 445],
	"mira": [2, "MIRA", 480],
	"mira_glide": [2, "MIRA_GLIDE", 370],
	"mira_flight": [2, "MIRA_FLIGHT", 310],
	"sibadi": [2, "SIBADI", 440],
	"food": [2, "FOOD", 480],
	"med": [2, "MED", 520],
	"terminal": [2, "TERMINAL", 475],
	"campus": [2, "CAMPUS", 630],
	"court": [2, "COURT", 325],
	"duel_retry": [2, "COURT", 444],
	"lobby": [2, "LOBBY", 300],
	"floor2": [2, "FLOOR2", 290],
	"floor3": [2, "FLOOR3", 290],
	"floor4": [2, "FLOOR4", 290],
	"floor4_3": [3, "FLOOR4", 305],
	"exam": [3, "EXAM_ROOM", 290],
	"lab": [3, "LAB", 340],
	"floor3_3": [3, "FLOOR3", 300],
	"floor2_3": [3, "FLOOR2", 300],
	"lobby3": [3, "LOBBY", 390],
	"vestibule3": [3, "VESTIBULE", 310],
	"porch3": [3, "PORCH", 350],
	"lyubochka": [4, "EAST", 286],
	"stepanych": [4, "WEST", 180],
	"lenina": [4, "ASCENT", 698],
	"porch4": [4, "PORCH", 300],
	"ride4": [4, "RIDE", 320],
	"crossing4": [4, "CROSSING", 270],
	"theatre": [4, "THEATRE", 360],
	"tara": [4, "TARA", 370],
	"gate4": [4, "GATE", 460],
	"station4": [4, "STATION", 310],
	"derzhava": [5, "RIVER", 1100],
	"derzhava_retry": [5, "RIVER", 250],
	"bridge": [5, "BRIDGE", 630],
	"kirovsk": [5, "KIROVSK", 820],
	"arena_bus": [5, "RIDE", 320],
	"arena": [5, "ARENA", 820],
	"station5": [5, "STATION", 305],
	"hall5": [5, "HALL", 375],
	"platform5": [5, "PLATFORM", 400],
	"gate5": [5, "GATE", 380],
	"foyer5": [5, "FOYER", 250],
	"river_bus": [5, "RIDE", 320],
	"bridge_west": [5, "BRIDGE", 2450],
	"kirovsk_street": [5, "KIROVSK", 600],
	"kirovsk_exit": [5, "KIROVSK", 3300],
	"foyer": [6, "FOYER", 320],
	"stands": [6, "STANDS", 508],
	"hockey": [6, "ICE", 175],
	"bird": [6, "EXIT", 902],
	"flight": [6, "FLIGHT", 180],
	"metro_entry": [6, "METRO", 540],
	"metro_entry_retry": [6, "METRO", 320],
	"platform": [6, "PLATFORM", 320],
	"train": [6, "TRAIN", 320],
	"bus24": [6, "BUS", 242],
	"finale": [6, "BUS", 375],
	"metro_passage": [6, "PASSAGE", 360],
	"home": [6, "HOME", 295],
}
const PRESETS := {"baseline": -1, "performance": 1, "balance": 2, "quality": 3, "background_on": 1, "performance_fx": 1}

var _probe: GDScript
var _settings: Node
var _game: Node
var _route := ""
var _tick := 0
var _r570e := false
var _fps_cap := 30
var _world_factor := 0.5
var _vsync := DisplayServer.VSYNC_DISABLED
var _legacy_drive := false
var _track_cues := false
var _raw_frames := false
var _touch_drive := false
var _touch_stick: Control
var _require_focus := true
var _render_timers := false
var _counters_enabled := true
var _scene: Node
var _focus_lost := false
var _route_events: Array[Dictionary] = []
var _world_native := false
var _device_window := Vector2i(1440, 720)
var _jsonl := ""
var _records: Array[Dictionary] = []
var _events: Array[Dictionary] = []
var _double_failed := false
var _entry_frames := PackedInt64Array()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The benchmark needs a graphical renderer.")
		quit(1)
		return
	_settings = root.get_node("Settings")
	var router := root.get_node("UiRouter")
	router.allow_level_fixtures = true
	if router.has_signal("route_resource_event"):
		router.connect("route_resource_event", _on_route_resource_event)
	_game = root.get_node("GameState")
	_probe = load("res://core/frame_probe.gd")
	var args := OS.get_cmdline_user_args()
	var modes := args[0].split(",") if args.size() > 0 else PackedStringArray(["performance"])
	var routes := args[1].split(",") if args.size() > 1 else PackedStringArray(PLACES.keys())
	var seconds := clampf(float(args[2]), 2.0, 60.0) if args.size() > 2 else 8.0
	_r570e = args.has("r570e")
	_fps_cap = 0 if args.has("uncapped") else (60 if args.has("fps60") else 30)
	_world_factor = 0.375 if args.has("world540") else 0.5
	_vsync = DisplayServer.VSYNC_ENABLED if args.has("vsync") else DisplayServer.VSYNC_DISABLED
	_legacy_drive = args.has("legacy_drive")
	_track_cues = args.has("track_cues")
	_raw_frames = args.has("raw_frames")
	if args.has("transition_probe") and router.has_signal("transition_probe"):
		router.connect("transition_probe", _on_transition_probe.bind(args.has("transition_memory")))
	if _track_cues and _raw_frames:
		root.get_node("Sfx").played.connect(_on_sfx_played)
	_jsonl = OS.get_environment("OMSK_BENCH_JSONL")
	_touch_drive = args.has("touch_drive")
	_world_native = args.has("world_native")
	_require_focus = not args.has("desktop")
	_render_timers = args.has("render_timers")
	_counters_enabled = not args.has("plain")
	if _require_focus:
		root.focus_exited.connect(func() -> void: _focus_lost = true)
	if _r570e:
		DisplayServer.window_set_vsync_mode(_vsync)
		if args.has("device_window"):
			_device_window = DisplayServer.window_get_size()
		else:
			root.size = _device_window
		var performance := root.get_node("AuroraPerformance")
		performance.fps_override = _fps_cap
		if _world_native:
			performance._world_override = "native"
		Engine.max_fps = _fps_cap
		DisplayServer.screen_set_keep_on(true)
	_record("session", {"driver": RenderingServer.get_video_adapter_name(),
		"window": str(root.size), "game_speed": Engine.time_scale, "seconds": seconds,
		"engine": Engine.get_version_info()["string"], "os": OS.get_distribution_name(),
		"os_version": OS.get_version(), "arch": Engine.get_architecture_name(),
		"display_backend": DisplayServer.get_name(), "physics_hz": Engine.physics_ticks_per_second,
		"render_timers": _render_timers, "counters": _counters_enabled, "require_focus": _require_focus,
		"version": ProjectSettings.get_setting("application/config/version")})
	var focus_deadline := Time.get_ticks_usec() + 100_000_000
	print("R570E_WAIT_FOCUS ", OS.get_process_id())
	while _require_focus and not _is_foreground() and Time.get_ticks_usec() < focus_deadline:
		await create_timer(0.5, true, false, true).timeout
	if _require_focus and not _is_foreground():
		push_error("Benchmark window not in foreground")
		quit(2)
		return
	var errors := 0
	for mode: String in modes:
		if not PRESETS.has(mode):
			push_error("Unknown preset " + mode)
			errors += 1
			continue
		if mode != "baseline":
			_settings.set_graphics_preset(PRESETS[mode])
			if mode in ["background_on", "performance_fx"]:
				_settings.set_background_animations(true)
			if mode == "performance_fx":
				_settings.set_decorative_effects(1)
		for route: String in routes:
			var duration := maxf(seconds, 25.0) if route == "finale" else seconds
			if not await _measure(mode, route, duration):
				errors += 1
	_record("done", {"failures": errors})
	if not _jsonl.is_empty():
		var file := FileAccess.open(_jsonl, FileAccess.WRITE)
		if file == null:
			push_error("Cannot write benchmark JSONL: " + _jsonl)
			quit(3)
			return
		for row: Dictionary in _records:
			file.store_line(JSON.stringify(row))
		file.close()
	quit(int(errors > 0))


func _record(kind: String, fields: Dictionary) -> void:
	fields["kind"] = kind
	if _jsonl.is_empty() and kind == "done":
		print("R570E_DONE failures=", fields["failures"])
	elif _jsonl.is_empty():
		print("R570E_", kind.to_upper(), " ", JSON.stringify(fields))
	else:
		_records.append(fields)


func _event(name: String, detail: Dictionary = {}) -> void:
	if _raw_frames:
		_events.append(detail.merged({"name": name, "ticks_usec": Time.get_ticks_usec()}))


func _entry_frame() -> void:
	_entry_frames.append(Time.get_ticks_usec())


func _measure(mode: String, route: String, seconds: float) -> bool:
	if not PLACES.has(route):
		push_error("Unknown route " + route)
		return false
	var section: Array = PLACES[route]
	var path := "res://levels/story/chapter_%02d.tscn" % section[0] if section[0] != 0 \
		else "res://levels/main/level_01_central.tscn"
	var previous := current_scene
	_events.clear()
	_double_failed = false
	_route_events.clear()
	_entry_frames.clear()
	if _raw_frames:
		RenderingServer.frame_post_draw.connect(_entry_frame)
	var request_us := Time.get_ticks_usec()
	_event("scene_request", {"scene": path})
	_game.change_level(path)
	var deadline := request_us + 30_000_000
	while current_scene == null or current_scene == previous or current_scene.scene_file_path != path or paused or root.get_node("UiRouter").is_busy():
		await process_frame
		if Time.get_ticks_usec() > deadline:
			if _raw_frames:
				RenderingServer.frame_post_draw.disconnect(_entry_frame)
			var active_path := current_scene.scene_file_path if current_scene != null else "<none>"
			push_error("Scene timeout in %s. Active scene %s, paused %s, events %s"
				% [route, active_path, paused, _route_events])
			return false
	var scene := current_scene
	_event("scene_ready", {"rss_kib": _rss_kib()})
	_scene = scene
	var stage: Variant = scene.Place[section[1]] if section[0] != 0 else null
	var setup_us := Time.get_ticks_usec()
	if _require_focus and not _is_foreground():
		if _raw_frames:
			RenderingServer.frame_post_draw.disconnect(_entry_frame)
		push_error("Lost foreground before " + route)
		return false
	_focus_lost = false
	print("R570E_BEGIN ", route)
	var transfer := route in ["arena_transfer", "metro_transfer"]
	var scripted := route in ["bus2", "duel_retry", "finale"]
	var follow_stage := transfer or scripted or route == "train"
	var moving := route not in ["bus1", "bus2", "arena_bus", "bird", "flight", "platform", "train", "ride4", "river_bus", "home", "bus24", "mira_glide", "mira_flight"] and not transfer and not scripted
	if not transfer:
		await RenderingServer.frame_post_draw
		setup_us = Time.get_ticks_usec()
		await _prepare(scene, route, stage, section[2])
	elif route == "metro_transfer":
		# Let the chapter prepare flight music as it normally does before takeoff.
		scene.bird_offered = true
		scene._set_place(scene.Place.EXIT, 365.0)
	var renderer := scene.get_node_or_null("WorldRender")
	if renderer != null and _world_factor != 0.5:
		renderer.factor = _world_factor
		renderer._resize()
	_apply_ablation(scene)
	_route = route
	_tick = 0
	if moving:
		_touch_stick = scene.get_node_or_null("TouchControls/LeftCorner") \
			if _touch_drive and route.begins_with("passage") else null
		physics_frame.connect(_drive)
	await RenderingServer.frame_post_draw
	var entry_us := Time.get_ticks_usec()
	if _raw_frames:
		RenderingServer.frame_post_draw.disconnect(_entry_frame)
	_event("stage_first_frame", {"place": section[1]})
	var countdown: Dictionary = {}
	if route == "chase1" and not _legacy_drive:
		var countdown_last := entry_us
		var countdown_frames := PackedFloat64Array()
		while scene.get("_countdown_left") > 0.0 and not _focus_lost and not paused:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			countdown_frames.append((now - countdown_last) / 1000.0)
			countdown_last = now
		if not countdown_frames.is_empty():
			countdown = _probe.summarize(countdown_frames, (countdown_last - entry_us) / 1_000_000.0)
	var warmup := get_tree_timer(0.2 if route in ["chase1", "ride4", "arena_bus", "river_bus", "train", "flight"] else 1.0)
	await warmup.timeout
	await RenderingServer.frame_post_draw
	var capture := OS.get_environment("OMSK_BENCH_CAPTURE")
	if not capture.is_empty():
		var result := root.get_texture().get_image().save_png(capture.path_join("%s-%s.png" % [mode, route]))
		if result != OK:
			push_warning("Screenshot failed: " + capture)
		await RenderingServer.frame_post_draw
	var temperature: Variant = _temperature()
	var cpu_temperature: Variant = _temperature(3)
	var target := scene.get_node_or_null("WorldRender/WorldTarget") as SubViewport
	if _render_timers:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		if target != null:
			RenderingServer.viewport_set_measure_render_time(target.get_viewport_rid(), true)
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var player_min: Vector2 = scene.player.position
	var player_max := player_min
	var camera_min: Vector2 = scene.camera.get_screen_center_position()
	var camera_max := camera_min
	var counters := Vector3.ZERO
	var draw_calls := 0
	var primitives := 0
	var counter_samples := 0
	var viewport_times := Vector4.ZERO
	var last := start
	var frames := PackedFloat64Array()
	var frame_ends := PackedInt64Array()
	var first_destination_us := 0
	var cue_events: Array[Dictionary] = []
	var voice: AudioStreamPlayer
	if _track_cues:
		var slot := {"exam": "_voice", "bridge": "_effects", "derzhava": "_effects",
			"derzhava_retry": "_effects", "hockey": "_voice", "duel_retry": "_voice",
			"bus24": "_voice", "bus2": "_voice", "finale": "_voice", "train": "_voice"}.get(route, "") as String
		if not slot.is_empty():
			voice = scene.get(slot)
	var last_stream: AudioStream = voice.stream if voice != null else null
	var next_memory_us := start
	var peak_rss_kib := 0
	var peak_streams := 0
	var music: Node = root.get_node("Sfx").music
	var last_place: Variant = scene.get("place")
	var last_lives: int = _game.lives
	var last_dialogue: Node
	var last_phase: int = -1
	var frame_cpu: Array[Vector3] = []
	if scripted:
		_run_scripted.call_deferred(scene, route)
	if transfer:
		_event("start_transfer", {"place": section[1]})
		await _prepare(scene, route, stage, section[2])
	while (last - start) < seconds * 1_000_000 and is_instance_valid(scene) and not paused and not _focus_lost and (follow_stage or scene.get("place") == stage):
		await RenderingServer.frame_post_draw
		if not is_instance_valid(scene) or paused or (not follow_stage and scene.get("place") != stage):
			break
		if route == "chase1" and not _legacy_drive and not scene.chase:
			break
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		frame_ends.append(now)
		if _raw_frames:
			frame_cpu.append(Vector3(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.get_frame_setup_time_cpu()))
			if scene.get("place") != last_place:
				last_place = scene.get("place")
				_event("place_changed", {"place": scene.Place.keys()[int(last_place)]})
			if _game.lives != last_lives:
				last_lives = _game.lives
				_event("lives_changed", {"lives": last_lives})
			if "_dialogue" in scene and scene._dialogue != last_dialogue:
				last_dialogue = scene._dialogue
				_event("dialogue_open" if is_instance_valid(last_dialogue) else "dialogue_close")
			if route == "duel_retry" and scene.double.phase != last_phase:
				last_phase = scene.double.phase
				_event("double_phase", {"phase": scene.double.Phase.keys()[last_phase]})
		if is_instance_valid(voice) and voice.stream != last_stream:
			last_stream = voice.stream
			if last_stream != null:
				var cue := last_stream.resource_path
				if cue.is_empty():
					var clips: Variant = scene.get("_sounds") if route == "exam" else scene.get("_cache") if route == "hockey" else scene.get("_sound_cache")
					if clips is Dictionary:
						cue = str(clips.find_key(last_stream))
				cue_events.append({"cue": cue, "end_ms": (now - start) / 1000.0,
					"frame_ms": frames[-1]})
		if transfer and first_destination_us == 0 and scene.get("place") != stage:
			first_destination_us = now
		if now >= next_memory_us:
			player_min = player_min.min(scene.player.position)
			player_max = player_max.max(scene.player.position)
			camera_min = camera_min.min(scene.camera.get_screen_center_position())
			camera_max = camera_max.max(scene.camera.get_screen_center_position())
			if _counters_enabled:
				peak_rss_kib = maxi(peak_rss_kib, _rss_kib())
				peak_streams = maxi(peak_streams, _held_stream_count(music))
				counters += Vector3(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
					RenderingServer.get_frame_setup_time_cpu())
				draw_calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				primitives += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				counter_samples += 1
			if _render_timers:
				viewport_times.x += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
				viewport_times.y += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
				if target != null:
					viewport_times.z += RenderingServer.viewport_get_measured_render_time_cpu(target.get_viewport_rid())
					viewport_times.w += RenderingServer.viewport_get_measured_render_time_gpu(target.get_viewport_rid())
			next_memory_us = now + 500_000
	if _render_timers:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), false)
		if is_instance_valid(target):
			RenderingServer.viewport_set_measure_render_time(target.get_viewport_rid(), false)
	if moving:
		physics_frame.disconnect(_drive)
		if is_instance_valid(_touch_stick):
			_emit_touch(false)
			_touch_stick = null
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		Input.action_release(&"touch_jump")
	if frames.is_empty():
		push_error("Empty sample in " + route)
		return false
	var data: Dictionary = _probe.summarize(frames, (last - start) / 1_000_000.0)
	var slow_count := 0
	var over_33 := 0
	var over_50 := 0
	var long_frames: Array[Dictionary] = []
	for i: int in frames.size():
		over_33 += int(frames[i] > 33.0)
		over_50 += int(frames[i] > 50.0)
		if frames[i] > 33.3:
			slow_count += 1
			long_frames.append({"end_ms": (frame_ends[i] - start) / 1000.0, "frame_ms": frames[i]})
	var samples := float(maxi(1, counter_samples))
	var sorted := frames.duplicate()
	sorted.sort()
	data.merge({"p50_ms": sorted[ceili(sorted.size() * 0.5) - 1],
		"over_33ms_count": over_33, "over_50ms_count": over_50,
		"over_33_3ms_percent": 100.0 * slow_count / frames.size(),
		"long_frames": long_frames, "process_cpu_ms": counters.x / samples,
		"physics_cpu_ms": counters.y / samples, "render_setup_cpu_ms": counters.z / samples,
		"draw_calls": draw_calls / samples, "primitives": primitives / samples,
		"player_span": str(player_max - player_min), "camera_span": str(camera_max - camera_min),
		"requested_seconds": seconds, "stage_prepare_to_frame_ms": (entry_us - setup_us) / 1000.0,
		"ablation": OS.get_environment("OMSK_BENCH_HIDE"), "legacy_drive": _legacy_drive})
	if not is_instance_valid(scene):
		push_error("Scene replaced during " + route)
		return false
	var scaled := target != null and target.render_target_update_mode != SubViewport.UPDATE_DISABLED
	var world := target.size if scaled else root.size
	data.merge({
		"route": route, "chapter": section[0], "place": section[1], "preset": mode, "touch_drive": _touch_drive and route.begins_with("passage"),
		"foreground": not _focus_lost and _is_foreground(), "paused_on_exit": paused, "display_hz": DisplayServer.screen_get_refresh_rate(), "background_animations": _settings.get("background_animations"),
		"effects": _settings.get("decorative_effects"), "world": str(world),
		"game_speed": Engine.time_scale, "physics_hz": Engine.physics_ticks_per_second,
		"window": str(root.size), "backend_window": str(DisplayServer.window_get_size()), "fps_cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"temperature_mc": temperature, "temperature_end_mc": _temperature(),
		"cpu_temperature_mc": cpu_temperature, "cpu_temperature_end_mc": _temperature(3),
		"seconds": (last - start) / 1_000_000.0,
		"entry_ms": (entry_us - request_us) / 1000.0, "stage_entry_ms": (entry_us - setup_us) / 1000.0,
		"left_stage": scene.get("place") != stage,
		"bus73": OS.get_environment("OMSK_BUS73_BACKGROUND"),
		"route_prefetch": OS.get_environment("OMSK_ROUTE_PREFETCH"),
		"kirovsk_decor": OS.get_environment("OMSK_KIROVSK_DECOR"),
		"peak_story_streams_sampled": peak_streams, "peak_rss_sampled_kib": peak_rss_kib if peak_rss_kib > 0 else null,
		"engine_peak_bytes": OS.get_static_memory_peak_usage(),
	})
	data["stage_resource_events"] = _route_events.duplicate()
	data["sample_start_usec"] = start
	if _track_cues:
		data["cue_events"] = cue_events
	if _raw_frames:
		data["frame_intervals_ms"] = Array(frames)
		data["frame_end_usec"] = Array(frame_ends)
		data["scene_request_usec"] = request_us
		data["entry_frame_end_usec"] = Array(_entry_frames)
		var cpu_rows: Array[Array] = []
		for times: Vector3 in frame_cpu:
			cpu_rows.append([times.x, times.y, times.z])
		data["frame_cpu_ms"] = cpu_rows
		data["events"] = _events.duplicate(true)
	if _render_timers:
		data["window_render_cpu_ms"] = viewport_times.x / samples
		data["window_render_gpu_ms"] = viewport_times.y / samples
		data["world_render_cpu_ms"] = viewport_times.z / samples
		data["world_render_gpu_ms"] = viewport_times.w / samples
	if route == "hockey":
		data["hockey_score"] = scene.score
		if not _legacy_drive and scene.score < 1:
			push_error("Hockey fixture did not score.")
	if route in ["chase1", "garages"]:
		data["chase_active_on_exit"] = scene.chase
		if not countdown.is_empty():
			data["countdown_before_chase"] = countdown
		data["chase_retries"] = scene.chase_retries
	if transfer:
		if first_destination_us > 0 and not _route_events.is_empty():
			var transition_us: int = _route_events.back()["ticks_usec"]
			for event: Dictionary in _route_events:
				if event["phase"] == "transition" and event["path"] != path:
					transition_us = event["ticks_usec"]
					break
			var nearby := PackedFloat64Array()
			for i: int in frame_ends.size():
				if abs(frame_ends[i] - transition_us) <= 500_000:
					nearby.append(frames[i])
			nearby.sort()
			data["transition_to_first_frame_ms"] = (first_destination_us - transition_us) / 1000.0
			data["ride_to_destination_ms"] = (first_destination_us - start) / 1000.0
			data["transition_longest_frames_ms"] = nearby.slice(maxi(0, nearby.size() - 5))
	_record("sample", data)
	var expected_world := _device_window if _world_native else Vector2i((Vector2(_device_window) * _world_factor).round())
	if _r570e and (world != expected_world or Engine.max_fps != _fps_cap
			or DisplayServer.window_get_size() != _device_window
			or DisplayServer.window_get_vsync_mode() != _vsync):
		push_error("Benchmark render settings differ from the request.")
		return false
	if _require_focus and not data["foreground"]:
		push_error("Lost foreground during " + route)
		return false
	if transfer and not data.has("transition_to_first_frame_ms"):
		push_error("No complete route transition in " + route)
		return false
	if route == "duel_retry" and (scene._busy or scene.double.phase != scene.double.Phase.COFFEE
			or not _double_failed):
		push_error("Double fixture did not reach the retry")
		return false
	if route == "bus2" and scene.ride < scene.Ride.APPROACH:
		push_error("Bus fixture did not reach the braking event")
		return false
	if route == "finale" and scene.place != scene.Place.HOME:
		push_error("Finale fixture did not reach home")
		return false
	return route != "hockey" or _legacy_drive or scene.score >= 1


func _run_scripted(scene: Node, route: String) -> void:
	if route == "bus2":
		_event("bus_stand_up")
		scene.interact()
		await get_tree_timer(1.25).timeout
		if is_instance_valid(scene):
			scene._move(scene.BUS_FIRST_RAIL)
			_event("bus_grab_rail")
			scene.interact()
		return
	elif route == "duel_retry":
		_event("start_double")
		scene._start_duel()
		Input.action_press(&"move_right")
		for frame in 180:
			if scene._dialogue != null:
				break
			await physics_frame
		Input.action_release(&"move_right")
		if scene._dialogue == null or scene.double.phase != scene.double.Phase.WAIT:
			return
		_double_failed = true
		_event("double_failure")
	else:
		_event("start_final_dialogue")
		scene.fare_paid = 3
		scene._meet_double_final()
	while is_instance_valid(scene) and scene._dialogue != null:
		await get_tree_timer(0.45).timeout
		if is_instance_valid(scene) and scene._dialogue != null:
			_event("advance_dialogue")
			scene._dialogue.advance()
	if is_instance_valid(scene) and route == "duel_retry":
		_event("retry_double")
		scene.interact()


func _on_route_resource_event(phase: String, path: String, ticks_usec: int, ready: bool) -> void:
	var event := {"phase": phase, "path": path, "ticks_usec": ticks_usec, "ready": ready}
	_route_events.append(event)


func _on_sfx_played(id: StringName) -> void:
	_event("sfx_played", {"cue": str(id)})


func _on_transition_probe(phase: String, path: String, ticks_usec: int, memory: bool) -> void:
	var detail := {"phase": phase, "path": path, "ticks_usec": ticks_usec}
	if memory:
		var status := FileAccess.open("/proc/self/smaps_rollup", FileAccess.READ)
		if status != null:
			while not status.eof_reached():
				var line := status.get_line()
				if line.begins_with("Rss:") or line.begins_with("Pss:"):
					var fields := line.split(" ", false)
					detail[fields[0].trim_suffix(":").to_lower() + "_kib"] = int(fields[1])
	_route_events.append(detail)


func _held_stream_count(music: Node) -> int:
	if music.has_method("held_stream_count"):
		return music.held_stream_count()
	var streams := {}
	for channel: Variant in music.get("_channels"):
		if channel.player.stream != null:
			streams[channel.player.stream.get_instance_id()] = true
	var prepared: Variant = music.get("_prepared")
	if prepared is Dictionary:
		for stream: AudioStreamMP3 in prepared.values():
			streams[stream.get_instance_id()] = true
	return streams.size()


func _temperature(zone: int = 0) -> Variant:
	var sensor := FileAccess.open("/sys/devices/virtual/thermal/thermal_zone%d/temp" % zone, FileAccess.READ)
	var value := sensor.get_line().strip_edges() if sensor != null else ""
	return int(value) if value.is_valid_int() else null


func _rss_kib() -> int:
	var status := FileAccess.open("/proc/self/status", FileAccess.READ)
	if status != null:
		while not status.eof_reached():
			var line := status.get_line()
			if line.begins_with("VmRSS:"):
				return line.get_slice(":", 1).to_int()
	return 0


func _prepare(scene: Node, route: String, stage: Variant, x: float) -> void:
	if route == "neformals":
		scene.player.position.x = x
		scene.camera.snap_to_player()
		return
	match route:
		"flight", "metro_transfer":
			scene.bird_visible = true
			scene._fly()
		"train":
			scene._enter_platform()
			scene._ride()
		"ride4":
			scene._ride(scene.Place.EAST, 107.0)
		"river_bus":
			scene._ride(scene.Place.RIVER, 95.0, "ВОКЗАЛ → ПЛОЩАДЬ БУХГОЛЬЦА")
		"arena_bus", "arena_transfer":
			scene._ride(scene.Place.ARENA, 72.0, "СТАРЫЙ КИРОВСК → ХК «АВАНГАРД»")
		_:
			if route.begins_with("passage"):
				scene.course_id = route.trim_prefix("passage").to_int()
				if not _legacy_drive:
					x = scene.COURSE.ENTRY
			scene._set_place(stage, x)
			if route == "duel_retry":
				# The fixture enters the courtyard directly from the chapter's seated bus.
				scene.player.show()
				scene.player.set_physics_process(true)
	match route:
		"chase1":
			if _legacy_drive:
				scene._start_chase()
			else:
				scene._begin_chase()
		"lyubochka":
			scene.lyuba_pose = 1.0
			scene.lyuba_walk = 1.0
		"stepanych":
			scene.stepanych_pose = 1.0
		"derzhava", "derzhava_retry":
			scene.ball_started = true
			scene.ball_drop = 1.0
		"kirovsk", "kirovsk_street", "kirovsk_exit":
			if scene.has_method("_set_yard_photo"):
				scene._set_yard_photo(scene.Photo.HELD)
				scene._set_place(stage, 1384.0 if route == "kirovsk" else x)
			else:
				scene.photo = scene.Photo.HELD
				scene.yard_entered = true
				scene._release_gate()
				scene._reset_yard_threats()
		"stands":
			scene.coach_spoken = true
		"hockey":
			scene.duel.reset(2 if _legacy_drive else 1)
		"bird":
			scene.bird_offered = true
			scene.bird_visible = true
		"platform":
			scene.train_offset = 400.0
		"bus24":
			if "fare_started" in scene:
				scene.fare_started = true
				scene.fare_token_held = true
				scene.brake_age = 0.0
	if route == "train":
		while scene.place != stage:
			await process_frame


func get_tree_timer(seconds: float) -> SceneTreeTimer:
	return create_timer(seconds, true, false, true)


func _emit_touch(pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.pressed = pressed
	touch.position = _touch_stick.get_global_transform_with_canvas() * _touch_stick.CENTER
	root.push_input(touch, true)


func _drive_touch() -> void:
	const PERIOD := 335
	var released: bool = _touch_stick.get("_finger") == -1
	if not released and _tick % PERIOD != 0:
		return
	if released:
		_emit_touch(true)
	var direction := 1.0 if _tick % (PERIOD * 2) < PERIOD else -1.0
	var offset: Vector2 = Vector2(direction, -1.0) * _touch_stick.TRAVEL
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = _touch_stick.get_global_transform_with_canvas() * (_touch_stick.CENTER + offset)
	root.push_input(drag, true)


func _drive() -> void:
	if is_instance_valid(_touch_stick):
		_drive_touch()
		_tick += 1
		return
	var period := 26 if _route == "hockey" else 16
	if not _legacy_drive and (_route.begins_with("passage") or _route == "chase1"):
		period = 335
		if not Input.is_action_pressed(&"touch_jump"):
			Input.action_press(&"touch_jump")
	elif not _legacy_drive and _route == "garages":
		period = 115
	elif not _legacy_drive and _route == "stands":
		period = 67
	var right := _tick % (period * 2) < period
	Input.action_release(&"move_left" if right else &"move_right")
	Input.action_press(&"move_right" if right else &"move_left")
	if not _legacy_drive and _route == "hockey" and _tick == 160:
		# Place a loose puck for a reproducible one-timer. Interaction and
		# the goal line still run through normal game code.
		var duel: RefCounted = _scene.duel
		duel.reset(1)
		duel.released = true
		duel.skater = Vector2(555, duel.goal_y)
		duel.puck = duel.skater
		duel.owner = "loose"
		Input.action_release(&"move_left")
		Input.action_press(&"move_right")
		_scene.interact()
	_tick += 1



func _apply_ablation(scene: Node) -> void:
	for layer: String in OS.get_environment("OMSK_BENCH_HIDE").split(",", false):
		match layer:
			"course":
				scene.get("_course").hide()
			"art":
				if scene.get("_art") is CanvasItem:
					scene.get("_art").hide()
					scene.set_process(false)
			"hud":
				scene.get("_hud").hide()
			"touch":
				var touch := scene.get_node_or_null("TouchControls") as CanvasLayer
				if touch != null:
					touch.hide()
			"stick":
				scene.get_node("TouchControls/LeftCorner").hide()
			"buttons":
				scene.get_node("TouchControls/RightCorner").hide()
			"buttons_linear", "buttons_nearest", "buttons_opaque":
				for button: Node in scene.get_node("TouchControls/RightCorner").get_children():
					var face := button.get_node("Face") as CanvasItem
					match layer:
						"buttons_linear":
							face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
						"buttons_nearest":
							face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
						"buttons_opaque":
							face.self_modulate.a = 1.0
							button.get_parent().modulate.a = 1.0
							face.modulate.a = 1.0
			"merge_touch":
				var hud: CanvasLayer = scene.get("_hud")
				for control: CanvasItem in scene.get_node("TouchControls").get_children():
					RenderingServer.canvas_item_set_parent(control.get_canvas_item(), hud.get_canvas())
			"scenery":
				scene.get("_scenery").hide()
			"actors":
				scene.get("_actors").hide()
			"warmup":
				scene.get("_warmup").hide()
			"crowd":
				var course: Node = scene.get("_course")
				for child: Node in course.get_children():
					if child is Area2D and child.scene_file_path.contains("/enemies/"):
						child.hide()


func _is_foreground() -> bool:
	if root.has_focus():
		return true
	if DisplayServer.get_name() != "Wayland":
		return false
	var response: Array = []
	var status := OS.execute("/usr/bin/busctl", ["--user", "call", "org.nemomobile.lipstick",
		"/", "org.nemomobile.compositor", "privateTopmostWindowProcessId"], response)
	return status == 0 and not response.is_empty() and str(response[0]).strip_edges() == "i %d" % OS.get_process_id()
