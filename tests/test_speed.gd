extends SceneTree

## Тест темпа игры: при ускорении (game_speed) прыжок такой, как считает
## проверка уровня, работают «койот», буфер и срез прыжка, планирование, топот и касания врагов не проскакивают, платформы держат. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_speed.gd [-- 1.4]
## Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var world: Node2D
var game_state: Node
var save_store: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	game_state = root.get_node("GameState")
	save_store = root.get_node("SaveStore")
	# Своё сохранение: герой отмечает подсказки (save.json), настоящее не трогаем
	save_store.save_path = user_dir.path("save.json")
	# Скорость игры из командной строки (-- 1.4), иначе по умолчанию из GameState
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		game_state.game_speed = float(args[0])
	Engine.time_scale = game_state.game_speed
	print("Скорость игры ", game_state.game_speed)
	game_state.reset_game()
	world = Node2D.new()
	root.add_child(world)
	# Длинная земля, верх на y 320
	add_static(Vector2(2000, 336), Vector2(4000, 32), false)

	await test_jump()
	await test_short_jump()
	await test_jump_buffer()
	await test_coyote()
	await test_glide()
	for path: String in ["res://characters/enemies/pigeon/pigeon.tscn", "res://characters/enemies/crow/crow.tscn", "res://characters/enemies/magpie/magpie.tscn"]:
		await test_stomps(path)
	await test_magpie_dive()
	await test_magpie_dive_running()
	await test_one_way_platform()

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


## Сколько физических кадров идёт sec игровых секунд при текущей скорости
func frames_for(sec: float) -> int:
	return roundi(sec * Engine.physics_ticks_per_second / Engine.time_scale)


func add_static(center: Vector2, size: Vector2, one_way: bool) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = size
	shape.one_way_collision = one_way
	body.add_child(shape)
	body.position = center
	world.add_child(body)


func add_player(pos: Vector2) -> CharacterBody2D:
	var player: CharacterBody2D = load("res://characters/player/player.tscn").instantiate()
	player.position = pos
	player.set("fall_limit_y", 100000.0)
	# Без неуязвимости: каждый удар считается
	player.set("invulnerable_time", 0.0)
	world.add_child(player)
	return player


## Прыжок героя совпадает с тем, что считает check_level (та же формула)
func test_jump() -> void:
	print("Прыжок")
	var player: CharacterBody2D = add_player(Vector2(100, 308))
	await frames(10)
	var dt: float = Engine.time_scale / Engine.physics_ticks_per_second
	var gravity: float = player.gravity
	var jump: float = player.jump_velocity

	# Высота: в кадре отрыва гравитации ещё нет (герой на земле)
	var vy: float = jump
	var y: float = vy * dt
	var top: float = y
	while vy < 0.0:
		vy += gravity * dt
		y += vy * dt
		top = minf(top, y)
	# Полный прыжок: кнопка зажата
	var start_y: float = player.position.y
	var highest: float = start_y
	Input.action_press("jump")
	for i in frames_for(2.0):
		await physics_frame
		highest = minf(highest, player.position.y)
	Input.action_release("jump")
	check(absf((start_y - highest) + top) < 1.0,
			"высота %.1f px, проверка уровня считает %.1f" % [start_y - highest, -top])

	# Дальность с разбега: время в воздухе по той же формуле
	vy = jump
	y = vy * dt
	var t: float = dt
	while y < 0.0:
		vy += gravity * dt
		y += vy * dt
		t += dt
	var expected: float = player.speed * t
	Input.action_press("move_right")
	await frames(frames_for(0.5))
	var start_x: float = player.position.x
	Input.action_press("jump")
	var left_floor: bool = false
	for i in frames_for(3.0):
		await physics_frame
		if not player.is_on_floor():
			left_floor = true
		elif left_floor:
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	var distance: float = player.position.x - start_x
	# Приземление ловится с точностью до кадра: допускаем один шаг бега
	check(absf(distance - expected) <= player.speed * dt + 0.5,
			"дальность %.1f px, проверка уровня считает %.1f" % [distance, expected])
	player.queue_free()
	await frames(1)


