extends Node

const CONFIG_PATH: String = "user://aurora-performance.cfg"
const WORLD_RENDER = preload("res://levels/template/world_render.gd")
const FRAME_PROBE = preload("res://core/frame_probe.gd")
const FACTORS: Dictionary[String, float] = {"native": 1.0, "960": 2.0 / 3.0, "720": 0.5}

var world_profile: String:
	get:
		if not _world_override.is_empty():
			return _world_override
		return Settings.WORLD_PROFILES[Settings.world_resolution]
var has_world_override: bool:
	get:
		return not _world_override.is_empty()
var fps_override: int = -1
var _probe: Node
var _world_override: String = ""


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var armv7: bool = OS.has_feature("aurora_armv7")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var diagnostics := args.has("--aurora-perf")
	if not armv7 and not diagnostics:
		return
	var config := ConfigFile.new()
	if diagnostics:
		var error: Error = config.load(CONFIG_PATH)
		if error != OK and error != ERR_FILE_NOT_FOUND:
			push_warning("Aurora performance: ignored invalid " + CONFIG_PATH)
			config.clear()
	var requested: String = str(config.get_value("performance", "world", ""))
	if FACTORS.has(requested):
		_world_override = requested
	fps_override = int(config.get_value("performance", "fps", -1))
	if fps_override not in [0, 30]:
		fps_override = -1
	# The Aurora Wayland template waits for compositor frame callbacks with
	# VSync enabled. On R570E this dropped the bus from about 30 to 7 FPS.
	var default_vsync: int = 0 if armv7 and DisplayServer.get_name() == "Wayland" else -1
	var vsync: int = int(config.get_value("performance", "vsync", default_vsync))
	match vsync:
		0: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		1: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	if bool(config.get_value("performance", "measure", false)):
		_probe = FRAME_PROBE.new()
		_probe.route = str(config.get_value("performance", "route", "campaign"))
		_probe.label = str(config.get_value("performance", "label", ""))
		_probe.seconds = clampi(int(config.get_value("performance", "seconds", 45)), 30, 60)
		_probe.render_timers = bool(config.get_value("performance", "render_timers", false))
		add_child(_probe)


func setup_world(world: Node2D, sky: CanvasLayer) -> void:
	if _probe != null:
		_probe.level_ready.call_deferred(world.scene_file_path)
	if DisplayServer.get_name() == "headless" or world.get_node_or_null("WorldRender") != null:
		return
	var renderer := WORLD_RENDER.new()
	renderer.name = "WorldRender"
	renderer.world = world
	renderer.sky = sky
	world.add_child(renderer)


func level_requested(path: String) -> void:
	if _probe != null:
		_probe.level_requested(path)


func level_loading(path: String) -> void:
	if _probe != null:
		_probe.level_loading(path)


