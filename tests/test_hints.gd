extends SceneTree

## Тест обучающих подсказок (зоны objects/hint_zone, плашка ui/hint_panel):
## флаги в save.json (и чтение старого и испорченного сохранения), показ и скрытие
## по входу и выходу, закрытие по действию, выполненная зона молчит до перезапуска
## уровня, настройка «Показывать подсказки» и «Показать подсказки заново»,
## значки для телефона (с учётом левши) и ПК, каждое действие отмечается
## в настоящей игре (песочница). Запуск:
##   timeout 120 <godot> --headless --path . -s tests/test_hints.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const LEVEL: String = "res://levels/sandbox/level_sandbox.tscn"
# Точка на земле песочницы, где нет ни одной зоны
const NO_ZONE: Vector2 = Vector2(740, 300)
const HINT_HIDE_FRAMES: int = 150
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var game_state: Node
var player: CharacterBody2D
var panel: Control
var save_store: Node
var settings: Node
var progress: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	save_file = user_dir.path("save.json")
	game_state = root.get_node("GameState")
	save_store = root.get_node("SaveStore")
	settings = root.get_node("Settings")
	progress = root.get_node("Progress")
	save_store.save_path = save_file
	DirAccess.remove_absolute(save_file)
	write_save({})
	save_store.reload()

	test_save()
	await test_show_and_hide()
	await test_close_by_action()
	await test_setting()
	await test_icons()
	await test_actions()

	release_all()
	write_save({})
	save_store.reload()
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
	await process_frame


