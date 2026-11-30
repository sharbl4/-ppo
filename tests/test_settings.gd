extends SceneTree

## Тест настроек: сохраняются и читаются (в том числе из старого сохранения
## и испорченного), применяются сразу (яркость, громкость, сенсорные кнопки,
## режим левши, таймер в HUD), «меньше вспышек» убирает вспышку и мигание,
## отсчёт бонуса краснеет в конце, сброс прогресса не трогает настройки. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_settings.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const LEVEL: String = "res://levels/sandbox/level_sandbox.tscn"
const TOURIST: String = "res://characters/enemies/tourist/tourist.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var game_state: Node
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

	test_old_save()
	test_broken_save()
	test_round_trip()
	test_graphics()
	test_apply_screen_and_sound()
	await test_touch_and_hud()
	await test_reduce_flashes()
	await test_bonus_warning()
	test_reset_progress()

	# Настройки по умолчанию — чтобы ничего не осталось после теста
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


func test_graphics() -> void:
	var presets: Dictionary = settings.GraphicsPreset
	write_save({"settings": {"music": 0.25, "world_resolution": 0, "background_animations": true}})
	save_store.reload()
	check(settings.graphics_preset == presets.CUSTOM and settings.world_resolution == 0
			and settings.background_animations and settings.music_volume == 0.25,
			"ручная графика мигрирует, звук сохраняется")
	settings.set_graphics_preset(presets.PERFORMANCE)
	check(settings.world_resolution == 0 and not settings.background_animations and settings.decorative_effects == 0,
			"профиль производительности применяет три параметра")
	settings.set_background_animations(true)
	save_store.save()
	save_store.reload()
	check(settings.graphics_preset == presets.CUSTOM and settings.world_resolution == 0 and settings.background_animations,
			"анимации включаются независимо от разрешения и сохраняются")
	write_save({"settings": {"graphics_preset": presets.BALANCED, "world_resolution": 2,
		"decorative_effects": 45, "background_animations": false}})
	save_store.reload()
	check(settings.graphics_preset == presets.BALANCED and settings.world_resolution == 2
			and settings.decorative_effects == 1 and not settings.background_animations,
			"при старте валидные ручные поля сохранены, испорченное поле восстановлено по пресету")
	settings.set_graphics_preset(presets.BALANCED)
	check(settings.world_resolution == 1 and settings.decorative_effects == 1, "баланс применяет средние параметры")
	settings.set_graphics_preset(presets.QUALITY)
	check(settings.world_resolution == 2 and settings.decorative_effects == 2, "качество применяет полные параметры")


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


## Все настройки — как по умолчанию, кроме перечисленных в except
func all_default(except: Array) -> bool:
	for key: String in settings.SPECS:
		if key in except:
			continue
		if settings.get_value(key) != settings.SPECS[key][1]:
			print("    не по умолчанию: ", key, " = ", settings.get_value(key))
			return false
	return true


func load_level() -> void:
	change_scene_to_file(LEVEL)
	for i in 30:
		await physics_frame
		if game_state.timer_running and current_scene.has_node("Player"):
			break
	await frames(3)


func test_old_save() -> void:
	print("Старое сохранение (только музыка и звуки)")
	write_save({"wallet_tokens": 7, "settings": {"music": 0.5, "sfx": 0.3}})
	save_store.reload()
	check(is_equal_approx(settings.music_volume, 0.5) and is_equal_approx(settings.sfx_volume, 0.3),
			"громкость из старого сохранения прочиталась")
	check(all_default(["music", "sfx"]), "остальные настройки — по умолчанию")
	write_save({"wallet_tokens": 7})
	save_store.reload()
	check(all_default([]), "без settings — всё по умолчанию")


