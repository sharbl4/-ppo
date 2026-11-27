extends SceneTree
## Run against both the 0.1.14 PCK and the updated PCK with the same ARMv7 binary.

const CHAPTER := "res://levels/story/chapter_05.tscn"
const MENU := "res://ui/menus/splash.tscn"
const WALK_LIMIT_US := 60_000_000

var _chapter: Node
var _jump_ticks := 0
var _active_hazards := false
var _old_obstacles: Array = []
var _revised := false
var _observed_pack := false
var _installed_log := ""
var _output: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for variant: String in ["baseline", "revised"]:
		if args.has("installed-" + variant):
			_installed_log = "user://kirovsk-bench-" + variant + ".jsonl"
	if not _installed_log.is_empty() and FileAccess.file_exists(_installed_log):
		change_scene_to_file(MENU)
		return
	var settings := root.get_node("Settings")
	var game := root.get_node("GameState")
	var probe: GDScript = load("res://core/frame_probe.gd")
	settings.set_graphics_preset(settings.GraphicsPreset.PERFORMANCE)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.screen_set_keep_on(true)
	Engine.max_fps = 0
	game.change_level(CHAPTER)
	var timeout := Time.get_ticks_usec() + 30_000_000
	while current_scene == null or current_scene.scene_file_path != CHAPTER or root.get_node("UiRouter").is_busy():
		await process_frame
		if Time.get_ticks_usec() > timeout:
			push_error("Chapter 5 did not load")
			quit(1)
			return
	_chapter = current_scene
	var constants: Dictionary = _chapter.get_script().get_script_constant_map()
	_revised = constants.has("VOLODARSKOGO_TURN")
	_old_obstacles = constants.get("YARD_OBSTACLES", [])
	_chapter.photo = _chapter.Photo.HELD
	_chapter._set_place(_chapter.Place.BRIDGE, _chapter.LEFT_BANK + 35)
	await create_timer(1.0, true, false, true).timeout
	if args.has("await-focus") or not _installed_log.is_empty():
		root.title = "Кировск · замер"
		var focus_deadline := Time.get_ticks_usec() + 100_000_000
		print("KIROVSK_WAITING_FOR_FOCUS ", OS.get_process_id())
		while not _is_foreground() and Time.get_ticks_usec() < focus_deadline:
			await create_timer(0.5, true, false, true).timeout
		if not _is_foreground():
			push_error("The benchmark window did not receive focus")
			_finish(2)
			return
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var last := start
	var all_frames := PackedFloat64Array()
	var combined := PackedFloat64Array()
	var street := PackedFloat64Array()
	var focused_frames := 0
	physics_frame.connect(_drive)
	while last - start < WALK_LIMIT_US and _chapter.place != _chapter.Place.RIDE:
		var in_street: bool = _chapter.place == _chapter.Place.KIROVSK
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var frame_ms := (now - last) / 1000.0
		all_frames.append(frame_ms)
		focused_frames += int(root.has_focus())
		if in_street:
			street.append(frame_ms)
		if _active_hazards:
			combined.append(frame_ms)
		last = now
		_active_hazards = _in_combined_attack()
	physics_frame.disconnect(_drive)
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	var target := _chapter.get_node_or_null("WorldRender/WorldTarget") as SubViewport
	var world := root.size
	if target != null and target.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		world = target.size
	var boarded: bool = _chapter.place == _chapter.Place.RIDE and _chapter.marat_spoken
	var summary: Dictionary = probe.summarize(all_frames, (last - start) / 1_000_000.0)
	summary.merge({
		"build": "revised" if _revised else "0.1.14", "boarded": boarded,
		"last_x": _chapter.player.position.x, "place": _chapter.place, "lives": game.lives,
		"window": str(root.size), "world": str(world),
		"background_animations": settings.background_animations,
		"fps_cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"focused_frames": focused_frames,
		"foreground_on_exit": _is_foreground(),
		"gpu": RenderingServer.get_video_adapter_name(),
	})
	_record("KIROVSK_WALK", summary)
	_print_frames(probe, "KIROVSK_STREET", street)
	_print_frames(probe, "KIROVSK_COMBINED", combined)
	_finish(0 if boarded and not combined.is_empty() and world == Vector2i(720, 360) else 1)


