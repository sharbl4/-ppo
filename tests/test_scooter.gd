extends SceneTree

## Тест самоката (и туриста рядом с ним). Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_scooter.gd [-- 1.4]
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
	var game_state_node: Node = root.get_node("GameState")
	save_store = root.get_node("SaveStore")
	# Своё сохранение: герой отмечает подсказки (save.json), настоящее не трогаем
	save_store.save_path = user_dir.path("save.json")
	# Скорость игры из командной строки (-- 1.4), иначе по умолчанию из GameState
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		game_state_node.game_speed = float(args[0])
	Engine.time_scale = game_state_node.game_speed
	print("Скорость игры ", game_state_node.game_speed)
	game_state = game_state_node
	game_state.reset_game()
	world = Node2D.new()
	root.add_child(world)
	# Земля: x 0..320, верх на y 320
	add_ground(Vector2(160, 336), Vector2(320, 32))

	await test_turns_at_edges()
	await test_stomp_breaks()
	await test_side_hurts()
	await test_turns_at_tourist()
	await test_pigeon_passes_tourist()
	await test_stand_on_tourist()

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


func seconds(sec: float) -> void:
	await frames(frames_for(sec))


func add_ground(center: Vector2, size: Vector2) -> StaticBody2D:
	var ground: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = size
	ground.add_child(shape)
	ground.position = center
	world.add_child(ground)
	return ground


func add_scene(path: String, pos: Vector2, props: Dictionary = {}) -> Node2D:
	var node: Node2D = load(path).instantiate()
	for key: String in props:
		node.set(key, props[key])
	node.position = pos
	world.add_child(node)
	return node


## Самокат катается между краями земли и не падает
func test_turns_at_edges() -> void:
	print("Самокат разворачивается на краях")
	var scooter: Node2D = add_scene("res://characters/enemies/scooter/scooter.tscn", Vector2(160, 290), {"start_direction": 1})
	var turns: int = 0
	var last_direction: float = 1.0
	var min_x: float = 1000.0
	var max_x: float = -1000.0
	for i in frames_for(5.0):
		await physics_frame
		if scooter.direction != last_direction:
			turns += 1
			last_direction = scooter.direction
		min_x = minf(min_x, scooter.position.x)
		max_x = maxf(max_x, scooter.position.x)
	check(turns >= 2, "развернулся %d раз за 5 с" % turns)
	check(min_x >= 0.0 and max_x <= 320.0, "остался на земле: x %.0f..%.0f" % [min_x, max_x])
	check(absf(scooter.position.y - 310.0) < 0.5, "встал на землю: y %.1f (ждём 310)" % scooter.position.y)
	scooter.queue_free()
	await frames(1)


## Прыжок сверху: герой отскакивает, жизнь на месте, +5 очков, хитбокс выключен сразу,
## половинки и колёса разлетаются в обе стороны и падают, потом самоката нет
func test_stomp_breaks() -> void:
	print("Прыжок на самокат")
	game_state.reset_lives()
	var score_before: int = game_state.score
	var scooter: Node2D = add_scene("res://characters/enemies/scooter/scooter.tscn", Vector2(160, 310), {"speed_ratio": 0.0})
	var back_half: Node2D = scooter.get("back_half")
	var front_half: Node2D = scooter.get("front_half")
	var back_wheel: Node2D = scooter.get("back_wheel")
	var front_wheel: Node2D = scooter.get("front_wheel")
	var player: CharacterBody2D = add_scene("res://characters/player/player.tscn", Vector2(160, 270))
	player.velocity = Vector2(0, 100)
	var bounced: bool = false
	for i in frames_for(1.0):
		await physics_frame
		if player.velocity.y < -150.0:
			bounced = true
		if scooter.dead:
			break
	check(scooter.dead, "самокат сломан")
	# Хитбокс выключается отложенно — к следующему кадру
	await physics_frame
	check(scooter.get_node("CollisionShape2D").disabled and not scooter.monitoring,
			"хитбокс выключен сразу")
	check(game_state.score == score_before + 5, "+5 очков (было %d, стало %d)" % [score_before, game_state.score])
	await seconds(0.3)
	if player.velocity.y < -150.0:
		bounced = true
	check(bounced, "герой отскочил")
	# Задние части — назад от хода, передние — вперёд (самокат ехал влево)
	var x: float = scooter.global_position.x
	var dir: float = scooter.direction
	check((back_half.global_position.x - x) * dir < -5.0 and (front_half.global_position.x - x) * dir > 5.0,
			"половинки разлетелись в стороны (%.0f и %.0f от %.0f)"
			% [back_half.global_position.x, front_half.global_position.x, x])
	check((back_wheel.global_position.x - x) * dir < -5.0 and (front_wheel.global_position.x - x) * dir > 5.0,
			"колёса отскочили в стороны")
	check(absf(back_half.rotation) > 0.5 and absf(front_half.rotation) > 0.5, "половинки крутятся")
	check(not scooter.get_node("Body").visible, "целый самокат не виден")
	# Падают за экран, и самокат удаляется сам
	var gone: bool = false
	for i in frames_for(3.0):
		await physics_frame
		if not is_instance_valid(scooter):
			gone = true
			break
	check(gone, "части упали за экран, самокат удалён")
	check(game_state.lives == 3, "жизни не тронуты: %d" % game_state.lives)
	player.queue_free()
	await frames(1)


