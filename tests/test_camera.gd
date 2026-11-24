extends SceneTree

## Тест камеры героя.
## Режим locked (по умолчанию): при беге и разворотах герой в каждом кадре в центре по x,
## от прыжков на ровной земле камера по y не двигается, на уступ подтягивается после
## приземления, при падении с уступа герой не уходит за нижний край.
## Режим look_ahead: при беге и разворотах (без бонуса, с кофе, с кофе и птицей)
## герой ни в один кадр не выходит из безопасной зоны, с кофе камера смотрит дальше.
## В обоих режимах камера не выезжает за границы уровня. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_camera.gd [-- 1.6]
## Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var world: Node2D
var game_state: Node
var save_store: Node
var settings: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	game_state = root.get_node("GameState")
	save_store = root.get_node("SaveStore")
	settings = root.get_node("Settings")
	# Своё сохранение: герой отмечает подсказки (save.json), настоящее не трогаем
	save_store.save_path = user_dir.path("save.json")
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

	await test_locked_run([])
	await test_locked_run([&"coffee"])
	await test_locked_run([&"coffee", &"glide"])
	await test_locked_step_up()
	await test_locked_fall()
	await test_limits("locked")

	var normal_ahead: float = await test_run([])
	var coffee_ahead: float = await test_run([&"coffee"])
	await test_run([&"coffee", &"glide"])
	check(coffee_ahead > normal_ahead + 30.0,
			"с кофе камера смотрит дальше (%.0f px против %.0f)" % [coffee_ahead, normal_ahead])
	await test_limits("look_ahead")
	await test_shake()

	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


## Сколько физических кадров в sec игровых секундах
func ticks(sec: float) -> int:
	return roundi(sec * Engine.physics_ticks_per_second / Engine.time_scale)


## Твёрдый уступ от from_x до to_x с верхом на top (низ — на земле, y 320)
func add_block(from_x: float, to_x: float, top: float) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(to_x - from_x, 320.0 - top)
	body.add_child(shape)
	body.position = Vector2((from_x + to_x) / 2.0, (top + 320.0) / 2.0)
	world.add_child(body)


func add_player(pos: Vector2, mode: String) -> Array:
	var player: CharacterBody2D = load("res://characters/player/player.tscn").instantiate()
	player.position = pos
	player.set("fall_limit_y", 100000.0)
	var camera: Camera2D = Camera2D.new()
	camera.position_smoothing_enabled = true  # как в шаблоне уровня: скрипт выключит сам
	camera.set_script(load("res://characters/player/player_camera.gd"))
	camera.set("mode", mode)
	player.add_child(camera)
	world.add_child(player)
	camera.make_current()
	return [player, camera]


## locked: бег вправо, влево и снова вправо по 3 игровые секунды с бонусами bonuses
## и прыжками на ровной земле. Герой каждый кадр в центре по x, камера по y стоит
func test_locked_run(bonuses: Array) -> void:
	print("locked: бег с прыжками, бонусы ", bonuses)
	var pair: Array = add_player(Vector2(0, 300), "locked")
	var player: CharacterBody2D = pair[0]
	var camera: Camera2D = pair[1]
	game_state.clear_bonuses()
	for id: StringName in bonuses:
		game_state.add_bonus(id, 100.0)
	# Встаём на землю
	for i in ticks(0.5):
		await physics_frame
	var start_y: float = camera.get_screen_center_position().y
	var worst_dx: float = 0.0
	var worst_dy: float = 0.0
	var jumps: int = 0
	var highest: float = 0.0
	for dir: float in [1.0, -1.0, 1.0]:
		var action: String = "move_right" if dir > 0.0 else "move_left"
		Input.action_press(action)
		for i in ticks(3.0):
			# Прыгаем, как только приземлились; кнопку держим до вершины (полный прыжок)
			if player.is_on_floor() and not Input.is_action_pressed("jump"):
				Input.action_press("jump")
				jumps += 1
			elif not player.is_on_floor() and player.velocity.y >= 0.0:
				Input.action_release("jump")
			await physics_frame
			var center: Vector2 = camera.get_screen_center_position()
			worst_dx = maxf(worst_dx, absf(center.x - player.global_position.x))
			worst_dy = maxf(worst_dy, absf(center.y - start_y))
			highest = maxf(highest, start_y - player.global_position.y)
		Input.action_release(action)
	Input.action_release("jump")
	check(worst_dx <= 0.5, "герой в центре по x (худшее %.2f px)" % worst_dx)
	check(jumps >= 6 and highest > 30.0, "прыгали (%d раз, до %.0f px вверх)" % [jumps, highest])
	check(worst_dy <= 1.0, "от прыжков камера по y не двигается (худшее %.2f px)" % worst_dy)
	game_state.clear_bonuses()
	player.queue_free()
	await physics_frame