func test_broken_save() -> void:
	print("Испорченные настройки")
	write_save({"settings": {"brightness": 5.0, "touch_scale": 0.1, "left_handed": "да",
			"show_timer": 1.0, "master": "громко", "touch_opacity": -3.0}})
	save_store.reload()
	check(is_equal_approx(settings.brightness, 1.2), "яркость 5 → 1.2 (предел)")
	check(is_equal_approx(settings.touch_scale, 0.8), "размер кнопок 0.1 → 0.8 (предел)")
	check(is_equal_approx(settings.touch_opacity, 0.3), "непрозрачность −3 → 0.3 (предел)")
	check(settings.left_handed == false and settings.show_timer == true,
			"флажки не того типа — по умолчанию")
	check(is_equal_approx(settings.master_volume, 1.0), "громкость-строка — по умолчанию")
	write_save({"settings": "сломано"})
	save_store.reload()
	check(all_default([]), "settings не словарь — всё по умолчанию")


func test_round_trip() -> void:
	print("Записать и прочитать")
	write_save({"wallet_tokens": 3, "future_field": 42, "settings": {"future_setting": "x"}})
	save_store.reload()
	var values: Dictionary = {
		"master": 0.6, "music": 0.25, "sfx": 0.75, "mute": true, "brightness": 0.9,
		"contrast": 1.15, "touch_scale": 1.3, "touch_opacity": 0.55, "left_handed": true,
		"vibration": false, "show_timer": false, "reduce_flashes": true,
		"battery_saver": true, "keep_screen_on": false, "separate_jump_button": false,
	}
	for key: String in values:
		settings.set_value(key, values[key])
	save_store.save()
	forget_settings()
	save_store.reload()
	var same: bool = true
	for key: String in values:
		var value: Variant = settings.get_value(key)
		if value is float:
			same = same and is_equal_approx(value, values[key])
		else:
			same = same and value == values[key]
	check(same, "все настройки прочитались такими же")
	var data: Dictionary = read_save()
	check(data.get("future_field") == 42.0 and data["settings"].get("future_setting") == "x",
			"незнакомые поля сохранения не потерялись")
	check(data.get("wallet_tokens") == 3.0, "кошелёк не тронут")


## Сбросить настройки в памяти (не на диске), чтобы проверить чтение
func forget_settings() -> void:
	for key: String in settings.SPECS:
		settings.set(settings.SPECS[key][0], settings.SPECS[key][1])


func test_apply_screen_and_sound() -> void:
	print("Яркость, контраст и громкость применяются сразу")
	write_save({})
	save_store.reload()
	var screen_filter: CanvasLayer = settings.screen_filter
	var material: ShaderMaterial = screen_filter.get_node("Rect").material
	check(not screen_filter.visible, "при 100% слой яркости выключен")
	settings.set_value("brightness", 1.1)
	settings.set_value("contrast", 0.9)
	check(screen_filter.visible, "яркость 110% — слой включён")
	check(is_equal_approx(material.get_shader_parameter("brightness"), 1.1)
			and is_equal_approx(material.get_shader_parameter("contrast"), 0.9),
			"шейдер получил яркость и контраст")
	check(screen_filter.layer > 100, "слой поверх всего (layer %d)" % screen_filter.layer)
	settings.set_value("brightness", 1.0)
	settings.set_value("contrast", 1.0)
	check(not screen_filter.visible, "снова 100% — слой выключен")

	var master: int = AudioServer.get_bus_index(&"Master")
	settings.set_value("master", 0.5)
	check(is_equal_approx(AudioServer.get_bus_volume_db(master), linear_to_db(0.5))
			and not AudioServer.is_bus_mute(master), "общая громкость 50% — на шине Master")
	settings.set_value("mute", true)
	check(AudioServer.is_bus_mute(master), "«без звука» глушит Master")
	settings.set_value("mute", false)
	settings.set_value("master", 1.0)
	check(not AudioServer.is_bus_mute(master), "звук вернулся")


