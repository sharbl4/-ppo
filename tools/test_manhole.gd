extends SceneTree

# Тест люка со Степанычем. Запуск:
#   timeout 90 <godot> --headless --path . -s tools/test_manhole.gd
# Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
# class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

var failed: int = 0
var world: Node2D


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.get_node("GameState").reset_game()
	world = Node2D.new()
	root.add_child(world)
	# Земля x 0..96 и 128..224, верх на y 320. Между ними дыра в 2 тайла
	add_ground(Vector2(48, 336), Vector2(96, 32))
	add_ground(Vector2(176, 336), Vector2(96, 32))

	await test_cycle()
	await test_stand_and_fall()
	await test_no_close_on_player()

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


func add_ground(center: Vector2, size: Vector2) -> void:
	var ground: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = size
	ground.add_child(shape)
	ground.position = center
	world.add_child(ground)


## Люк над дырой: 1 с закрыт, 1 с открыт
func add_manhole() -> Node2D:
	var manhole: Node2D = load("res://objects/manhole.tscn").instantiate()
	manhole.set("up_time", 1.0)
	manhole.set("down_time", 1.0)
	manhole.set("warn_time", 0.2)
	manhole.position = Vector2(96, 320)
	world.add_child(manhole)
	return manhole


func add_player(pos: Vector2) -> CharacterBody2D:
	var player: CharacterBody2D = load("res://player/player.tscn").instantiate()
	player.position = pos
	# Падение в дыру не должно отправлять на старт — смотрим, куда он упал
	player.set("fall_limit_y", 100000.0)
	world.add_child(player)
	return player


## Цикл: закрыт, открыт, снова закрыт; коллизия крышки совпадает с состоянием
func test_cycle() -> void:
	print("Цикл люка")
	var manhole: Node2D = add_manhole()
	var lid: CollisionShape2D = manhole.get_node("Lid/CollisionShape2D")
	await frames(30)
	check(manhole.closed and not lid.disabled, "0.5 с: закрыт, крышка твёрдая")
	await frames(60)
	check(not manhole.closed and lid.disabled, "1.5 с: открыт, крышки нет")
	await frames(60)
	check(manhole.closed and not lid.disabled, "2.5 с: снова закрыт")
	manhole.queue_free()
	await frames(1)


## По закрытому люку можно стоять, открылся — герой падает
func test_stand_and_fall() -> void:
	print("Герой на люке")
	var manhole: Node2D = add_manhole()
	var player: CharacterBody2D = add_player(Vector2(112, 300))
	await frames(30)
	check(player.is_on_floor() and absf(player.position.y - 308.0) < 1.0,
			"стоит на закрытом люке: y %.1f" % player.position.y)
	await frames(60)
	check(player.position.y > 340.0, "люк открылся — упал в дыру: y %.0f" % player.position.y)
	player.queue_free()
	manhole.queue_free()
	await frames(1)


## Герой в дыре — люк не закрывается, пока он не уйдёт
func test_no_close_on_player() -> void:
	print("Люк не закрывается на герое")
	var manhole: Node2D = add_manhole()
	await frames(70)
	check(not manhole.closed, "1.2 с: открыт")
	# Герой висит в дыре на уровне крышки (без гравитации)
	var player: CharacterBody2D = add_player(Vector2(112, 324))
	player.set("gravity", 0.0)
	await frames(60)
	check(not manhole.closed, "2.2 с: по времени пора закрыть, но герой в дыре — открыт")
	check(absf(player.position.y - 324.0) < 0.5 and absf(player.position.x - 112.0) < 0.5,
			"героя не вытолкнуло: (%.1f, %.1f)" % [player.position.x, player.position.y])
	# Герой ушёл вниз — люк закрывается
	player.position = Vector2(112, 400)
	await frames(3)
	check(manhole.closed, "герой ушёл — люк закрылся")
	player.queue_free()
	manhole.queue_free()
	await frames(1)