func write_save(data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(save_file, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func read_save() -> Dictionary:
	var file: FileAccess = FileAccess.open(save_file, FileAccess.READ)
	return JSON.parse_string(file.get_as_text())


func release_all() -> void:
	for action: String in ["move_left", "move_right", "jump"]:
		Input.action_release(action)


## Запустить песочницу заново (зоны — как после перезапуска уровня)
func load_level() -> void:
	release_all()
	# Проигрыш (если героя всё же сбили) ставит паузу — снимаем
	paused = false
	game_state.reset_game()
	change_scene_to_file(LEVEL)
	for i in 30:
		await physics_frame
		if game_state.timer_running and current_scene.has_node("Player"):
			break
	await frames(3)
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("HUD/HintPanel")
	panel.touch_icons = false


func zone(zone_name: String) -> Area2D:
	return current_scene.get_node("Hints/" + zone_name)


## Поставить героя в зону (на землю, чуть правее её левого края)
func stand_in(zone_name: String) -> void:
	await teleport(zone(zone_name).global_position + Vector2(24, -20))


func teleport(pos: Vector2) -> void:
	player.global_position = pos
	player.velocity = Vector2.ZERO
	# Зона замечает героя в физическом шаге, плашка проявляется за DURATION_NORMAL
	await frames(30)


## Плашка видна целиком с текстом зоны
func showing(zone_name: String) -> bool:
	var box: Control = panel.get_node("Center/Panel")
	return panel.is_showing() and panel.current_zone == zone(zone_name) \
			and box.visible and box.modulate.a > 0.99


## Плашка спрятана до конца
func hidden() -> bool:
	return not panel.is_showing() and not panel.get_node("Center/Panel").visible


func test_save() -> void:
	print("Флаги подсказок в save.json")
	write_save({"wallet_tokens": 5, "records": {"x": {"time": 1.0, "score": 2}}})
	save_store.reload()
	check(progress.hints_done.is_empty(), "старое сохранение без hints_done читается, флагов нет")
	var emitted: Array = []
	var on_done: Callable = func(action: StringName) -> void: emitted.append(action)
	progress.hint_done.connect(on_done)
	progress.mark_done(&"jump")
	progress.mark_done(&"jump")
	progress.hint_done.disconnect(on_done)
	check(emitted == [&"jump"], "mark_done сообщает о действии один раз")
	var data: Dictionary = read_save()
	check(data.get("hints_done", {}).get("jump") == true, "флаг jump записан в save.json")
	check(data.get("wallet_tokens") == 5.0 and data.has("records"), "кошелёк и рекорды не потерялись")

	write_save({"hints_done": {"jump": true, "token": "да", "coffee": 1, "run": false}})
	save_store.reload()
	check(progress.is_done(&"jump") and progress.hints_done.size() == 1,
			"испорченные флаги пропущены, верный прочитан")
	write_save({"hints_done": "сломано"})
	save_store.reload()
	check(progress.hints_done.is_empty(), "hints_done не словарь — флагов нет")

	write_save({"wallet_tokens": 9})
	save_store.reload()
	progress.mark_done(&"stomp")
	progress.reset_hints()
	data = read_save()
	check(data.get("hints_done", {}).is_empty() and data.get("wallet_tokens") == 9.0,
			"«показать заново» стирает только флаги подсказок")
	progress.mark_done(&"stomp")
	progress.reset()
	check(read_save().get("hints_done", {}).is_empty() and not progress.is_done(&"stomp"),
			"«сбросить прогресс» стирает и флаги подсказок")


func test_show_and_hide() -> void:
	print("Показ и скрытие по входу и выходу")
	progress.reset_hints()
	await load_level()
	await teleport(NO_ZONE)
	await frames(HINT_HIDE_FRAMES)
	check(hidden(), "вне зон плашки нет")
	await stand_in("HintJump")
	check(showing("HintJump"), "вошёл в зону прыжка — подсказка видна")
	check(panel.get_node("Center/Panel/Row/Label").text == "Прыгай через яму", "текст готовой подсказки")
	var box: Control = panel.get_node("Center/Panel")
	var timer: Control = current_scene.get_node("HUD/LevelTime")
	var pause: Control = current_scene.get_node("HUD/PauseButton")
	# Низ таймера — по сцене: в headless шрифт меряется выше, чем на экране
	check(box.get_global_rect().position.y >= timer.global_position.y + timer.offset_bottom - timer.offset_top,
			"плашка ниже таймера")
	check(not box.get_global_rect().intersects(pause.get_global_rect()), "плашка не задевает кнопку паузы")
	await teleport(NO_ZONE)
	check(showing("HintJump"), "после выхода есть время дочитать подсказку")
	await frames(HINT_HIDE_FRAMES)
	check(hidden(), "вышел — подсказка спряталась")

	# Одна подсказка за раз: из зоны в зону — плашка у новой
	await stand_in("HintCoffee")
	await stand_in("HintJump")
	check(showing("HintJump"), "перешёл в другую зону — показана её подсказка")
	await teleport(NO_ZONE)

	# Своя подсказка без действия: текст из поля text
	await stand_in("HintFinish")
	check(showing("HintFinish")
			and panel.get_node("Center/Panel/Row/Label").text == zone("HintFinish").text,
			"своя подсказка (CUSTOM) показывает свой текст")
	await teleport(NO_ZONE)


func test_close_by_action() -> void:
	print("Закрытие по действию")
	progress.reset_hints()
	await load_level()
	await stand_in("HintJump")
	check(showing("HintJump"), "подсказка прыжка видна")
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(30)
	check(progress.is_done(&"jump"), "прыжок отмечен")
	await frames(HINT_HIDE_FRAMES)
	check(hidden(), "после прыжка подсказка спряталась")
	check(read_save().get("hints_done", {}).get("jump") == true, "флаг прыжка на диске")
	await frames(60)

	# «Показать заново» прямо на уровне: эта зона молчит до перезапуска уровня
	progress.reset_hints()
	await frames(10)
	check(hidden(), "выполненная зона не открывается до перезапуска уровня")
	await teleport(NO_ZONE)
	await stand_in("HintJump")
	check(hidden(), "и после повторного входа")
	await load_level()
	await stand_in("HintJump")
	check(showing("HintJump"), "после перезапуска уровня подсказка снова видна")

	# Сделано раньше — подсказка не появляется вовсе (и на других уровнях)
	progress.mark_done(&"coffee")
	await stand_in("HintCoffee")
	await frames(HINT_HIDE_FRAMES)
	check(hidden(), "действие уже сделано — подсказки нет")
	await teleport(NO_ZONE)


func test_setting() -> void:
	print("Настройка «Показывать подсказки»")
	progress.reset_hints()
	await load_level()
	check(settings.get_value("show_hints") == true, "по умолчанию включено")
	await stand_in("HintJump")
	check(showing("HintJump"), "включено — подсказка видна")
	settings.set_value("show_hints", false)
	await frames(30)
	check(hidden(), "выключил, стоя в зоне — подсказка спряталась")
	await teleport(NO_ZONE)
	await stand_in("HintCoffee")
	check(hidden(), "выключено — в другой зоне подсказки тоже нет")
	settings.set_value("show_hints", true)
	await frames(30)
	check(showing("HintCoffee"), "включил снова — подсказка вернулась")
	save_store.save()
	check(read_save().get("settings", {}).get("show_hints") == true, "настройка на диске")
	await teleport(NO_ZONE)


func test_icons() -> void:
	print("Значки: телефон (левша) и ПК")
	progress.reset_hints()
	settings.set_value("left_handed", false)
	await load_level()
	var left_icons: Control = panel.get_node("Center/Panel/Row/LeftIcons")
	var right_icons: Control = panel.get_node("Center/Panel/Row/RightIcons")
	await stand_in("HintJump")
	check(right_icons.get_child_count() == 1 and right_icons.get_child(0).name == "Key"
			and right_icons.get_child(0).text == "Пробел", "ПК: клавиша прыжка «Пробел»")
	panel.touch_icons = true
	zone("HintJump").update_hint()
	await frames(2)
	check(right_icons.get_child_count() == 1 and left_icons.get_child_count() == 0
			and right_icons.get_child(0).action == &"jump", "телефон: кнопка прыжка справа, как на экране")
	settings.set_value("left_handed", true)
	await frames(2)
	check(left_icons.get_child_count() == 1 and right_icons.get_child_count() == 0,
			"левша: кнопка прыжка слева, как на экране")
	await teleport(NO_ZONE)
	await stand_in("HintRun")
	check(right_icons.get_child_count() == 2 and left_icons.get_child_count() == 0,
			"левша: стрелки справа")
	settings.set_value("left_handed", false)
	await frames(2)
	check(left_icons.get_child_count() == 2 and right_icons.get_child_count() == 0,
			"обычно: стрелки слева")
	await teleport(NO_ZONE)
	await stand_in("HintGlide")
	check(right_icons.get_child_count() == 1 and right_icons.get_child(0).pressed,
			"«держи прыжок» — кнопка нарисована зажатой")
	panel.touch_icons = false
	await teleport(NO_ZONE)


## Каждое действие обучения отмечается в настоящей игре (песочница)
func test_actions() -> void:
	print("Действия отмечаются в игре")
	await load_level()
	remove_enemies()

	await action_start(NO_ZONE)
	Input.action_press("move_right")
	await frames(45)
	Input.action_release("move_right")
	check(progress.is_done(&"run"), "run: пробежал полсекунды")

	await action_start(NO_ZONE)
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(40)
	check(progress.is_done(&"jump") and progress.is_done(&"short_jump")
			and not progress.is_done(&"long_jump"), "jump и short_jump: короткое нажатие")

	await action_start(NO_ZONE)
	Input.action_press("jump")
	await frames(50)
	Input.action_release("jump")
	await frames(30)
	check(progress.is_done(&"long_jump") and not progress.is_done(&"short_jump"),
			"long_jump: держал прыжок до вершины")

	await action_start(NO_ZONE)
	var pigeon: Node2D = current_scene.get_node("Enemies/Pigeon1")
	player.global_position = pigeon.global_position + Vector2(0, -40)
	await frames(40)
	check(progress.is_done(&"stomp"), "stomp: упал голубю на голову")

	await action_start(current_scene.get_node("Pickups/Token1").global_position)
	check(progress.is_done(&"token"), "token: подобрал жетон")

	await action_start(current_scene.get_node("Pickups/CoffeeCup").global_position)
	check(progress.is_done(&"coffee"), "coffee: подобрал кофе")

	await action_start(current_scene.get_node("Pickups/OmskBird").global_position)
	check(not progress.is_done(&"glide"), "glide: подобрать птицу мало")
	Input.action_press("jump")
	await frames(70)
	Input.action_release("jump")
	check(progress.is_done(&"glide"), "glide: держал прыжок в воздухе с птицей")

	await action_start(current_scene.get_node("Pickups/CoffeeShop").global_position + Vector2(0, -20))
	check(progress.is_done(&"checkpoint"), "checkpoint: прошёл кофейню")

	# Люк: упал в дыру — не считается, вышел из зоны вправо — считается
	var manhole_zone: Area2D = zone("HintManhole")
	await action_start(manhole_zone.global_position + Vector2(24, -20))
	player.global_position = manhole_zone.global_position + Vector2(120, 100)
	await frames(10)
	check(not progress.is_done(&"manhole"), "manhole: провалился — не считается")
	await load_level()
	remove_enemies()
	await action_start(manhole_zone_point(-8))
	Input.action_press("move_right")
	await frames(20)
	Input.action_release("move_right")
	check(progress.is_done(&"manhole"), "manhole: прошёл зону люка вправо")

	# Турист движется, но он не транспорт
	var tourist: Node2D = current_scene.get_node("Enemies/Tourist1")
	await action_start(tourist.global_position + Vector2(0, -50))
	await frames(40)
	check(player.is_on_floor() and player.get_platform_velocity().length() > 1.0,
			"стоим на идущем туристе")
	check(not progress.is_done(&"ride"), "ride: турист — не транспорт")
	var gazelle: Node2D = current_scene.get_node("Platforms/Gazelle1")
	await action_start(gazelle.global_position + Vector2(0, -30))
	await frames(40)
	check(progress.is_done(&"ride"), "ride: едет на ГАЗели")


## Точка у правого края зоны люка (на земле за дырой), dx — сдвиг от края
func manhole_zone_point(dx: float) -> Vector2:
	var manhole_zone: Area2D = zone("HintManhole")
	return manhole_zone.global_position + Vector2(manhole_zone.size.x + dx, -20)


## Убрать врагов, которые могут сбить героя (голубь нужен для топота, турист — для ride)
func remove_enemies() -> void:
	for enemy: Node in current_scene.get_node("Enemies").get_children():
		if enemy.name != "Pigeon1" and enemy.name != "Tourist1":
			enemy.free()


## Забыть все флаги и поставить героя в точку
func action_start(pos: Vector2) -> void:
	release_all()
	game_state.reset_lives()
	progress.hints_done = {}
	await frames(2)
	progress.hints_done = {}
	await teleport(pos)
