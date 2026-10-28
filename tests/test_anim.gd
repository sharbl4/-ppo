extends SceneTree

## Тест процедурных анимаций: картинка двигается, а физика и хитбоксы — нет.
## Герой разворачивается по бегу (и не разворачивается при отбросе), сжимается
## при прыжке и приземлении и возвращается к норме, пыль появляется и удаляется сама.
## Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_anim.gd [-- 1.6]
## Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().

const DUST_PATH: String = "res://objects/effects/dust.tscn"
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
	await test_pigeon()
	await test_crow()
	await test_magpie()
	await test_scooter()
	await test_tourist()
	await test_stepanych()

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
	var player: CharacterBody2D = load("res://characters/player/player.tscn").instantiate()
	player.position = pos
	player.set("fall_limit_y", 100000.0)
	world.add_child(player)
	return player


## Сколько облачков пыли сейчас в мире
func dust_count() -> int:
	var count: int = 0
	for child: Node in world.get_children():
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


## Поставить врага (или туриста) на землю и дать ему освоиться
func add_enemy(path: String, pos: Vector2) -> Node2D:
	var enemy: Node2D = load(path).instantiate()
	enemy.position = pos
	world.add_child(enemy)
	await frames(2)
	return enemy


## Лучи лежат в Body и не тронуты анимацией: те же, что в сцене
func rays_untouched(enemy: Node2D) -> bool:
	var fresh: Node = load(enemy.scene_file_path).instantiate()
	var ok: bool = true
	for ray: Node in enemy.get_node("Body").get_children():
		if ray is RayCast2D:
			var original: RayCast2D = fresh.get_node("Body/" + ray.name)
			ok = ok and ray.transform == original.transform 					and ray.target_position == original.target_position
	fresh.free()
	return ok


func test_pigeon() -> void:
	print("Голубь: кивает головой")
	var pigeon: Node2D = await add_enemy("res://characters/enemies/pigeon/pigeon.tscn", Vector2(0, 300))
	var head: Node2D = pigeon.get_node("Body/Pose/Placeholder/Head")
	var head_min: float = 99.0
	var head_max: float = -99.0
	for i in frames_for(1.0):
		await physics_frame
		await process_frame
		head_min = minf(head_min, head.position.x)
		head_max = maxf(head_max, head.position.x)
	check(head_max - head_min >= 1.0, "голова ходит вперёд-назад (%.1f px)" % (head_max - head_min))
	check(shape_untouched(pigeon, Vector2(24, 18)), "хитбокс голубя не тронут")
	check(rays_untouched(pigeon), "луч голубя не тронут")
	pigeon.queue_free()
	await frames(1)


func test_crow() -> void:
	print("Ворона: машет крыльями")
	var crow: Node2D = await add_enemy("res://characters/enemies/crow/crow.tscn", Vector2(0, 200))
	var wing: Node2D = crow.get_node("Body/Pose/Placeholder/Wing")
	var up: bool = false
	var down: bool = false
	for i in frames_for(1.0):
		await physics_frame
		await process_frame
		up = up or wing.scale.y > 0.8
		down = down or wing.scale.y < -0.8
	check(up and down, "крыло поднимается и опускается")
	check(shape_untouched(crow, Vector2(22, 12)), "хитбокс вороны не тронут")
	crow.queue_free()
	await frames(1)


func test_magpie() -> void:
	print("Сорока: в пике крылья прижаты")
	var magpie: Node2D = await add_enemy("res://characters/enemies/magpie/magpie.tscn", Vector2(0, 230))
	var wing: Node2D = magpie.get_node("Body/Pose/Placeholder/Wing")
	var pose: Node2D = magpie.get_node("Body/Pose")
	var flapped: bool = false
	for i in frames_for(0.5):
		await physics_frame
		await process_frame
		flapped = flapped or wing.scale.y < -0.8
	check(flapped, "пока висит — машет")
	# Герой внизу справа, ближе радиуса обнаружения (90) — сорока пикирует
	var player: CharacterBody2D = add_player(Vector2(30, 300))
	var dived: bool = false
	var folded: bool = true
	var max_tilt: float = 0.0
	for i in frames_for(1.0):
		await physics_frame
		await process_frame
		if magpie.get("state") == 1:
			dived = true
			# Первый кадр пике крыло ещё может быть раскрыто
			if pose.rotation > deg_to_rad(5.0):
				folded = folded and absf(wing.scale.y - magpie.get("dive_wing_scale")) < 0.01
			max_tilt = maxf(max_tilt, pose.rotation)
	check(dived, "пикировала")
	check(folded, "в пике крыло прижато")
	check(max_tilt > deg_to_rad(10.0), "в пике клювом вниз (%.0f°)" % rad_to_deg(max_tilt))
	check(shape_untouched(magpie, Vector2(22, 12)), "хитбокс сороки не тронут")
	player.queue_free()
	magpie.queue_free()
	game_state.reset_game()
	await frames(1)