func test_touch_and_hud() -> void:
	print("Сенсорные кнопки и таймер в HUD")
	write_save({})
	save_store.reload()
	game_state.reset_game()
	await load_level()
	var touch: CanvasLayer = current_scene.get_node("TouchControls")
	var fps_counter: Label = current_scene.get_node("HUD/FpsCounter")
	check(fps_counter.visible == OS.is_debug_build(), "счётчик FPS виден только в debug-сборке")
	check(fps_counter.get_parent() == current_scene.get_node("HUD"),
			"счётчик FPS не занимает строку в колонке бонусов")
	var stick: Control = touch.get_node("LeftCorner")
	var actions: Control = touch.get_node("RightCorner")
	var action_a: Node2D = actions.get_node("ActionA")
	var action_b: Node2D = actions.get_node("ActionB")
	check(action_a.global_position.x > stick.get_global_rect().get_center().x, "обычно A/B справа")
	var size_before: Vector2 = action_a.get_global_transform().get_scale()

	settings.set_value("touch_scale", 1.4)
	settings.set_value("touch_opacity", 0.5)
	await frames(1)
	var size_after: Vector2 = action_a.get_global_transform().get_scale()
	check(is_equal_approx(size_after.x / size_before.x, 1.4), "кнопки крупнее в 1.4 раза (и зона касания)")
	check(is_equal_approx(stick.modulate.a, 0.5) and is_equal_approx(actions.modulate.a, 0.5),
			"непрозрачность 50%")
	var viewport_size: Vector2 = touch.get_viewport().get_visible_rect().size
	var actions_rect: Rect2 = actions.get_global_rect()
	check(actions_rect.end.x <= viewport_size.x + 0.5 and actions_rect.end.y <= viewport_size.y + 0.5,
			"увеличенные A/B не уходят за экран")
	var stick_rect: Rect2 = stick.get_global_rect()
	check(stick_rect.position.x >= 0.0 and stick_rect.position.y >= 0.0
			and stick_rect.end.y <= viewport_size.y + 0.5 and not stick_rect.intersects(actions_rect),
			"увеличенный стик помещается на экране отдельно от A/B")

	settings.set_value("left_handed", true)
	await frames(1)
	check(action_a.global_position.x < stick.get_global_rect().get_center().x, "для левши A/B слева")
	check(actions.get_global_rect().position.x >= -0.5
			and stick.get_global_rect().end.x <= viewport_size.x + 0.5, "для левши управление на экране")
	await test_touch_stick(touch, stick, action_a, action_b)
	await test_separate_jump_setting(touch, stick)
	await test_stick_auto_jump(stick)
	await test_crouch()
	settings.set_value("left_handed", false)
	settings.set_value("touch_scale", 1.0)
	settings.set_value("touch_opacity", 1.0)
	await frames(1)
	check(action_a.global_position.x > stick.get_global_rect().get_center().x, "снова A/B справа")

	var level_time: Control = current_scene.get_node("HUD/LevelTime")
	check(level_time.visible, "таймер в HUD виден")
	settings.set_value("show_timer", false)
	check(not level_time.visible, "таймер можно спрятать")
	var time_before: float = game_state.level_time
	await frames(5)
	check(game_state.level_time > time_before, "спрятанный таймер идёт дальше (рекорды считаются)")
	settings.set_value("show_timer", true)
	check(level_time.visible, "таймер снова виден")


