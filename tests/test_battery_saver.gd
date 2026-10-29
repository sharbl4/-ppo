extends SceneTree

## Проверка в реальном времени (без --fixed-fps): ограничение отрисовки до 30 FPS
## не меняет скорость героя и расход времени бонуса. Каждый замер — 2 секунды,
## с собственным ограничением в 3 секунды; общий timeout есть и у tests/run_all.ps1.

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
const MEASURE_SECONDS: float = 2.0
const MEASURE_TIMEOUT: float = 3.0
const TOLERANCE: float = 0.05
const BONUS_ID: StringName = &"glide"

var failed: int = 0
var user_dir: RefCounted
var settings: Node
var game_state: Node
var world: Node2D
var player: CharacterBody2D


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	settings = root.get_node("Settings")
	game_state = root.get_node("GameState")
	game_state.reset_game()
	game_state.game_speed = 1.0
	Engine.time_scale = 1.0
	var normal_max_fps: int = Engine.max_fps
	var physics_ticks: int = Engine.physics_ticks_per_second
	_build_world()
	await frames(10)
	Input.action_press("move_right")

	var normal: Dictionary = await measure(false)
	var saver: Dictionary = await measure(true)
	Input.action_release("move_right")
	check(valid_measurement(normal) and valid_measurement(saver),
			"оба замера уложились в timeout (%.3f / %.3f с)" % [normal["elapsed"], saver["elapsed"]])
	if valid_measurement(normal) and valid_measurement(saver):
		check(close(saver["speed"], normal["speed"]),
				"скорость героя не изменилась: %.1f → %.1f px/с" % [normal["speed"], saver["speed"]])
		check(close(saver["bonus_rate"], normal["bonus_rate"]),
				"бонус расходуется так же: %.3f → %.3f с/с" % [normal["bonus_rate"], saver["bonus_rate"]])
		check(close(normal["speed"], player.get_run_speed()),
				"обычная скорость соответствует настройке героя (%.1f px/с)" % normal["speed"])
		check(close(normal["bonus_rate"], 1.0) and close(saver["bonus_rate"], 1.0),
				"одна секунда бонуса соответствует одной реальной секунде")
	check(Engine.max_fps == settings.BATTERY_SAVER_MAX_FPS, "в режиме экономии лимит — 30 FPS")
	check(Engine.physics_ticks_per_second == physics_ticks and Engine.physics_ticks_per_second == 60,
			"физика осталась на 60 Гц")
	check(is_equal_approx(Engine.time_scale, 1.0), "time_scale не изменился")

	settings.set_value("battery_saver", false)
	check(Engine.max_fps == normal_max_fps, "обычный лимит FPS восстановлен")
	game_state.clear_bonuses()
	world.queue_free()
	await process_frame
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _build_world() -> void:
	world = Node2D.new()
	root.add_child(world)
	var floor_body: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rectangle: RectangleShape2D = RectangleShape2D.new()
	rectangle.size = Vector2(20000.0, 32.0)
	shape.shape = rectangle
	floor_body.add_child(shape)
	floor_body.position = Vector2(0.0, 336.0)
	world.add_child(floor_body)
	player = (load("res://characters/player/player.tscn") as PackedScene).instantiate() as CharacterBody2D
	player.position = Vector2(0.0, 308.0)
	player.set("fall_limit_y", 100000.0)
	world.add_child(player)


func measure(saver: bool) -> Dictionary:
	settings.set_value("battery_saver", saver)
	game_state.add_bonus(BONUS_ID, 10.0)
	await frames(3)
	var start_msec: int = Time.get_ticks_msec()
	var start_x: float = player.position.x
	var start_bonus: float = game_state.get_bonus_time(BONUS_ID)
	var elapsed: float = 0.0
	while elapsed < MEASURE_SECONDS:
		await process_frame
		elapsed = (Time.get_ticks_msec() - start_msec) / 1000.0
		if elapsed >= MEASURE_TIMEOUT:
			break
	return {
		"elapsed": elapsed,
		"speed": (player.position.x - start_x) / maxf(elapsed, 0.001),
		"bonus_rate": (start_bonus - game_state.get_bonus_time(BONUS_ID)) / maxf(elapsed, 0.001),
	}


func valid_measurement(result: Dictionary) -> bool:
	return result["elapsed"] >= MEASURE_SECONDS and result["elapsed"] <= MEASURE_TIMEOUT


func close(measured: float, expected: float) -> bool:
	return absf(measured - expected) <= absf(expected) * TOLERANCE + 0.5
