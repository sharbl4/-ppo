extends SceneTree
## Run separately with "write", "read", then "override --aurora-perf".
## Each launch must use the same isolated OS user-data directory.

const MENU := "res://ui/menus/main_menu.tscn"
const SELECT := "res://ui/menus/level_select.tscn"
const BUS := "res://levels/story/chapter_02.tscn"
const SHEET := "res://ui/menus/settings_sheet.gd"
var _failed := false
var _capture_dir := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var phase: String = args[0] if not args.is_empty() else ""
	if phase not in ["write", "read", "override"] or DisplayServer.get_name() == "headless":
		push_error("Use a graphical launch and select write, read or override.")
		quit(2)
		return
	_capture_dir = OS.get_environment("OMSK_QA_CAPTURES")
	var state := root.get_node("GameState")
	var settings := root.get_node("Settings")
	var performance := root.get_node("AuroraPerformance")
	var save := root.get_node("SaveStore")
	var router := root.get_node("UiRouter")
	router.instant = true
	root.size = Vector2i(1440, 720)
	state.go_to_scene(MENU)
	if not await _wait_scene(MENU, router):
		quit(1)
		return
	var sheet: Node = load(SHEET).show_over(current_scene)
	sheet.tabs.select(1)
	if phase == "write":
		_select(sheet, "graphics_preset", settings.GraphicsPreset.QUALITY)
		_select(sheet, "world_resolution", 1)
		_select(sheet, "background_animations", 0)
		_select(sheet, "decorative_effects", 2)
		_slider(sheet, "brightness", 0.90)
		_slider(sheet, "contrast", 1.15)
		sheet.controls["battery_saver"].button_pressed = true
		var cfg := ConfigFile.new()
		cfg.set_value("performance", "world", "720")
		cfg.set_value("performance", "fps", 0)
		_check(cfg.save("user://aurora-performance.cfg") == OK, "wrote diagnostic fixture")
	_check(sheet.controls["graphics_preset"].selected == settings.GraphicsPreset.CUSTOM, "saved preset in menu")
	_check(sheet.controls["world_resolution"].selected == 1, "saved resolution in menu")
	_check(sheet.controls["background_animations"].selected == 0, "saved background animation in menu")
	_check(sheet.controls["decorative_effects"].selected == 2, "saved decorative effects in menu")
	_check(is_equal_approx(sheet.controls["brightness"].value, 0.90), "saved brightness in menu")
	_check(is_equal_approx(sheet.controls["contrast"].value, 1.15), "saved contrast in menu")
	_check(sheet.controls["battery_saver"].button_pressed, "saved battery saver in menu")
	_check(FileAccess.file_exists(save.save_path), "save.json present on disk")
	_check(performance.has_world_override == (phase == "override"), "diagnostic configuration is opt-in")
	await _capture(phase + "-settings")
	state.go_to_scene(SELECT)
	if not await _wait_scene(SELECT, router):
		quit(1)
		return
	_check(current_scene.carousel.item_count() == 6, "six story cards")
	await _capture(phase + "-chapters")
	state.change_level(BUS)
	if not await _wait_scene(BUS, router):
		quit(1)
		return
	await RenderingServer.frame_post_draw
	var target := current_scene.get_node_or_null("WorldRender/WorldTarget") as SubViewport
	var expected := Vector2i(720, 360) if phase == "override" else Vector2i(960, 480)
	_check(target != null and target.size == expected, "applied render target " + str(expected))
	_check(Engine.max_fps == (0 if phase == "override" else 30), "applied FPS limit")
	_check(settings.screen_filter.visible, "brightness and contrast filter is active")
	_check(not settings.background_animations and settings.decorative_effects == 2, "applied world effects")
	print("RELEASE_GRAPHICS ", JSON.stringify({"phase": phase, "save": ProjectSettings.globalize_path(save.save_path),
		"aurora": OS.has_feature("aurora"), "armv7": OS.has_feature("aurora_armv7"),
		"world": performance.world_profile, "fps_cap": Engine.max_fps, "failed": _failed}))
	quit(int(_failed))


func _select(sheet: Node, key: String, index: int) -> void:
	var choice: OptionButton = sheet.controls[key]
	choice.select(index)
	choice.item_selected.emit(index)


func _slider(sheet: Node, key: String, value: float) -> void:
	var slider: Slider = sheet.controls[key]
	slider.value = value
	slider.drag_ended.emit(true)


func _wait_scene(path: String, router: Node) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and not router.is_busy():
			return true
	_check(false, "could not enter " + path)
	return false


func _capture(name: String) -> void:
	if _capture_dir.is_empty():
		return
	await create_timer(0.45, true, false, true).timeout
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_capture_dir.path_join(name + ".png")) == OK,
		"captured " + name)


func _check(ok: bool, message: String) -> void:
	print("OK " if ok else "FAIL ", message)
	_failed = _failed or not ok