## Самокат наезжает сбоку: минус жизнь
func test_side_hurts() -> void:
	print("Самокат сбоку")
	game_state.reset_lives()
	var player: CharacterBody2D = add_scene("res://characters/player/player.tscn", Vector2(120, 308))
	var scooter: Node2D = add_scene("res://characters/enemies/scooter/scooter.tscn", Vector2(200, 310),
			{"start_direction": -1, "speed_ratio": 60.0 / 192.0})
	for i in frames_for(1.5):
		await physics_frame
	check(game_state.lives == 2, "снята одна жизнь: осталось %d" % game_state.lives)
	player.queue_free()
	scooter.queue_free()
	await frames(1)


## Турист, который стоит и не фотографирует (для тестов)
func add_still_tourist(x: float) -> Node2D:
	return add_scene("res://characters/enemies/tourist/tourist.tscn", Vector2(x, 290),
			{"patrol_distance": 0.0, "photo_interval_min": 100.0, "photo_interval_max": 100.0})


## Турист для самоката как стена
func test_turns_at_tourist() -> void:
	print("Самокат перед туристом")
	var tourist: Node2D = add_still_tourist(240)
	var scooter: Node2D = add_scene("res://characters/enemies/scooter/scooter.tscn", Vector2(160, 310), {"start_direction": 1})
	var max_x: float = 0.0
	for i in frames_for(2.0):
		await physics_frame
		max_x = maxf(max_x, scooter.position.x)
	# Турист шириной 14, самокат 24: вплотную — это x 221
	check(max_x < 221.0, "развернулся, не доехав до туриста: x до %.0f" % max_x)
	scooter.queue_free()
	tourist.queue_free()
	await frames(1)


## Голубь проходит сквозь туриста
func test_pigeon_passes_tourist() -> void:
	print("Голубь и турист")
	var tourist: Node2D = add_still_tourist(200)
	var pigeon: Node2D = add_scene("res://characters/enemies/pigeon/pigeon.tscn", Vector2(200, 311),
			{"patrol_distance": 60.0, "speed_ratio": 60.0 / 192.0, "speed_spread": 0.0})
	var min_x: float = 1000.0
	var max_x: float = -1000.0
	for i in frames_for(4.0):
		await physics_frame
		min_x = minf(min_x, pigeon.position.x)
		max_x = maxf(max_x, pigeon.position.x)
	check(min_x < 170.0 and max_x > 230.0, "голубь ходит по обе стороны туриста: x %.0f..%.0f" % [min_x, max_x])
	pigeon.queue_free()
	tourist.queue_free()
	await frames(1)


## На туриста можно встать
func test_stand_on_tourist() -> void:
	print("Герой на туристе")
	var tourist: Node2D = add_still_tourist(160)
	await frames(2)
	var player: CharacterBody2D = add_scene("res://characters/player/player.tscn", Vector2(160, 240))
	await seconds(1.5)
	# Верх туриста 320 - 28 = 292, середина героя на 12 выше
	check(player.is_on_floor() and absf(player.position.y - 280.0) < 1.0,
			"стоит на туристе: y %.1f (ждём 280)" % player.position.y)
	player.queue_free()
	tourist.queue_free()
	await frames(1)
