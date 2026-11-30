extends SceneTree

## Тест безопасной области (SafeArea): перевод выреза в координаты viewport, ПК без
## отступов (панель задач — не вырез), округление вверх, наблюдатель watch (сразу,
## при смене окна, опрос при повороте на 180°), SafeAreaMargin без накопления отступов,
## HUD: повторные ресайзы не создают узлов, кнопка паузы уходит от выреза. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_safe_area.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только load() и get().

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
const HUD_SCENE: String = "res://ui/hud/hud.tscn"
const MARGIN_SCRIPT: String = "res://ui/components/safe_area_margin.gd"
# Вырез слева (телефон в альбомной), и он же после поворота на 180° — справа
const NOTCH_LEFT: Vector4 = Vector4(24, 0, 0, 8)
const NOTCH_RIGHT: Vector4 = Vector4(0, 0, 24, 8)
# Опрос раз в 0.5 с: столько кадров по 1/60 с хватает с запасом
const POLL_FRAMES: int = 40

var failed: int = 0
var user_dir: RefCounted
var safe_area: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	safe_area = load("res://ui/components/safe_area.gd")
	test_no_cutout()
	test_landscape_notch()
	test_wide_viewport()
	test_viewport_transform()
	test_invalid_rect()
	test_desktop_fullscreen()
	test_wayland_output()
	await test_watch_resize()
	await test_watch_rotation()
	await test_margin()
	await test_hud()
	await test_touch_controls()
	safe_area.set("simulated", Vector4.ZERO)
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
	for i: int in count:
		await process_frame


func insets(safe: Rect2i, window: Rect2i, logical: Vector2, usable: Rect2i = Rect2i()) -> Vector4:
	return safe_area.insets_for_rect(safe, window, logical, usable)


func test_no_cutout() -> void:
	print("Экран без выреза")
	check(insets(Rect2i(0, 0, 1280, 720), Rect2i(0, 0, 1280, 720), Vector2(640, 360)) == Vector4.ZERO,
			"полноэкранная область даёт нулевые отступы")


func test_landscape_notch() -> void:
	print("Альбомная ориентация с вырезом")
	check(insets(Rect2i(48, 24, 1184, 672), Rect2i(0, 0, 1280, 720), Vector2(640, 360))
			== Vector4(24, 12, 24, 12), "вырез переведён в viewport 640×360")


func test_wide_viewport() -> void:
	print("Широкий viewport canvas_items/expand: округление вверх")
	check(insets(Rect2i(0, 40, 2340, 1000), Rect2i(0, 0, 2340, 1080), Vector2(780, 360))
			== Vector4(0, 14, 0, 14), "13.33 px — это 14: под вырез не залезаем")
	check(insets(Rect2i(72, 0, 2268, 1080), Rect2i(0, 0, 2340, 1080), Vector2(780, 360))
			== Vector4(24, 0, 0, 0), "ровно 24 px не становится 25 из-за дроби")


func test_viewport_transform() -> void:
	print("Преобразование viewport с полосами по краям окна")
	var client := Rect2i(100, 50, 1440, 720)
	var transform := Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(80, 0))
	check(safe_area.insets_for_rect(Rect2i(200, 50, 1320, 720), client,
			Vector2(640, 360), Rect2i(), transform) == Vector4(10, 0, 0, 0),
			"вырез обрезает только 20 физических пикселей самого viewport")


func test_invalid_rect() -> void:
	print("Испорченные данные дисплея")
	check(insets(Rect2i(2000, 2000, 0, 0), Rect2i(0, 0, 100, 100), Vector2(640, 360)) == Vector4.ZERO,
			"пустой/непересекающийся rect безопасно даёт нули")
	check(insets(Rect2i(0, 0, 100, 100), Rect2i(0, 0, 0, 0), Vector2(640, 360)) == Vector4.ZERO,
			"окно нулевого размера — нули")