func test_touch_stick(touch: CanvasLayer, stick: Control, action_a: Node2D, action_b: Node2D) -> void:
	var transform: Transform2D = stick.get_global_transform_with_canvas()
	var center: Vector2 = stick.size / 2.0
	var finger: InputEventScreenTouch = InputEventScreenTouch.new()
	finger.index = 3
	finger.position = transform * (center + Vector2(47, 0))
	finger.pressed = true
	root.push_input(finger, true)
	check(Input.is_action_pressed("move_right"), "касание внешнего края большого стика работает")
	finger.pressed = false
	root.push_input(finger, true)
	finger.position = transform * center
	finger.pressed = true
	root.push_input(finger, true)
	check(is_zero_approx(Input.get_axis("move_left", "move_right")), "в центре стика есть мёртвая зона")

	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = finger.index
	drag.position = transform * (center + Vector2(12, 0))
	root.push_input(drag, true)
	var amount: float = Input.get_axis("move_left", "move_right")
	check(amount > 0.0 and amount < 1.0, "неполное отклонение даёт плавное движение")

	drag.position = transform * (center + Vector2(25, -25))
	root.push_input(drag, true)
	await frames(1)
	check(Input.is_action_pressed(&"touch_jump") and is_equal_approx(Input.get_action_strength("move_right"), 1.0),
			"диагональ стика даёт полный разбег и прыжок")

	var action := InputEventScreenTouch.new()
	action.index = 4
	for button: Node2D in [action_a, action_b]:
		action.position = button.get_global_transform_with_canvas().origin
		action.pressed = true
		root.push_input(action, true)
		check(Input.is_action_pressed(button.action) and Input.is_action_pressed(&"touch_jump"),
				"кнопка %s работает вторым пальцем" % button.name)
		action.pressed = false
		root.push_input(action, true)
		check(not Input.is_action_pressed(button.action), "действие отпускается своим пальцем")

	drag.position = transform * (center + Vector2(25, 25))
	root.push_input(drag, true)
	check(Input.is_action_pressed("crouch") and not Input.is_action_pressed(&"touch_jump"),
			"поворот стика вниз отпускает прыжок и включает приседание")

	drag.position = transform * (center - Vector2(70, 0))
	root.push_input(drag, true)
	check(is_equal_approx(Input.get_axis("move_left", "move_right"), -1.0),
			"палец за пределами круга сохраняет управление и меняет направление")
	finger.pressed = false
	finger.position = drag.position
	root.push_input(finger, true)
	check(is_zero_approx(Input.get_axis("move_left", "move_right")) and not Input.is_action_pressed("crouch"),
			"отпускание стика освобождает действия")

	finger.pressed = true
	finger.position = transform * (center + Vector2(25, 25))
	root.push_input(finger, true)
	touch.hide()
	check(is_zero_approx(Input.get_axis("move_left", "move_right")) and not Input.is_action_pressed("crouch"),
			"скрытие управления освобождает стик")
	touch.show()
	root.push_input(finger, true)
	check(Input.is_action_pressed("move_right"), "после показа стик снова принимает касания")
	paused = true
	check(is_zero_approx(Input.get_axis("move_left", "move_right")) and not Input.is_action_pressed("crouch"),
			"на паузе стик сбрасывает движение")
	paused = false


func test_separate_jump_setting(touch: CanvasLayer, stick: Control) -> void:
	var jump: TouchScreenButton = touch.get_node("RightCorner/Jump")
	var tap := InputEventScreenTouch.new()
	tap.index = 7
	tap.position = jump.get_global_transform_with_canvas().origin
	tap.pressed = true
	root.push_input(tap, true)
	check(Input.is_action_pressed(&"jump"), "отдельный прыжок включён по умолчанию")
	settings.set_value("separate_jump_button", false)
	check(not jump.is_visible_in_tree() and not Input.is_action_pressed(&"jump"),
			"отключение скрывает кнопку и отпускает прыжок")
	tap.pressed = false
	root.push_input(tap, true)
	tap.pressed = true
	root.push_input(tap, true)
	check(not Input.is_action_pressed(&"jump"), "скрытая кнопка не принимает касание")
	tap.pressed = false
	root.push_input(tap, true)

	tap.position = stick.get_global_transform_with_canvas() * (stick.size / 2.0 + Vector2(0, -25))
	tap.pressed = true
	root.push_input(tap, true)
	check(Input.is_action_pressed(&"touch_jump"), "без кнопки прыжок вверх на стике работает")
	tap.pressed = false
	root.push_input(tap, true)

	var sheet: Control = load("res://ui/menus/settings_sheet.gd").show_over(current_scene)
	var toggle: BaseButton = sheet.controls["separate_jump_button"]
	check(not toggle.button_pressed, "переключатель показывает текущий выбор")
	touch.set_movement_visible(false)
	toggle.button_pressed = true
	check(not jump.is_visible_in_tree(), "кнопка не появляется, пока движение скрыто сценой")
	touch.set_movement_visible(true)
	check(jump.is_visible_in_tree(), "включённая кнопка возвращается вместе с движением")
	check(read_save().get("settings", {}).get("separate_jump_button") == true,
			"переключатель сразу сохраняет выбор")
	sheet.close(false)
	await frames(1)