## locked: запрыгнули на уступ в 2 тайла. В воздухе камера по y стоит,
## после приземления за секунду подъезжает к новой высоте
func test_locked_step_up() -> void:
	print("locked: прыжок на уступ")
	add_block(2230, 2600, 288)
	var pair: Array = add_player(Vector2(2150, 300), "locked")
	var player: CharacterBody2D = pair[0]
	var camera: Camera2D = pair[1]
	for i in ticks(0.5):
		await physics_frame
	var start_y: float = camera.get_screen_center_position().y
	var hero_start_y: float = player.global_position.y
	Input.action_press("move_right")
	Input.action_press("jump")
	var air_dy: float = 0.0
	var left_floor: bool = false
	for i in ticks(2.0):
		await physics_frame
		if not player.is_on_floor():
			left_floor = true
			air_dy = maxf(air_dy, absf(camera.get_screen_center_position().y - start_y))
		elif left_floor:
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	var climbed: float = hero_start_y - player.global_position.y
	check(absf(climbed - 32.0) < 1.0, "герой на уступе (поднялся на %.1f px)" % climbed)
	check(air_dy <= 1.0, "в воздухе камера по y стоит (сдвиг %.2f px)" % air_dy)
	for i in ticks(1.0):
		await physics_frame
	var dy: float = absf(camera.get_screen_center_position().y - player.global_position.y)
	check(dy <= 2.0, "через секунду после приземления камера на новой высоте (осталось %.1f px)" % dy)
	player.queue_free()
	await physics_frame


## locked: сбежали с уступа в 10 тайлов. Герой не уходит за нижний край,
## после приземления камера быстро на нём
func test_locked_fall() -> void:
	print("locked: падение с уступа")
	add_block(4000, 4300, 160)
	var pair: Array = add_player(Vector2(4250, 140), "locked")
	var player: CharacterBody2D = pair[0]
	var camera: Camera2D = pair[1]
	for i in ticks(1.0):
		await physics_frame
	var half: float = camera.get_viewport_rect().size.y / 2.0
	var top_y: float = player.global_position.y
	var worst: float = -9999.0
	Input.action_press("move_right")
	for i in ticks(1.0):
		await physics_frame
		# Насколько герой ниже центра экрана
		worst = maxf(worst, player.global_position.y - camera.get_screen_center_position().y)
	Input.action_release("move_right")
	var fell: float = player.global_position.y - top_y
	check(fell > 150.0, "герой упал с уступа (на %.0f px)" % fell)
	var limit: float = half * 0.5
	check(worst <= limit + 0.5,
			"герой не ниже %.0f px от центра (до края экрана %.0f; худшее %.1f)" % [limit, half, worst])
	for i in ticks(0.5):
		await physics_frame
	var dy: float = absf(camera.get_screen_center_position().y - player.global_position.y)
	check(dy <= 2.0, "после приземления камера на герое (осталось %.1f px)" % dy)
	player.queue_free()
	await physics_frame


## look_ahead: бег вправо, влево и снова вправо по 3 игровые секунды с бонусами bonuses
## (с птицей ещё и прыжки). Возвращает, насколько центр экрана впереди героя на ходу.
func test_run(bonuses: Array) -> float:
	print("look_ahead: бег с бонусами ", bonuses)
	var pair: Array = add_player(Vector2(0, 300), "look_ahead")
	var player: CharacterBody2D = pair[0]
	var camera: Camera2D = pair[1]
	game_state.clear_bonuses()
	for id: StringName in bonuses:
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
	for dir: float in [1.0, -1.0, 1.0]:
		var action: String = "move_right" if dir > 0.0 else "move_left"
		Input.action_press(action)
		for i in ticks(3.0):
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


