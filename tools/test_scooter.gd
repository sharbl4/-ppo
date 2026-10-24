extends SceneTree

# Тест самоката (и туриста рядом с ним). Запуск:
#   timeout 90 <godot> --headless --path . -s tools/test_scooter.gd
# Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
# class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

var failed: int = 0
var world: Node2D
var game_state: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	game_state = root.get_node("GameState")
	game_state.reset_game()
	world = Node2D.new()
	root.add_child(world)
	# Земля: x 0..320, верх на y 320
	add_ground(Vector2(160, 336), Vector2(320, 32))

	await test_turns_at_edges()
	await test_stomp_bounces()
	await test_side_hurts()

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
	for key in props:
		node.set(key, props[key])
	node.position = pos
	world.add_child(node)
	return node


## Самокат катается между краями земли и не падает
func test_turns_at_edges() -> void:
	print("Самокат разворачивается на краях")
	var scooter: Node2D = add_scene("res://enemies/scooter.tscn", Vector2(160, 290), {"start_direction": 1})
	var turns: int = 0
	var last_direction: float = 1.0
	var min_x: float = 1000.0
	var max_x: float = -1000.0
	for i in 300:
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


## Прыжок сверху: герой отскакивает, жизнь на месте, самокат цел
func test_stomp_bounces() -> void:
	print("Прыжок на самокат")
	game_state.reset_lives()
	var scooter: Node2D = add_scene("res://enemies/scooter.tscn", Vector2(160, 310), {"speed": 0.0})
	var player: CharacterBody2D = add_scene("res://player/player.tscn", Vector2(160, 270))
	player.velocity = Vector2(0, 100)
	var bounced: bool = false
	for i in 120:
		await physics_frame
		if player.velocity.y < -150.0:
			bounced = true
	check(bounced, "герой отскочил")
	check(game_state.lives == 3, "жизни не тронуты: %d" % game_state.lives)
	check(not scooter.dead, "самокат цел")
	player.queue_free()
	scooter.queue_free()
	await frames(1)


## Самокат наезжает сбоку: минус жизнь
func test_side_hurts() -> void:
	print("Самокат сбоку")
	game_state.reset_lives()
	var player: CharacterBody2D = add_scene("res://player/player.tscn", Vector2(120, 308))
	var scooter: Node2D = add_scene("res://enemies/scooter.tscn", Vector2(200, 310),
			{"start_direction": -1, "speed": 60.0})
	for i in 90:
		await physics_frame
	check(game_state.lives == 2, "снята одна жизнь: осталось %d" % game_state.lives)
	player.queue_free()
	scooter.queue_free()
	await frames(1)