## Высота прыжка с места при зажатой кнопке (или отпущенной через release_after кадров)
func jump_height_now(release_after: int) -> float:
	var player: CharacterBody2D = add_player(Vector2(100, 308))
	await frames(10)
	var start_y: float = player.position.y
	var highest: float = start_y
	Input.action_press("jump")
	for i in frames_for(2.0):
		await physics_frame
		if i == release_after:
			Input.action_release("jump")
		highest = minf(highest, player.position.y)
	Input.action_release("jump")
	player.queue_free()
	await frames(1)
	return start_y - highest


## Отпустил кнопку сразу — прыжок заметно ниже полного
func test_short_jump() -> void:
	print("Короткий прыжок")
	var full: float = await jump_height_now(100000)
	var short: float = await jump_height_now(0)
	check(short < full * 0.6 and short > 4.0,
			"отпустил сразу: %.1f px, зажал: %.1f px" % [short, full])


## Нажал прыжок чуть раньше приземления — прыжок срабатывает; слишком рано — нет
func test_jump_buffer() -> void:
	print("Буфер прыжка")
	# Падаем с 40 px, жмём, когда до земли ~8 px (меньше jump_buffer_time полёта)
	var player: CharacterBody2D = add_player(Vector2(100, 268))
	while player.position.y < 300.0:
		await physics_frame
	Input.action_press("jump")
	var landed: bool = false
	var jumped: bool = false
	for i in frames_for(0.5):
		await physics_frame
		if player.is_on_floor():
			landed = true
		elif landed and player.position.y < 300.0:
			jumped = true
	Input.action_release("jump")
	check(jumped, "нажал за ~8 px до земли — прыгнул после приземления")
	player.queue_free()
	await frames(1)

	# Нажали на высоте 200 px — к приземлению нажатие уже забыто
	player = add_player(Vector2(100, 108))
	await physics_frame
	Input.action_press("jump")
	for i in frames_for(1.0):
		await physics_frame
	var rest_y: float = player.position.y
	await frames(frames_for(0.3))
	Input.action_release("jump")
	check(player.is_on_floor() and absf(player.position.y - rest_y) < 0.5 and absf(rest_y - 308.0) < 0.5,
			"нажал за 200 px до земли — после приземления стоит: y %.1f" % player.position.y)
	player.queue_free()
	await frames(1)


## Сбежал с края: в течение coyote_time ещё можно прыгнуть, позже — нет
func test_coyote() -> void:
	print("Прыжок после схода с края")
	# Уступ x 2500..2700, верх на y 220
	add_static(Vector2(2600, 236), Vector2(200, 32), false)
	for late: bool in [false, true]:
		var player: CharacterBody2D = add_player(Vector2(2660, 208))
		await frames(10)
		Input.action_press("move_right")
		while player.is_on_floor():
			await physics_frame
		# В воздухе: ждём 1 кадр (успел) или дольше coyote_time (опоздал)
		var wait: int = 1
		if late:
			wait = frames_for(player.coyote_time) + 2
		await frames(wait)
		var before_y: float = player.position.y
		Input.action_press("jump")
		await frames(5)
		Input.action_release("jump")
		Input.action_release("move_right")
		var rose: bool = player.position.y < before_y - 5.0
		if late:
			check(not rose, "опоздал на %d кадр. — прыжка нет" % wait)
		else:
			check(rose, "через кадр после края — прыгнул")
		player.queue_free()
		await frames(1)


## С птицей и зажатой кнопкой падение не быстрее glide_fall_speed, как раньше
func test_glide() -> void:
	print("Планирование")
	game_state.add_bonus(&"glide", 10.0)
	var player: CharacterBody2D = add_player(Vector2(100, 308))
	await frames(10)
	Input.action_press("jump")
	var fastest: float = 0.0
	var air_frames: int = 0
	for i in frames_for(1.5):
		await physics_frame
		if not player.is_on_floor():
			air_frames += 1
			fastest = maxf(fastest, player.velocity.y)
	Input.action_release("jump")
	game_state.clear_bonuses()
	check(fastest <= player.glide_fall_speed + 0.01 and air_frames > frames_for(1.0),
			"падает не быстрее %.0f px/с (было %.1f), в воздухе %d кадр." \
			% [player.glide_fall_speed, fastest, air_frames])
	player.queue_free()
	await frames(1)


