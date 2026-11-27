extends SceneTree
## Run against the exported Aurora PCK with --script. Each sample begins at a
## reproducible location and drives normal input while the renderer presents.

const PLACES := {
	"bus1": [1, "BUS", 300],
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
	"lobby": [2, "LOBBY", 300],
	"floor2": [2, "FLOOR2", 290],
	"floor3": [2, "FLOOR3", 290],
	"floor4": [2, "FLOOR4", 290],
	"neformals": [0, "", 1030],
	"lyubochka": [4, "EAST", 286],
	"stepanych": [4, "WEST", 180],
	"lenina": [4, "ASCENT", 698],
	"derzhava": [5, "RIVER", 1100],
	"bridge": [5, "BRIDGE", 630],
	"kirovsk": [5, "KIROVSK", 820],
	"arena_bus": [5, "RIDE", 320],
	"arena_transfer": [5, "RIDE", 320],
	"arena": [5, "ARENA", 820],
	"foyer": [6, "FOYER", 320],
	"stands": [6, "STANDS", 508],
	"hockey": [6, "ICE", 175],
	"bird": [6, "EXIT", 902],
	"flight": [6, "FLIGHT", 180],
	"metro_transfer": [6, "FLIGHT", 180],
	"metro_entry": [6, "METRO", 540],
	"platform": [6, "PLATFORM", 320],
	"train": [6, "TRAIN", 320],
	"bus24": [6, "BUS", 242],
}
const PRESETS := {"baseline": -1, "performance": 1, "balance": 2, "quality": 3, "background_on": 1, "performance_fx": 1}

var _probe: GDScript
var _settings: Node
var _game: Node
var _route := ""
var _tick := 0
var _r570e := false
var _fps_cap := 30
var _route_events: Array[Dictionary] = []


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
	_fps_cap = 60 if args.has("fps60") else 30
	if _r570e:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		root.size = Vector2i(1440, 720)
		root.get_node("AuroraPerformance").fps_override = _fps_cap
		Engine.max_fps = _fps_cap
		DisplayServer.screen_set_keep_on(true)
	print("R570E_SESSION ", JSON.stringify({"driver": RenderingServer.get_video_adapter_name(),
		"window": str(root.size), "game_speed": Engine.time_scale, "seconds": seconds}))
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
			if not await _measure(mode, route, seconds):
				errors += 1
	print("R570E_DONE failures=", errors)
	quit(int(errors > 0))