func test_scooter() -> void:
	print("Самокат: колёса и наклон на развороте")
	# Короткая площадка: самокат доедет до края и развернётся
	add_static(Vector2(1000, 290), Vector2(96, 16))
	var scooter: Node2D = await add_enemy("res://characters/enemies/scooter/scooter.tscn", Vector2(1000, 260))
	var wheel: Node2D = scooter.get_node("Body/Pose/Placeholder/FrontWheel")
	var pose: Node2D = scooter.get_node("Body/Pose")
	var start_angle: float = wheel.rotation
	var kicked: bool = false
	for i in frames_for(2.0):
		await physics_frame
		await process_frame
		kicked = kicked or pose.rotation < -deg_to_rad(5.0)
	check(absf(wheel.rotation - start_angle) > 1.0, "колёса крутятся")
	check(kicked, "на развороте задирает нос")
	check(shape_untouched(scooter, Vector2(24, 20)), "хитбокс самоката не тронут")
	check(rays_untouched(scooter), "лучи самоката не тронуты")
	scooter.queue_free()
	await frames(1)


func test_tourist() -> void:
	print("Турист: переминается")
	var tourist: Node2D = await add_enemy("res://characters/enemies/tourist/tourist.tscn", Vector2(-400, 290))
	var pose: Node2D = tourist.get_node("Body/Pose")
	var leg: Node2D = tourist.get_node("Body/Pose/Placeholder/LeftLeg")
	var tilt_min: float = 9.0
	var tilt_max: float = -9.0
	var leg_up: bool = false
	for i in frames_for(3.0):
		await physics_frame
		await process_frame
		tilt_min = minf(tilt_min, pose.rotation)
		tilt_max = maxf(tilt_max, pose.rotation)
		leg_up = leg_up or leg.position.y < -0.5
	check(tilt_max > 0.01 and tilt_min < -0.01, "качается с ноги на ногу")
	check(leg_up, "приподнимает ногу")
	check(shape_untouched(tourist, Vector2(14, 28)), "хитбокс туриста не тронут")
	tourist.queue_free()
	await frames(1)


func test_stepanych() -> void:
	print("Степаныч: руки, голова, дрожь, нырок")
	var manhole: Node2D = load("res://objects/hazards/manhole.tscn").instantiate()
	manhole.position = Vector2(2000, 320)
	world.add_child(manhole)
	await frames(1)
	var stepanych: Node2D = manhole.get_node("Stepanych")
	var hand: Node2D = manhole.get_node("Stepanych/LeftHand")
	var head: Node2D = manhole.get_node("Stepanych/Pose/Placeholder/Head")
	var lid: CollisionShape2D = manhole.get_node("Lid/CollisionShape2D")
	var up_time: float = manhole.get("up_time")
	var warn_time: float = manhole.get("warn_time")
	var center_x: float = manhole.get("width") / 2.0
	var hand_moved: bool = false
	var head_moved: bool = false
	var shake_early: float = 0.0
	var shake_late: float = 0.0
	var hidden_in_time: bool = false
	var opened_at: int = -1
	for i in frames_for(up_time + 0.5):
		await physics_frame
		await process_frame
		var t: float = manhole.get("time")
		hand_moved = hand_moved or hand.position.y < -0.5
		head_moved = head_moved or absf(head.position.x) > 0.5
		var shake: float = absf(stepanych.position.x - center_x)
		if manhole.get("closed") and t > up_time - warn_time:
			if t < up_time - warn_time * 0.6:
				shake_early = maxf(shake_early, shake)
			elif t > up_time - warn_time * 0.3:
				shake_late = maxf(shake_late, shake)
		if not manhole.get("closed") and opened_at < 0:
			opened_at = i
		if opened_at >= 0 and i - opened_at > frames_for(manhole.get("pop_time")) + 1:
			hidden_in_time = not stepanych.visible
	check(hand_moved, "руки двигаются")
	check(head_moved, "голова оглядывается")
	check(shake_early > 0.5 and shake_late > shake_early,
			"дрожь к концу сильнее (%.1f → %.1f px)" % [shake_early, shake_late])
	check(hidden_in_time, "нырнул в люк за pop_time")
	check(lid.position == Vector2(center_x, 8.0) and lid.disabled, "крышка открыта и на месте")
	manhole.queue_free()
	await frames(1)