## Роняем героя на неподвижного врага с разных высот и сдвигов: всегда топот, ни разу не урон
func test_stomps(path: String) -> void:
	print("Топот: ", path.get_file())
	var stomps: int = 0
	var misses: Array[String] = []
	for height: int in [4, 16, 40, 80, 160, 240, 320]:
		for dx: int in [-14, -7, 0, 7, 14]:
			game_state.reset_lives()
			var enemy: Node2D = load(path).instantiate()
			# Враг стоит на месте, чтобы мерить только топот
			for key: String in ["speed_ratio", "patrol_distance", "wave_amplitude", "hover_height",
					"detect_radius", "speed_spread", "floor_snap_distance"]:
				if key in enemy:
					enemy.set(key, 0.0)
			enemy.position = Vector2(400, 260)
			world.add_child(enemy)
			await physics_frame
			var half: float = enemy.get_node("CollisionShape2D").shape.size.y / 2.0
			# Низ героя на height пикселей выше верха врага (герой высотой 24)
			var player: CharacterBody2D = add_player(Vector2(400 + dx, enemy.position.y - half - 12 - height))
			var result: String = "мимо"
			for i in frames_for(2.0):
				await physics_frame
				if enemy.dead:
					result = "топот"
					break
				if game_state.lives < 3:
					result = "урон"
					break
			if result == "топот":
				stomps += 1
			else:
				misses.append("%s: высота %d, сдвиг %d" % [result, height, dx])
			player.queue_free()
			enemy.queue_free()
			await frames(1)
	check(misses.is_empty(), "топот %d из 35 %s" % [stomps, misses])


## Сорока пикирует на стоящего героя — касание не проскакивает
func test_magpie_dive() -> void:
	print("Пике сороки")
	var hits: int = 0
	for dx: int in [-60, -30, 0, 30, 60]:
		game_state.reset_lives()
		var player: CharacterBody2D = add_player(Vector2(600, 308))
		var magpie: Node2D = load("res://characters/enemies/magpie/magpie.tscn").instantiate()
		magpie.position = Vector2(600 + dx, 240)
		world.add_child(magpie)
		for i in frames_for(3.0):
			await physics_frame
			if game_state.lives < 3:
				hits += 1
				break
		player.queue_free()
		magpie.queue_free()
		await frames(1)
	check(hits == 5, "урон в %d из 5 пике" % hits)


## Сорока целится с упреждением: достаёт и героя, бегущего под ней
func test_magpie_dive_running() -> void:
	print("Пике сороки на бегущего героя")
	var hits: int = 0
	Input.action_press("move_right")
	for dx: int in [0, 30, 60, 90, 120]:
		game_state.reset_lives()
		var player: CharacterBody2D = add_player(Vector2(300, 308))
		var magpie: Node2D = load("res://characters/enemies/magpie/magpie.tscn").instantiate()
		magpie.position = Vector2(600 + dx, 240)
		world.add_child(magpie)
		for i in frames_for(3.0):
			await physics_frame
			if game_state.lives < 3:
				hits += 1
				break
		player.queue_free()
		magpie.queue_free()
		await frames(1)
	Input.action_release("move_right")
	check(hits == 5, "урон в %d из 5 пике" % hits)


## Падение с большой высоты на одностороннюю платформу (как у тайлов, 6 px) — не проваливается
func test_one_way_platform() -> void:
	print("Односторонняя платформа")
	add_static(Vector2(800, 203), Vector2(64, 6), true)
	var player: CharacterBody2D = add_player(Vector2(800, -200))
	await frames(frames_for(3.0))
	# Верх платформы 200, середина героя на 12 выше
	check(player.is_on_floor() and absf(player.position.y - 188.0) < 0.5,
			"стоит на платформе после падения с 400 px: y %.1f" % player.position.y)
	player.queue_free()
	await frames(1)
