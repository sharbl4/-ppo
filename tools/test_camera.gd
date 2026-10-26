extends SceneTree

# Тест камеры героя: при беге и разворотах (без бонуса, с кофе, с кофе и птицей)
# герой ни в один кадр не выходит из безопасной зоны, с кофе камера смотрит дальше,
# камера не дёргается и не выезжает за границы уровня. Запуск:
#   timeout 90 <godot> --headless --path . -s tools/test_camera.gd [-- 1.6]
# Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
# Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
# class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

var failed: int = 0
var world: Node2D
var game_state: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	game_state = root.get_node("GameState")
	# Своё сохранение: герой отмечает подсказки (save.json), настоящее не трогаем
	game_state.save_path = "user://test_camera_save.json"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		game_state.game_speed = float(args[0])
	Engine.time_scale = game_state.game_speed
	print("Скорость игры ", game_state.game_speed)
	game_state.reset_game()
	world = Node2D.new()
	root.add_child(world)
	# Длинная земля, верх на y 320
	var body: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(40000, 32)
	body.add_child(shape)
	body.position = Vector2(0, 336)
	world.add_child(body)

	var normal_ahead: float = await test_run([])
	var coffee_ahead: float = await test_run([&"coffee"])
	await test_run([&"coffee", &"glide"])
	check(coffee_ahead > normal_ahead + 30.0,
			"с кофе камера смотрит дальше (%.0f px против %.0f)" % [coffee_ahead, normal_ahead])
	await test_limits()

	print("Итого провалов: ", failed)
	DirAccess.remove_absolute("user://test_camera_save.json")
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func add_player(pos: Vector2) -> Array:
	var player: CharacterBody2D = load("res://player/player.tscn").instantiate()
	player.position = pos
	player.set("fall_limit_y", 100000.0)
	var camera: Camera2D = Camera2D.new()
	camera.position_smoothing_enabled = true  # как в шаблоне уровня: скрипт выключит сам
	camera.set_script(load("res://player/player_camera.gd"))
	player.add_child(camera)
	world.add_child(player)
	camera.make_current()
	return [player, camera]


## Бег вправо, влево и снова вправо по 3 игровые секунды с бонусами bonuses
## (с птицей ещё и прыжки). Возвращает, насколько центр экрана впереди героя на ходу.
func test_run(bonuses: Array) -> float:
	print("Бег с бонусами ", bonuses)
	var pair: Array = add_player(Vector2(0, 300))
	var player: CharacterBody2D = pair[0]
	var camera: Camera2D = pair[1]
	game_state.clear_bonuses()
	for id in bonuses:
		game_state.add_bonus(id, 100.0)
	await physics_frame
	await physics_frame
	var zone: float = camera.get_viewport_rect().size.x * camera.get("safe_zone")
	var run_speed: float = player.call("get_run_speed")
	var max_step: float = run_speed * (1.0 + camera.get("turn_speed_factor")) \
			/ Engine.physics_ticks_per_second * Engine.time_scale + 1.0
	var worst: float = -9999.0
	var worst_step: float = 0.0
	var on_the_run: float = 0.0
	var last_center: Vector2 = camera.get_screen_center_position()
	for dir in [1.0, -1.0, 1.0]:
		var action: String = "move_right" if dir > 0.0 else "move_left"
		Input.action_press(action)
		for i in roundi(3.0 * Engine.physics_ticks_per_second / Engine.time_scale):
			if bonuses.has(&"glide") and player.is_on_floor():
				Input.action_press("jump")
			elif bonuses.has(&"glide"):
				Input.action_release("jump")
			await physics_frame
			var center: Vector2 = camera.get_screen_center_position()
			# Насколько герой впереди центра в сторону бега
			worst = maxf(worst, (player.global_position.x - center.x) * dir)
			worst_step = maxf(worst_step, absf(center.x - last_center.x))
			on_the_run = (center.x - player.global_position.x) * dir
			last_center = center
		Input.action_release(action)
	Input.action_release("jump")
	check(worst <= zone + 0.5,
			"герой не дальше %.0f px от центра в сторону бега (худшее %.1f)" % [zone, worst])
	check(worst_step <= max_step,
			"камера без рывков: за кадр не больше %.1f px (было %.1f)" % [max_step, worst_step])
	print("  упреждение на ходу %.0f px" % on_the_run)
	game_state.clear_bonuses()
	player.queue_free()
	await physics_frame
	return on_the_run


## С кофе бежим влево к границе уровня: камера не выезжает за limit_left и не застревает
func test_limits() -> void:
	print("Граница уровня")
	# Стена на границе уровня, как в настоящем уровне: дальше x 0 героя не пускает
	var wall: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(16, 400)
	wall.add_child(shape)
	wall.position = Vector2(-8, 200)
	world.add_child(wall)
	var pair: Array = add_player(Vector2(1200, 300))
	var player: CharacterBody2D = pair[0]
	var camera: Camera2D = pair[1]
	camera.limit_left = 0
	camera.limit_right = 4000
	game_state.add_bonus(&"coffee", 100.0)
	await physics_frame
	var half: float = camera.get_viewport_rect().size.x / 2.0
	var worst_left: float = 9999.0
	Input.action_press("move_left")
	for i in roundi(6.0 * Engine.physics_ticks_per_second / Engine.time_scale):
		await physics_frame
		worst_left = minf(worst_left, camera.get_screen_center_position().x - half)
	Input.action_release("move_left")
	check(worst_left >= -0.5, "камера не выезжает за limit_left (левый край экрана %.1f)" % worst_left)
	# Разворот у границы: камера сразу поехала за героем, а не стоит, «докапывая» сдвиг
	Input.action_press("move_right")
	var start_x: float = camera.get_screen_center_position().x
	for i in roundi(1.0 * Engine.physics_ticks_per_second / Engine.time_scale):
		await physics_frame
	Input.action_release("move_right")
	var moved: float = camera.get_screen_center_position().x - start_x
	check(moved > 50.0 and player.global_position.x - camera.get_screen_center_position().x <= half * 0.6 + 0.5,
			"после разворота у границы камера едет за героем (сдвинулась на %.0f px)" % moved)
	game_state.clear_bonuses()
	player.queue_free()
	await physics_frame