func test_stick_auto_jump(stick: Control) -> void:
	var player: Node = current_scene.get_node("Player")
	for frame: int in 60:
		await physics_frame
		if player.is_on_floor():
			break
	var transform: Transform2D = root.get_final_transform() * stick.get_global_transform_with_canvas()
	var center: Vector2 = stick.size / 2.0
	var finger := InputEventScreenTouch.new()
	finger.index = 7
	finger.position = transform * (center + Vector2(0, -24))
	finger.pressed = true
	Input.parse_input_event(finger)
	Input.flush_buffered_events()
	check(await count_jump_starts(player, 130) >= 3, "одно касание вверх повторяет прыжки после приземления")

	var drag := InputEventScreenDrag.new()
	drag.index = finger.index
	drag.position = transform * center
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	check(await count_jump_starts(player, 65) == 0, "возврат стика в центр останавливает автопрыжок")
	finger.pressed = false
	finger.position = drag.position
	Input.parse_input_event(finger)
	Input.flush_buffered_events()

	Input.action_press(&"jump")
	check(await count_jump_starts(player, 85) == 1, "удержание клавиши даёт один прыжок")
	Input.action_release(&"jump")


func count_jump_starts(player: Node, ticks: int) -> int:
	var rising: bool = player.velocity.y < 0.0
	var starts: int = 0
	for tick: int in ticks:
		await physics_frame
		var next_rising: bool = player.velocity.y < 0.0
		if next_rising and not rising:
			starts += 1
		rising = next_rising
	return starts


func test_crouch() -> void:
	var player: Node = current_scene.get_node("Player")
	for frame: int in 60:
		await physics_frame
		if player.is_on_floor():
			break
	var feet: float = player._bottom_y()
	Input.action_press(&"crouch")
	await frames(3)
	check(player.crouching and is_equal_approx(player._bottom_y(), feet),
			"приседание уменьшает коллизию, сохраняя ноги на земле")
	var beam := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(24, 6)
	shape.shape = rectangle
	beam.add_child(shape)
	current_scene.add_child(beam)
	beam.global_position = Vector2(player.global_position.x, feet - 20.0)
	await frames(3)
	Input.action_release(&"crouch")
	await frames(3)
	check(player.crouching, "под низкой балкой герой остаётся в приседе")
	beam.queue_free()
	await frames(3)
	check(not player.crouching and is_equal_approx(player._bottom_y(), feet),
			"на свободном месте герой снова встаёт")