func test_desktop_fullscreen() -> void:
	print("ПК: полный экран, внизу панель задач")
	# Так отвечает Windows: «безопасная область» = рабочий стол без панели задач
	var work_area: Rect2i = Rect2i(0, 0, 1920, 1140)
	check(insets(work_area, Rect2i(0, 0, 1920, 1200), Vector2(640, 400), work_area) == Vector4.ZERO,
			"совпадает с рабочей областью — выреза нет, отступов нет")
	check(insets(work_area, Rect2i(0, 0, 1920, 1200), Vector2(640, 400)) == Vector4(0, 0, 0, 20),
			"без этой проверки панель задач дала бы 20 px снизу")


func test_wayland_output() -> void:
	print("Wayland: портретный output и альбомное окно")
	var output := Rect2i(0, 0, 720, 1440)
	check(insets(output, Rect2i(0, 0, 1440, 720), Vector2(720, 360), output) == Vector4.ZERO,
			"fallback Wayland не создаёт ложный правый отступ в 360 px")


func test_watch_resize() -> void:
	print("watch: сразу и при смене окна")
	safe_area.set("polling", false)
	var owner_node: Node = Node.new()
	root.add_child(owner_node)
	var calls: Array[int] = [0]
	safe_area.watch(owner_node, func() -> void: calls[0] += 1)
	check(calls[0] == 1, "функция позвана сразу")
	check(owner_node.get_child_count() == 0, "наблюдатель — внутренний: get_children() его не видит")
	root.size_changed.emit()
	root.size_changed.emit()
	check(calls[0] == 3, "и при каждой смене размера окна")
	safe_area.set("simulated", NOTCH_LEFT)
	await frames(POLL_FRAMES)
	check(calls[0] == 3, "без опроса (ПК) поворот без смены размера не ловится — и не нужно")
	safe_area.set("simulated", Vector4.ZERO)
	owner_node.free()


func test_watch_rotation() -> void:
	print("watch на телефоне: поворот на 180° — размер тот же, вырез на другой стороне")
	safe_area.set("polling", true)
	safe_area.set("simulated", NOTCH_LEFT)
	var owner_node: Node = Node.new()
	root.add_child(owner_node)
	var seen: Array[Vector4] = []
	safe_area.watch(owner_node, func() -> void: seen.append(safe_area.viewport_insets(root)))
	check(seen == [NOTCH_LEFT], "сначала вырез слева")
	await frames(POLL_FRAMES)
	check(seen.size() == 1, "отступы не менялись — функция не зовётся зря")
	safe_area.set("simulated", NOTCH_RIGHT)
	await frames(POLL_FRAMES)
	check(seen.size() == 2 and seen[-1] == NOTCH_RIGHT, "после поворота отступы пересчитались: вырез справа")
	paused = true
	safe_area.set("simulated", NOTCH_LEFT)
	await frames(POLL_FRAMES)
	check(seen[-1] == NOTCH_LEFT, "и на паузе тоже")
	paused = false
	safe_area.set("polling", false)
	safe_area.set("simulated", Vector4.ZERO)
	owner_node.free()


func test_margin() -> void:
	print("SafeAreaMargin: сдвиг от offsets из сцены, без накопления")
	var margin: MarginContainer = MarginContainer.new()
	margin.set_script(load(MARGIN_SCRIPT))
	margin.offset_left = 8.0
	margin.offset_top = 4.0
	margin.offset_right = -8.0
	margin.offset_bottom = -4.0
	margin.add_theme_constant_override(&"margin_left", 12)
	root.add_child(margin)
	check(offsets(margin) == Vector4(8, 4, -8, -4), "без выреза — как в сцене")
	safe_area.set("simulated", Vector4(10, 20, 30, 40))
	root.size_changed.emit()
	check(offsets(margin) == Vector4(18, 24, -38, -44), "отступы выреза прибавлены")
	safe_area.set("simulated", Vector4(5, 10, 15, 20))
	root.size_changed.emit()
	root.size_changed.emit()
	check(offsets(margin) == Vector4(13, 14, -23, -24), "повторное обновление не накапливает отступы")
	check(margin.get_theme_constant(&"margin_left") == 12, "отступы темы (их ставит экран) не тронуты")
	safe_area.set("simulated", Vector4.ZERO)
	margin.free()
	await process_frame


