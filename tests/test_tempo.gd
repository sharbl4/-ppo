extends SceneTree

## Тест темпа мира: мобы, люди и транспорт движутся со скоростью
## «доля × скорость героя» (Tempo.HERO_SPEED — её берём у героя: class_name здесь нельзя).
## Мерим настоящее движение в пикселях за игровую секунду. Плюс: транспорт в середине
## пути не быстрее героя, волна вороны нужной длины, отскок от едущего самоката. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_tempo.gd [-- 1.6]
## Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var world: Node2D
var game_state: Node
# Скорость героя (= Tempo.HERO_SPEED)
var hero_speed: float = 0.0
var save_store: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	game_state = root.get_node("GameState")
	save_store = root.get_node("SaveStore")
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
	shape.shape.size = Vector2(20000, 32)
	body.add_child(shape)
	body.position = Vector2(0, 336)
	world.add_child(body)
	var player: Node = load("res://characters/player/player.tscn").instantiate()
	hero_speed = player.speed
	player.free()
	print("Скорость героя ", hero_speed)

	await test_walker("res://characters/enemies/pigeon/pigeon.tscn", "Голубь", "speed_ratio", Vector2(0, 300),
			{"patrol_distance": 5000.0, "speed_spread": 0.0})
	await test_walker("res://characters/enemies/scooter/scooter.tscn", "Самокат", "speed_ratio", Vector2(0, 300),
			{"start_direction": 1})
	await test_walker("res://characters/enemies/tourist/tourist.tscn", "Турист", "speed_ratio", Vector2(0, 300),
			{"patrol_distance": 5000.0, "photo_interval_min": 100.0, "photo_interval_max": 100.0})
	await test_crow()
	await test_magpie()
	await test_transport()
	await test_bounce_on_moving_scooter()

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


func add_scene(path: String, pos: Vector2, props: Dictionary = {}) -> Node2D:
	var node: Node2D = load(path).instantiate()
	for key: String in props:
		node.set(key, props[key])
	node.position = pos
	world.add_child(node)
	return node


## Скорость близка к ожидаемой (в пределах 2%)
func close(measured: float, expected: float) -> bool:
	return absf(measured - expected) <= expected * 0.02 + 0.5


## Наземный: идёт по прямой секунду игрового времени, мерим px/с
func test_walker(path: String, title: String, ratio_key: String, pos: Vector2, props: Dictionary) -> void:
	print(title)
	var node: Node2D = add_scene(path, pos, props)
	# Голубь и турист встают в случайную точку патруля: с патрулём в 5000 px — за краем
	# земли, и луч стены разворачивает их о её торец. Ставим обратно в pos
	node.position.x = pos.x
	await frames(3)
	var start: float = node.position.x
	await frames(frames_for(1.0))
	var measured: float = absf(node.position.x - start)
	var ratio: float = node.get(ratio_key)
	check(close(measured, ratio * hero_speed),
			"%.0f px/с = %.2f × %.0f (ждём %.0f)" % [measured, ratio, hero_speed, ratio * hero_speed])
	node.queue_free()
	await frames(1)


func test_crow() -> void:
	print("Ворона")
	var crow: Node2D = add_scene("res://characters/enemies/crow/crow.tscn", Vector2(0, 200), {"patrol_distance": 5000.0})
	await frames(1)
	# Волна: где по x вершины (самые высокие точки)
	var start_x: float = crow.position.x
	var tops: Array[float] = []
	var previous_y: float = crow.position.y
	var rising: bool = false
	for i in frames_for(4.0):
		await physics_frame
		var y: float = crow.position.y
		# y уменьшается — летим вверх; перестал уменьшаться — вершина
		if y < previous_y:
			rising = true
		elif rising:
			tops.append(crow.position.x)
			rising = false
		previous_y = y
	var measured: float = absf(crow.position.x - start_x) / 4.0
	var ratio: float = crow.get("speed_ratio")
	check(close(measured, ratio * hero_speed),
			"%.0f px/с = %.2f × %.0f (ждём %.0f)" % [measured, ratio, hero_speed, ratio * hero_speed])
	var wave_length: float = crow.get("wave_length")
	var ok: bool = tops.size() >= 2
	for i in range(1, tops.size()):
		ok = ok and absf(absf(tops[i] - tops[i - 1]) - wave_length) <= 4.0
	check(ok, "длина волны %.0f px (вершины по x: %s)" % [wave_length, tops])
	crow.queue_free()
	await frames(1)