func _measure(mode: String, route: String, seconds: float) -> bool:
	if not PLACES.has(route):
		push_error("Unknown route " + route)
		return false
	var section: Array = PLACES[route]
	var path := "res://levels/story/chapter_%02d.tscn" % section[0] if section[0] != 0 \
		else "res://levels/main/level_01_central.tscn"
	var previous := current_scene
	var request_us := Time.get_ticks_usec()
	_game.change_level(path)
	var deadline := request_us + 30_000_000
	while current_scene == null or current_scene == previous or current_scene.scene_file_path != path or paused or root.get_node("UiRouter").is_busy():
		await process_frame
		if Time.get_ticks_usec() > deadline:
			push_error("Scene timeout in " + route)
			return false
	var scene := current_scene
	var stage: Variant = scene.Place[section[1]] if section[0] != 0 else null
	var setup_us := Time.get_ticks_usec()
	_route_events.clear()
	var transfer := route in ["arena_transfer", "metro_transfer"]
	var moving := route not in ["bus1", "bus2", "arena_bus", "bird", "flight", "platform", "train"] and not transfer
	if not transfer:
		await _prepare(scene, route, stage, section[2])
	_route = route
	_tick = 0
	if moving:
		physics_frame.connect(_drive)
	await RenderingServer.frame_post_draw
	var entry_us := Time.get_ticks_usec()
	var warmup := get_tree_timer(0.8)
	await warmup.timeout
	await RenderingServer.frame_post_draw
	var capture := OS.get_environment("OMSK_BENCH_CAPTURE")
	if not capture.is_empty():
		var result := root.get_texture().get_image().save_png(capture.path_join("%s-%s.png" % [mode, route]))
		if result != OK:
			push_warning("Screenshot failed: " + capture)
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var last := start
	var frames := PackedFloat64Array()
	var frame_ends := PackedInt64Array()
	var first_destination_us := 0
	var next_memory_us := start
	var peak_rss_kib := 0
	var peak_streams := 0
	var music: Node = root.get_node("Sfx").music
	if transfer:
		await _prepare(scene, route, stage, section[2])
	var sensor := FileAccess.open("/sys/devices/virtual/thermal/thermal_zone0/temp", FileAccess.READ)
	var temperature := sensor.get_line().strip_edges() if sensor != null else ""
	while (last - start) < seconds * 1_000_000 and (transfer or scene.get("place") == stage):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		frame_ends.append(now)
		if transfer and first_destination_us == 0 and scene.get("place") != stage:
			first_destination_us = now
		if now >= next_memory_us:
			peak_rss_kib = maxi(peak_rss_kib, _rss_kib())
			peak_streams = maxi(peak_streams, _held_stream_count(music))
			next_memory_us = now + 250_000
	if moving:
		physics_frame.disconnect(_drive)
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
	if frames.is_empty():
		push_error("Empty sample in " + route)
		return false
	var data: Dictionary = _probe.summarize(frames, (last - start) / 1_000_000.0)
	var target := scene.get_node_or_null("WorldRender/WorldTarget") as SubViewport
	var scaled := target != null and target.render_target_update_mode != SubViewport.UPDATE_DISABLED
	var world := target.size if scaled else root.size
	data.merge({
		"route": route, "preset": mode, "background_animations": _settings.get("background_animations"),
		"effects": _settings.get("decorative_effects"), "world": str(world),
		"window": str(root.size), "fps_cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"temperature_mc": int(temperature) if temperature.is_valid_int() else null,
		"seconds": (last - start) / 1_000_000.0,
		"entry_ms": (entry_us - request_us) / 1000.0, "stage_entry_ms": (entry_us - setup_us) / 1000.0,
		"left_stage": scene.get("place") != stage,
		"bus73": OS.get_environment("OMSK_BUS73_BACKGROUND"),
		"route_prefetch": OS.get_environment("OMSK_ROUTE_PREFETCH"),
		"kirovsk_decor": OS.get_environment("OMSK_KIROVSK_DECOR"),
		"peak_story_streams_sampled": peak_streams, "peak_rss_sampled_kib": peak_rss_kib,
		"engine_peak_bytes": OS.get_static_memory_peak_usage(),
	})
	if transfer:
		data["stage_resource_events"] = _route_events.duplicate()
		if first_destination_us > 0 and not _route_events.is_empty():
			var transition_us: int = _route_events.back()["ticks_usec"]
			for event: Dictionary in _route_events:
				if event["phase"] == "transition":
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
	print("R570E_SAMPLE ", JSON.stringify(data))
	if _r570e and (world != Vector2i(720, 360) or Engine.max_fps != _fps_cap
			or DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED):
		push_error("Expected 720x360 world, %d FPS cap and VSync disabled." % _fps_cap)
		return false
	if _r570e and route in ["bus1", "bus2", "kirovsk"] and last - start < seconds * 1_000_000.0:
		push_error("The gameplay sample ended early in " + route)
		return false
	if transfer and not data.has("transition_to_first_frame_ms"):
		push_error("No complete route transition in " + route)
		return false
	return true


func _on_route_resource_event(phase: String, path: String, ticks_usec: int, ready: bool) -> void:
	var event := {"phase": phase, "path": path, "ticks_usec": ticks_usec, "ready": ready}
	_route_events.append(event)
	print("R570E_STAGE ", JSON.stringify(event))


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
		"arena_bus", "arena_transfer":
			scene._ride(scene.Place.ARENA, 72.0, "СТАРЫЙ КИРОВСК → ХК «АВАНГАРД»")
		_:
			scene._set_place(stage, x)
	match route:
		"lyubochka":
			scene.lyuba_pose = 1.0
			scene.lyuba_walk = 1.0
		"stepanych":
			scene.stepanych_pose = 1.0
		"derzhava":
			scene.ball_started = true
			scene.ball_drop = 1.0
		"kirovsk":
			if scene.has_method("_set_yard_photo"):
				scene._set_yard_photo(scene.Photo.HELD)
				scene._set_place(stage, 1384.0)
			else:
				scene.photo = scene.Photo.HELD
				scene.yard_entered = true
				scene._release_gate()
				scene._reset_yard_threats()
		"stands":
			scene.coach_spoken = true
		"hockey":
			scene.duel.reset(2)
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


func _drive() -> void:
	var period := 26 if _route == "hockey" else 16
	var right := _tick % (period * 2) < period
	Input.action_release(&"move_left" if right else &"move_right")
	Input.action_press(&"move_right" if right else &"move_left")
	_tick += 1