func _print_frames(probe: GDScript, label: String, frames: PackedFloat64Array) -> void:
	if frames.is_empty():
		return
	var elapsed := 0.0
	for frame: float in frames:
		elapsed += frame / 1000.0
	_record(label, probe.summarize(frames, elapsed))


func _record(label: String, data: Dictionary) -> void:
	var record := label + " " + JSON.stringify(data)
	_output.append(record)
	print(record)


func _finish(status: int) -> void:
	if _installed_log.is_empty():
		quit(status)
		return
	if status == 0:
		var file := FileAccess.open(_installed_log, FileAccess.WRITE)
		if file != null:
			file.store_string("\n".join(_output) + "\n")
		else:
			push_error("Could not write " + _installed_log)
	# The next launch opens the normal game when a complete measurement exists.
	quit(status)


func _is_foreground() -> bool:
	if root.has_focus():
		return true
	if DisplayServer.get_name() != "Wayland":
		return false
	var response: Array = []
	var status := OS.execute("/usr/bin/busctl", ["--user", "call", "org.nemomobile.lipstick",
		"/", "org.nemomobile.compositor", "privateTopmostWindowProcessId"], response)
	return status == 0 and not response.is_empty() and str(response[0]).strip_edges() == "i %d" % OS.get_process_id()


func _drive() -> void:
	if _jump_ticks > 0:
		_jump_ticks -= 1
		if _jump_ticks == 0:
			Input.action_release(&"jump")
	if _chapter._dialogue != null:
		_chapter._dialogue.advance()
		return
	if _chapter._busy:
		return
	if _chapter.place == _chapter.Place.KIROVSK and _chapter._action() in [
			"Поднять фотографию", "Показать фото Марату"]:
		_chapter.interact()
		return
	var x: float = _chapter.player.position.x
	var right := true
	if _chapter.place == _chapter.Place.KIROVSK:
		if _chapter.photo == _chapter.Photo.DROPPED and x > _chapter.DROP:
			right = false
		var wait_at := 1383.0 if _revised else 1053.0
		if not _observed_pack and x >= wait_at and x < wait_at + 27:
			Input.action_release(&"move_right")
			var age: float = _chapter.dog_elapsed[1] if _revised else _chapter.dog_age(1)
			_observed_pack = age >= 2.30 and age < 2.65
			return
	Input.action_release(&"move_left" if right else &"move_right")
	Input.action_press(&"move_right" if right else &"move_left")
	if not _chapter.player.is_on_floor():
		return
	var avoid: bool = _chapter.player.is_on_wall() and right
	if _chapter.place == _chapter.Place.KIROVSK:
		for rect: Rect2 in _old_obstacles:
			avoid = avoid or (x >= rect.position.x - 27 and x < rect.end.x)
		for patrol: float in _chapter.patrol_x:
			avoid = avoid or (patrol - x > 0 and patrol - x < 52)
		for i: int in _chapter.DOG_RUNS.size():
			var dog_x: float = _chapter.dog_position(i, 0)
			avoid = avoid or (dog_x - x > 0 and dog_x - x < 75)
	if avoid and _jump_ticks == 0:
		_jump_ticks = 10
		Input.action_press(&"jump")


func _in_combined_attack() -> bool:
	if _chapter.place != _chapter.Place.KIROVSK:
		return false
	var x: float = _chapter.player.position.x
	var age: float = _chapter.dog_elapsed[1] if _revised else _chapter.dog_age(1)
	var dog: Vector2 = _chapter.DOG_RUNS[1]
	return x >= dog.y - 90 and x <= dog.x + 100 and age >= 1.12 and age < 2.34
