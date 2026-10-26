extends SceneTree

# Тест процедурных анимаций: картинка двигается, а физика и хитбоксы — нет.
# Герой разворачивается по бегу (и не разворачивается при отбросе), сжимается
# при прыжке и приземлении и возвращается к норме, пыль появляется и удаляется сама.
# Запуск:
#   timeout 90 <godot> --headless --path . -s tools/test_anim.gd [-- 1.6]
# Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
# Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
# class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

const DUST_PATH: String = "res://objects/effects/dust.tscn"

var failed: int = 0
var world: Node2D
var game_state: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	game_state = root.get_node("GameState")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		game_state.game_speed = float(args[0])
	Engine.time_scale = game_state.game_speed
	print("Скорость игры ", game_state.game_speed)
	game_state.reset_game()
	world = Node2D.new()
	root.add_child(world)
	# Длинная земля, верх на y 320
	add_static(Vector2(0, 336), Vector2(4000, 32))

	await test_hero_run_and_turn()
	await test_hero_jump_and_land()
	await test_hero_knockback()
	await test_hero_glide()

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
	# Картинка (Pose) обновляется в _process — дождёмся и его
	await process_frame


## Сколько физических кадров идёт sec игровых секунд при текущей скорости
func frames_for(sec: float) -> int:
	return roundi(sec * Engine.physics_ticks_per_second / Engine.time_scale)


func add_static(center: Vector2, size: Vector2) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = center
	world.add_child(body)


func add_player(pos: Vector2) -> CharacterBody2D:
	var player: CharacterBody2D = load("res://player/player.tscn").instantiate()
	player.position = pos
	player.set("fall_limit_y", 100000.0)
	world.add_child(player)
	return player


## Сколько облачков пыли сейчас в мире
func dust_count() -> int:
	var count: int = 0
	for child in world.get_children():
		if child.scene_file_path == DUST_PATH:
			count += 1
	return count


## Хитбокс на месте: форма коллизии не сдвинута, не повёрнута и того же размера
func shape_untouched(node: Node, size: Vector2) -> bool:
	var shape: CollisionShape2D = node.get_node("CollisionShape2D")
	return shape.transform == Transform2D.IDENTITY and shape.shape.size == size


func test_hero_run_and_turn() -> void:
	print("Герой: бег и разворот")
	var player: CharacterBody2D = add_player(Vector2(0, 300))
	var body: Node2D = player.get_node("Body")
	var pose: Node2D = player.get_node("Body/Pose")
	await frames(10)
	Input.action_press("move_right")
	var max_bob: float = 0.0
	for i in frames_for(0.6):
		await physics_frame
		await process_frame
		max_bob = maxf(max_bob, -pose.position.y + pose.get("base_position").y)
	check(body.scale.x == 1.0, "бежит вправо — смотрит вправо")
	check(max_bob >= 1.0, "на бегу картинка подпрыгивает (до %.1f px)" % max_bob)
	check(pose.rotation > 0.0, "на бегу наклон вперёд (%.1f°)" % rad_to_deg(pose.rotation))
	Input.action_release("move_right")
	Input.action_press("move_left")
	await frames(2)
	Input.action_release("move_left")
	check(body.scale.x == -1.0, "бежит влево — развернулся")
	check(dust_count() > 0, "пыль при развороте на бегу")
	await frames(frames_for(0.8))
	check(dust_count() == 0, "пыль удалилась сама")
	check(absf(pose.rotation) < 0.01 and absf(pose.position.y - pose.get("base_position").y) < 0.01,
			"стоит — без наклона и подпрыгивания")
	check(shape_untouched(player, Vector2(16, 24)), "хитбокс героя не тронут")
	player.queue_free()
	await frames(1)


func test_hero_jump_and_land() -> void:
	print("Герой: прыжок и приземление")
	var player: CharacterBody2D = add_player(Vector2(0, 300))
	var pose: Node2D = player.get_node("Body/Pose")
	await frames(10)
	Input.action_press("jump")
	# Ждём отрыва от земли
	for i in 5:
		await physics_frame
		if player.velocity.y < 0.0:
			break
	await process_frame
	check(pose.scale.y > 1.05, "в прыжке растянут (%.2f)" % pose.scale.y)
	# Ждём приземления и ловим сжатие и пыль
	var min_scale_y: float = 9.0
	var max_dust: int = 0
	var landed: bool = false
	for i in frames_for(1.5):
		await physics_frame
		await process_frame
		if player.is_on_floor() and player.velocity.y >= 0.0:
			landed = true
		if landed:
			min_scale_y = minf(min_scale_y, pose.scale.y)
			max_dust = maxi(max_dust, dust_count())
	Input.action_release("jump")
	check(min_scale_y < 0.9, "при приземлении сжат (%.2f)" % min_scale_y)
	check(max_dust > 0, "пыль при приземлении")
	check(pose.scale.distance_to(Vector2.ONE) < 0.02, "через секунду снова как был (%s)" % pose.scale)
	check(shape_untouched(player, Vector2(16, 24)), "хитбокс героя не тронут")
	player.queue_free()
	await frames(frames_for(0.8))


func test_hero_knockback() -> void:
	print("Герой: отброс от врага")
	var player: CharacterBody2D = add_player(Vector2(0, 300))
	var body: Node2D = player.get_node("Body")
	var pose: Node2D = player.get_node("Body/Pose")
	await frames(10)
	# Враг справа, герой смотрит вправо — отлетает влево, но смотрит на врага
	player.call("hit_by_enemy", 20.0)
	var always_facing_enemy: bool = true
	for i in frames_for(player.get("knockback_time")) - 1:
		await physics_frame
		await process_frame
		if body.scale.x != 1.0:
			always_facing_enemy = false
	check(player.velocity.x < 0.0 or player.global_position.x < 0.0, "отлетел влево")
	check(always_facing_enemy, "при отбросе смотрит на врага")
	check(pose.rotation < 0.0, "при отбросе откинулся назад (%.1f°)" % rad_to_deg(pose.rotation))
	# Враг слева — смотрит влево
	await frames(frames_for(1.0))
	player.call("hit_by_enemy", player.global_position.x - 20.0)
	await frames(2)
	check(body.scale.x == -1.0, "враг слева — смотрит влево")
	player.queue_free()
	await frames(1)


func test_hero_glide() -> void:
	print("Герой: планирование")
	game_state.add_bonus(&"glide", 100.0)
	var player: CharacterBody2D = add_player(Vector2(0, 300))
	var pose: Node2D = player.get_node("Body/Pose")
	await frames(10)
	Input.action_press("move_right")
	Input.action_press("jump")
	var glided: bool = false
	var tilt_ok: bool = false
	for i in frames_for(1.5):
		await physics_frame
		await process_frame
		if player.get("gliding"):
			glided = true
			tilt_ok = pose.rotation > deg_to_rad(5.0) and pose.scale.x > 1.0
	Input.action_release("jump")
	Input.action_release("move_right")
	check(glided, "планировал")
	check(tilt_ok, "при планировании — наклон вперёд и растяжка вширь")
	check(shape_untouched(player, Vector2(16, 24)), "хитбокс героя не тронут")
	game_state.clear_bonuses()
	player.queue_free()
	await frames(1)