func offsets(control: Control) -> Vector4:
	return Vector4(control.offset_left, control.offset_top, control.offset_right, control.offset_bottom)


func test_hud() -> void:
	print("HUD: ресайз не создаёт узлов, пауза и пилюли уходят от выреза")
	var hud: CanvasLayer = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	await process_frame
	var hearts_row: Control = hud.get_node("%HeartsRow")
	var margin: MarginContainer = hud.get_node("Margin")
	var pause: Control = hud.get_node("PauseButton")
	var hearts: int = hearts_row.get_child_count()
	var plain_left: int = margin.get_theme_constant(&"margin_left")
	var plain_pause: float = pause.offset_right
	check(hearts == root.get_node("GameState").MAX_LIVES, "сердечек столько, сколько жизней")
	for i: int in 3:
		root.size_changed.emit()
	await process_frame
	check(hearts_row.get_child_count() == hearts, "после трёх ресайзов сердечек столько же")
	safe_area.set("simulated", Vector4(24, 6, 32, 0))
	root.size_changed.emit()
	check(margin.get_theme_constant(&"margin_left") == plain_left + 24
			and margin.get_theme_constant(&"margin_top") == plain_left + 6, "пилюли — правее и ниже выреза")
	check(is_equal_approx(pause.offset_right, plain_pause - 32.0) and is_equal_approx(pause.offset_top, 6.0),
			"кнопка паузы — левее и ниже выреза")
	safe_area.set("simulated", Vector4.ZERO)
	root.size_changed.emit()
	check(margin.get_theme_constant(&"margin_left") == plain_left and is_equal_approx(pause.offset_right, plain_pause),
			"вырез исчез — всё на прежних местах")
	hud.free()
	await process_frame


func test_touch_controls() -> void:
	var controls: CanvasLayer = load("res://ui/hud/touch_controls.tscn").instantiate()
	root.add_child(controls)
	await frames(3)
	var stick: Control = controls.get_node("LeftCorner")
	var jump: TouchScreenButton = controls.get_node("RightCorner/Jump")
	var stick_point := stick.get_global_transform_with_canvas() * Vector2(72, 52)
	var jump_point := jump.get_global_transform_with_canvas().origin
	check(is_equal_approx(stick.scale.x, 1.2), "стик и его сенсорная область увеличены на 20%")
	send_touch(0, stick_point, true)
	send_touch(1, jump_point, true)
	check(Input.is_action_pressed(&"move_right") and Input.is_action_pressed(&"jump"),
		"два пальца одновременно держат направление и отдельный прыжок")
	send_touch(1, Vector2(260, 140), false)
	check(Input.is_action_pressed(&"move_right") and not Input.is_action_pressed(&"jump"),
		"отпускание прыжка за пределами кнопки не отпускает стик")
	send_touch(1, jump_point, true)
	paused = true
	await frames(1)
	check(not Input.is_action_pressed(&"jump") and not Input.is_action_pressed(&"move_right"),
		"пауза сбрасывает оба захвата")
	paused = false
	send_touch(0, stick_point, true)
	send_touch(1, jump_point, true)
	controls.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not Input.is_action_pressed(&"jump") and not Input.is_action_pressed(&"move_right"),
		"уход в фон сбрасывает оба захвата")
	send_touch(1, jump_point, true)
	check(Input.is_action_pressed(&"jump"), "после возврата прыжок принимает новое касание")
	send_touch(1, jump_point, false)
	controls.free()


func send_touch(index: int, at: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = at
	touch.pressed = down
	root.push_input(touch, true)