func test_reduce_flashes() -> void:
	print("«Меньше вспышек»")
	write_save({})
	save_store.reload()
	game_state.reset_game()
	await load_level()
	var tourist: Node2D = load(TOURIST).instantiate()
	current_scene.add_child(tourist)
	tourist.global_position = Vector2(-1000, -1000)
	await frames(2)
	var flash: Node2D = tourist.get_node("Body/Pose/Flash")
	tourist.call("take_photo")
	check(flash.visible, "обычно турист фотографирует со вспышкой")
	await frames(30)
	settings.set_value("reduce_flashes", true)
	tourist.call("take_photo")
	check(not flash.visible, "с «меньше вспышек» — без вспышки")

	var player: CharacterBody2D = current_scene.get_node("Player")
	# Неуязвимость: не мигает, а полупрозрачен всё время
	player.call("start_invulnerability")
	var alphas: Array = []
	for i in 12:
		await frames(1)
		alphas.append(player.modulate.a)
	check(alphas.min() == alphas.max() and alphas[0] < 1.0,
			"неуязвимый герой полупрозрачен без мигания (%.2f…%.2f)" % [alphas.min(), alphas.max()])
	await frames(roundi(2.0 * Engine.physics_ticks_per_second))
	check(player.modulate.a == 1.0, "неуязвимость кончилась — снова непрозрачен")

	# Крылья в конце бонуса: тускнеют плавно, не исчезают
	var wings: Node2D = player.get_node("Body/Pose/Wings")
	game_state.add_bonus(&"glide", 1.4 * Engine.time_scale)
	var shown: Array = []
	var fade: Array = []
	# Бонус убывает в физическом шаге — ждём физические кадры
	for i in 20:
		await frames(1)
		shown.append(wings.visible)
		fade.append(wings.modulate.a)
	check(not false in shown, "крылья не мигают")
	check(fade[-1] < fade[0] and fade[-1] < 1.0, "крылья тускнеют к концу (%.2f → %.2f)" % [fade[0], fade[-1]])

	settings.set_value("reduce_flashes", false)
	game_state.add_bonus(&"glide", 1.4 * Engine.time_scale)
	shown.clear()
	for i in 30:
		await frames(1)
		shown.append(wings.visible)
	check(false in shown and true in shown, "без настройки крылья мигают, как раньше")
	game_state.clear_bonuses()


func test_bonus_warning() -> void:
	print("Отсчёт бонуса краснеет, кольцо пульсирует в последние 1.5 с")
	var row: String = "HUD/Margin/VBox/CoffeeBonus/Row/"
	var label: Label = current_scene.get_node(row + "TimeLabel")
	var ring: Control = current_scene.get_node(row + "Ring")
	game_state.add_bonus(&"coffee", 5.0 * Engine.time_scale)
	await frames(2)
	var color: Color = label.get_theme_color(&"font_color")
	check(not (color.r > 0.5 and color.r > color.g * 2.0), "5 с — обычный цвет")
	check(ring.scale == Vector2.ONE, "5 с — кольцо не пульсирует")
	game_state.add_bonus(&"coffee", 1.0 * Engine.time_scale)
	var pulsed: bool = false
	for i in 20:
		await frames(1)
		pulsed = pulsed or ring.scale.x > 1.01
	color = label.get_theme_color(&"font_color")
	check(color.r > 0.5 and color.r > color.g * 2.0, "1 с — красный (%s)" % color)
	check(pulsed, "1 с — кольцо пульсирует")
	game_state.clear_bonuses()


func test_reset_progress() -> void:
	print("Сброс прогресса")
	write_save({})
	save_store.reload()
	progress.records = {"res://levels/sandbox/level_sandbox.tscn": {"time": 30.0, "score": 10}}
	progress.wallet_tokens = 25
	progress.purchases = {"snegir": true}
	progress.equipped_skin = "snegir"
	settings.set_value("music", 0.4)
	settings.set_value("left_handed", true)
	save_store.save()
	progress.reset()
	check(progress.records.is_empty() and progress.wallet_tokens == 0
			and progress.purchases.is_empty(), "рекорды, кошелёк и покупки очищены")
	save_store.reload()
	check(progress.records.is_empty() and progress.wallet_tokens == 0
			and progress.purchases.is_empty(), "и на диске тоже")
	forget_settings()
	save_store.reload()
	check(is_equal_approx(settings.music_volume, 0.4) and settings.left_handed,
			"настройки остались")