## С кофе бежим влево к границе уровня: камера не выезжает за limit_left и не застревает.
## В режиме locked вдали от границы герой ровно в центре, у границы камера стоит на ней
func test_limits(mode: String) -> void:
	print(mode, ": граница уровня")
	# Стена на границе уровня, как в настоящем уровне: дальше x 0 героя не пускает
	var wall: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(16, 400)
	wall.add_child(shape)
	wall.position = Vector2(-8, 200)
	world.add_child(wall)
	var pair: Array = add_player(Vector2(1200, 300), mode)
	var player: CharacterBody2D = pair[0]
	var camera: Camera2D = pair[1]
	camera.limit_left = 0
	camera.limit_right = 4000
	game_state.add_bonus(&"coffee", 100.0)
	await physics_frame
	var half: float = camera.get_viewport_rect().size.x / 2.0
	var worst_left: float = 9999.0
	# locked: насколько центр экрана отошёл от «герой в центре, но не ближе половины экрана к границе»
	var worst_dx: float = 0.0
	Input.action_press("move_left")
	for i in ticks(6.0):
		await physics_frame
		var center_x: float = camera.get_screen_center_position().x
		worst_left = minf(worst_left, center_x - half)
		worst_dx = maxf(worst_dx, absf(center_x - maxf(player.global_position.x, half)))
	Input.action_release("move_left")
	check(worst_left >= -0.5, "камера не выезжает за limit_left (левый край экрана %.1f)" % worst_left)
	if mode == "locked":
		check(worst_dx <= 0.5, "герой в центре, у границы камера стоит на ней (худшее %.1f px)" % worst_dx)
	# Разворот у границы: камера сразу поехала за героем, а не стоит, «докапывая» сдвиг
	Input.action_press("move_right")
	var start_x: float = camera.get_screen_center_position().x
	# locked: камера стоит, пока герой не отбежал от границы на полэкрана
	for i in ticks(1.0 if mode == "look_ahead" else 2.0):
		await physics_frame
	Input.action_release("move_right")
	var moved: float = camera.get_screen_center_position().x - start_x
	check(moved > 50.0 and player.global_position.x - camera.get_screen_center_position().x <= half * 0.6 + 0.5,
			"после разворота у границы камера едет за героем (сдвинулась на %.0f px)" % moved)
	if mode == "locked":
		var dx: float = absf(camera.get_screen_center_position().x - player.global_position.x)
		check(dx <= 0.5, "отъехав от границы, герой снова в центре (%.1f px)" % dx)
	game_state.clear_bonuses()
	player.queue_free()
	await physics_frame


## Тряска при уроне: смещает картинку на несколько пикселей и возвращается ровно
## в центр; с «Меньше анимаций» не трясёт совсем
func test_shake() -> void:
	print("Тряска камеры при уроне")
	var pair: Array = add_player(Vector2(0, 300), "locked")
	var player: CharacterBody2D = pair[0]
	var camera: Camera2D = pair[1]
	for i in ticks(0.5):
		await physics_frame
	seed(73)
	camera.call("shake", 6.0)
	var max_offset: float = 0.0
	for i in ticks(0.12):
		await physics_frame
		max_offset = maxf(max_offset, absf(camera.global_position.x - player.global_position.x))
	check(max_offset > 1.0, "камеру трясёт (%.1f px)" % max_offset)
	for i in ticks(0.4):
		await physics_frame
	check(absf(camera.global_position.x - player.global_position.x) < 0.5,
			"после тряски камера вернулась в центр")
	camera.call("shake", 2.0)
	check(is_equal_approx(camera.get("_shake_power"), 2.0), "новая слабая тряска не наследует силу прошлой")
	for i in ticks(0.4):
		await physics_frame

	settings.set_value("reduce_motion", true)
	camera.call("shake", 6.0)
	var reduced_offset: float = 0.0
	for i in ticks(0.12):
		await physics_frame
		reduced_offset = maxf(reduced_offset,
				absf(camera.global_position.x - player.global_position.x))
	settings.set_value("reduce_motion", false)
	check(reduced_offset < 0.5, "с «Меньше анимаций» тряски нет (%.1f px)" % reduced_offset)
	player.queue_free()
	await physics_frame
