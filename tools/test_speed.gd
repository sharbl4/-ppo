extends SceneTree

# Тест темпа игры: при ускорении (game_speed) прыжок такой, как считает
# проверка уровня, топот и касания врагов не проскакивают, платформы держат. Запуск:
#   timeout 90 <godot> --headless --path . -s tools/test_speed.gd [-- 1.4]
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
	for path in ["res://enemies/pigeon.tscn", "res://enemies/crow.tscn", "res://enemies/magpie.tscn"]:
		await test_stomps(path)
	await test_magpie_dive()
	await test_magpie_dive_running()
	await test_one_way_platform()

	print("Итого провалов: ", failed)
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
	var player: CharacterBody2D = load("res://player/player.tscn").instantiate()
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
	var start_y: float = player.position.y
	var highest: float = start_y
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	for i in frames_for(2.0):
		await physics_frame
		highest = minf(highest, player.position.y)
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
	await physics_frame
	Input.action_release("jump")
	var left_floor: bool = false
	for i in frames_for(3.0):
		await physics_frame
		if not player.is_on_floor():
			left_floor = true
		elif left_floor:
			break
	Input.action_release("move_right")
	var distance: float = player.position.x - start_x
	# Приземление ловится с точностью до кадра: допускаем один шаг бега
	check(absf(distance - expected) <= player.speed * dt + 0.5,
			"дальность %.1f px, проверка уровня считает %.1f" % [distance, expected])
	player.queue_free()
	await frames(1)


## Роняем героя на неподвижного врага с разных высот и сдвигов: всегда топот, ни разу не урон
func test_stomps(path: String) -> void:
	print("Топот: ", path.get_file())
	var stomps: int = 0
	var misses: Array[String] = []
	for height in [4, 16, 40, 80, 160, 240, 320]:
		for dx in [-14, -7, 0, 7, 14]:
			game_state.reset_lives()
			var enemy: Node2D = load(path).instantiate()
			# Враг стоит на месте, чтобы мерить только топот
			for key in ["speed", "patrol_distance", "wave_amplitude", "hover_height",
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
	for dx in [-60, -30, 0, 30, 60]:
		game_state.reset_lives()
		var player: CharacterBody2D = add_player(Vector2(600, 308))
		var magpie: Node2D = load("res://enemies/magpie.tscn").instantiate()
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
	for dx in [0, 30, 60, 90, 120]:
		game_state.reset_lives()
		var player: CharacterBody2D = add_player(Vector2(300, 308))
		var magpie: Node2D = load("res://enemies/magpie.tscn").instantiate()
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