func test_magpie() -> void:
	print("Сорока")
	var magpie: Node2D = add_scene("res://characters/enemies/magpie/magpie.tscn", Vector2(0, 150), {"detect_radius": 200.0})
	var player: CharacterBody2D = add_scene("res://characters/player/player.tscn", Vector2(0, 300), {"fall_limit_y": 100000.0})
	# Путь и число кадров в пике (состояние 1) и возврате (2). Кадр смены состояния
	# не считаем: в нём часть шага — от прошлого состояния
	var distance: Dictionary = {1: 0.0, 2: 0.0}
	var steps: Dictionary = {1: 0, 2: 0}
	var last: Vector2 = magpie.position
	var last_state: int = 0
	for i in frames_for(3.0):
		await physics_frame
		var state: int = magpie.get("state")
		if state == last_state and distance.has(state):
			distance[state] += magpie.position.distance_to(last)
			steps[state] += 1
		last = magpie.position
		last_state = state
	var per_second: float = Engine.physics_ticks_per_second / Engine.time_scale
	var dive_measured: float = distance[1] / maxi(steps[1], 1) * per_second
	var back_measured: float = distance[2] / maxi(steps[2], 1) * per_second
	var dive: float = magpie.get("dive_speed_ratio") * hero_speed
	var back: float = magpie.get("return_speed_ratio") * hero_speed
	check(close(dive_measured, dive), "пике %.0f px/с (ждём %.0f)" % [dive_measured, dive])
	check(close(back_measured, back), "возврат %.0f px/с (ждём %.0f)" % [back_measured, back])
	player.queue_free()
	magpie.queue_free()
	game_state.reset_game()
	await frames(1)


func test_transport() -> void:
	print("Транспорт (ГАЗель, 300 px)")
	var bus: Node2D = add_scene("res://objects/platforms/gazelle.tscn", Vector2(0, 200), {"offset": Vector2(300, 0)})
	await frames(1)
	var travel_time: float = bus.get("travel_time")
	var average: float = 300.0 / travel_time
	var ratio: float = bus.get("speed_ratio")
	check(close(average, ratio * hero_speed),
			"средняя %.0f px/с = %.2f × %.0f (путь за %.2f с)" % [average, ratio, hero_speed, travel_time])
	var fastest: float = 0.0
	var last_x: float = bus.position.x
	for i in frames_for(travel_time):
		await physics_frame
		fastest = maxf(fastest, absf(bus.position.x - last_x) * Engine.physics_ticks_per_second / Engine.time_scale)
		last_x = bus.position.x
	check(fastest <= hero_speed, "в середине пути %.0f px/с — не быстрее героя (%.0f)" % [fastest, hero_speed])
	bus.queue_free()
	await frames(1)


## Герой падает на едущий самокат: отскок, самокат сломан, жизнь на месте
func test_bounce_on_moving_scooter() -> void:
	print("Отскок от едущего самоката")
	game_state.reset_lives()
	var scooter: Node2D = add_scene("res://characters/enemies/scooter/scooter.tscn", Vector2(0, 300), {"start_direction": 1})
	await frames(3)
	# Герой над самокатом с поправкой на его ход, пока падает
	var player: CharacterBody2D = add_scene("res://characters/player/player.tscn",
			Vector2(scooter.position.x + 20.0, 240), {"fall_limit_y": 100000.0})
	var bounced: bool = false
	for i in frames_for(2.0):
		await physics_frame
		if player.velocity.y < -150.0:
			bounced = true
	check(bounced, "отскочил")
	# Сломанный самокат удаляется сам, когда части упадут
	check(not is_instance_valid(scooter) or scooter.dead, "самокат сломан")
	check(game_state.lives == game_state.MAX_LIVES, "жизни на месте: %d" % game_state.lives)
	player.queue_free()
	if is_instance_valid(scooter):
		scooter.queue_free()
	await frames(1)
