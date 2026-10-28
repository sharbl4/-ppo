extends SceneTree

## Тест люка со Степанычем. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_manhole.gd [-- 1.4]
## Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var world: Node2D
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
	game_state_node.reset_game()
	world = Node2D.new()
	root.add_child(world)
	# Земля x 0..96 и 160..256, верх на y 320. Между ними дыра в 4 тайла (как у люка по умолчанию)
	add_ground(Vector2(48, 336), Vector2(96, 32))
	add_ground(Vector2(208, 336), Vector2(96, 32))

	await test_cycle()
	await test_stand_and_fall()
	await test_no_close_on_player()
	for width: int in [3, 4]:
		await test_run_into_hole(width)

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


## Люк над дырой: 1 с закрыт, 1 с открыт
func add_manhole() -> Node2D:
	var manhole: Node2D = load("res://objects/hazards/manhole.tscn").instantiate()
	manhole.set("up_time", 1.0)
	manhole.set("down_time", 1.0)
	manhole.set("warn_time", 0.2)
	manhole.position = Vector2(96, 320)
	world.add_child(manhole)
	return manhole


func add_player(pos: Vector2) -> CharacterBody2D:
	var player: CharacterBody2D = load("res://characters/player/player.tscn").instantiate()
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
	await seconds(0.5)
	check(manhole.closed and not lid.disabled, "0.5 с: закрыт, крышка твёрдая")
	await seconds(1.0)
	check(not manhole.closed and lid.disabled, "1.5 с: открыт, крышки нет")
	await seconds(1.0)
	check(manhole.closed and not lid.disabled, "2.5 с: снова закрыт")
	manhole.queue_free()
	await frames(1)


## По закрытому люку можно стоять, открылся — герой падает
func test_stand_and_fall() -> void:
	print("Герой на люке")
	var manhole: Node2D = add_manhole()
	var player: CharacterBody2D = add_player(Vector2(128, 300))
	await seconds(0.5)
	check(player.is_on_floor() and absf(player.position.y - 308.0) < 1.0,
			"стоит на закрытом люке: y %.1f" % player.position.y)
	await seconds(1.0)
	check(player.position.y > 340.0, "люк открылся — упал в дыру: y %.0f" % player.position.y)
	player.queue_free()
	manhole.queue_free()
	await frames(1)


## Герой в дыре — люк не закрывается, пока он не уйдёт
func test_no_close_on_player() -> void:
	print("Люк не закрывается на герое")
	var manhole: Node2D = add_manhole()
	await seconds(1.2)
	check(not manhole.closed, "1.2 с: открыт")
	# Герой висит в дыре на уровне крышки (без гравитации)
	var player: CharacterBody2D = add_player(Vector2(128, 324))
	player.set("gravity", 0.0)
	await seconds(1.0)
	check(not manhole.closed, "2.2 с: по времени пора закрыть, но герой в дыре — открыт")
	check(absf(player.position.y - 324.0) < 0.5 and absf(player.position.x - 128.0) < 0.5,
			"героя не вытолкнуло: (%.1f, %.1f)" % [player.position.x, player.position.y])
	# Герой ушёл вниз — люк закрывается
	player.position = Vector2(128, 400)
	await frames(3)
	check(manhole.closed, "герой ушёл — люк закрылся")
	player.queue_free()
	manhole.queue_free()
	await frames(1)


## Открытый люк: бегущий без прыжка герой (и с кофе) падает в дыру, а не проскакивает.
## Пробуем несколько начальных сдвигов, чтобы край попадал на разные места кадра
func test_run_into_hole(width: int) -> void:
	print("Бег по открытому люку в %d тайл." % width)
	var game_state: Node = root.get_node("GameState")
	# Отдельная земля: x 400..600, дыра, дальше земля до 900
	var hole_x: float = 600.0
	var left_ground: StaticBody2D = add_ground(Vector2(500, 336), Vector2(200, 32))
	var right_x: float = hole_x + width * 16.0
	var right_ground: StaticBody2D = add_ground(Vector2((right_x + 900.0) / 2.0, 336), Vector2(900.0 - right_x, 32))
	var manhole: Node2D = load("res://objects/hazards/manhole.tscn").instantiate()
	manhole.set("width_tiles", width)
	# Без «высунут»: люк всё время открыт
	manhole.set("up_time", 0.0)
	manhole.position = Vector2(hole_x, 320)
	world.add_child(manhole)
	for coffee: bool in [false, true]:
		var fell: int = 0
		for shift in 5:
			if coffee:
				game_state.add_bonus(&"coffee", 100.0)
			var player: CharacterBody2D = add_player(Vector2(420 + shift * 1.3, 308))
			await physics_frame
			Input.action_press("move_right")
			for i in frames_for(1.5):
				await physics_frame
				if player.position.y > 340.0:
					fell += 1
					break
			Input.action_release("move_right")
			game_state.clear_bonuses()
			player.queue_free()
			await frames(1)
		var with: String = "с кофе" if coffee else "без кофе"
		check(fell == 5, "%s: упал %d из 5" % [with, fell])
	manhole.queue_free()
	left_ground.queue_free()
	right_ground.queue_free()
	await frames(1)
