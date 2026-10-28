extends SceneTree

## Тест базовых компонентов интерфейса (ui/components): кнопки, тумблер, ползунок,
## вкладки, шапка экрана, карусель, точки страниц, фон меню, витрина. Проверяет варианты и размеры, свой звук (без общего
## щелчка), отклик нажатием и пружиной, прерывание анимаций быстрыми тапами,
## «Меньше анимаций». Запуск:
##   timeout 90 <godot> --headless --path . --fixed-fps 60 -s tests/test_components.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): сцены и скрипты — через load().

const DIR: String = "res://ui/components/"
const THEME_PATH: String = "res://ui/theme/game_theme.tres"
const GALLERY: String = "res://ui/debug/component_gallery.tscn"
const MAIN_MENU: String = "res://ui/menus/main_menu.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var tokens: GDScript
var settings: Node
var sfx: Node
var sounds: Array[StringName] = []
# Корень с темой: компоненты кладём сюда
var stage: Control


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	tokens = load("res://ui/design/tokens.gd")
	settings = root.get_node("Settings")
	sfx = root.get_node("Sfx")
	sfx.played.connect(func(id: StringName) -> void: sounds.append(id))
	settings.reduce_motion = false
	stage = Control.new()
	stage.theme = load(THEME_PATH)
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(stage)

	await test_button_styles()
	await test_button_sound()
	await test_button_motion()
	await test_rapid_taps()
	await test_reduced_motion()
	await test_toggle()
	await test_slider()
	await test_tabs()
	await test_header()
	await test_carousel()
	await test_menu_parts()
	await test_gallery()

	settings.reduce_motion = false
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


## Подождать seconds игрового времени (кадров при --fixed-fps 60)
func wait(seconds: float) -> void:
	await frames(ceili(seconds * 60.0) + 2)


func add(scene_name: String) -> Node:
	var node: Node = load(DIR + scene_name + ".tscn").instantiate()
	stage.add_child(node)
	return node


func near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) < 0.001


func test_button_styles() -> void:
	print("Кнопка: варианты, размеры, иконка")
	var button: Button = add("game_button")
	var script: GDScript = button.get_script()
	await frames(1)
	check(button.theme_type_variation == &"", "основная — тема Button")
	button.variant = script.Variant.DANGER
	check(button.theme_type_variation == &"ButtonDanger", "опасная — ButtonDanger")
	button.variant = script.Variant.GHOST
	check(button.theme_type_variation == &"ButtonGhost", "прозрачная — ButtonGhost")
	button.size_preset = script.Size.LARGE
	check(button.custom_minimum_size.y == tokens.BUTTON_HEIGHT_LARGE, "большая — высота BUTTON_HEIGHT_LARGE")
	button.size_preset = script.Size.SMALL
	check(button.custom_minimum_size.y >= tokens.TOUCH_MIN, "маленькая — не ниже зоны касания")
	button.icon_name = &"play"
	check(button.icon != null, "иконка по имени")
	var round_button: Button = add("round_button")
	await frames(1)
	check(round_button.theme_type_variation == &"ButtonRound", "круглая — ButtonRound")
	check(round_button.custom_minimum_size == Vector2.ONE * tokens.ROUND_LARGE, "круглая большая — ROUND_LARGE")
	var icon_button: Button = add("icon_button")
	await frames(1)
	check(icon_button.theme_type_variation == &"ButtonGhost"
			and icon_button.custom_minimum_size == Vector2.ONE * tokens.TOUCH_MIN, "иконка — прозрачная, TOUCH_MIN")
	for node: Node in [button, round_button, icon_button]:
		node.queue_free()
	await frames(1)


func test_button_sound() -> void:
	print("Кнопка: свой звук, общего щелчка нет")
	var button: Button = add("game_button")
	var plain: Button = Button.new()
	stage.add_child(plain)
	await frames(1)
	sounds.clear()
	button.pressed.emit()
	check(sounds == [tokens.SOUND_PRESS], "компонент: один звук ui_press (%s)" % [sounds])
	sounds.clear()
	plain.pressed.emit()
	check(sounds.is_empty(), "простая кнопка сама не звучит — общего щелчка нет (%s)" % [sounds])
	button.sound = tokens.SOUND_BACK
	sounds.clear()
	button.pressed.emit()
	check(sounds == [tokens.SOUND_BACK], "звук задаётся (ui_back)")
	button.queue_free()
	plain.queue_free()
	await frames(1)


func test_button_motion() -> void:
	print("Кнопка: вдавливание и пружина")
	var button: Button = add("game_button")
	button.text = "Играть"
	await frames(2)
	check(near(button.pivot_offset, button.size / 2.0), "масштаб — от центра")
	button.button_down.emit()
	await wait(tokens.DURATION_FAST)
	check(near(button.scale, Vector2.ONE * tokens.PRESS_SCALE), "нажали — масштаб PRESS_SCALE")
	button.button_up.emit()
	await frames(6)
	var overshoot: bool = false
	for i: int in ceili(tokens.SPRING_DURATION * 60.0):
		if button.scale.x > 1.0:
			overshoot = true
		await process_frame
	await frames(3)
	check(overshoot, "возврат пружинит (чуть больше 1)")
	check(near(button.scale, Vector2.ONE), "и успокаивается ровно на 1")
	button.queue_free()
	await frames(1)


func test_rapid_taps() -> void:
	print("Кнопка: быстрые тапы не ломают состояние")
	var button: Button = add("game_button")
	await frames(2)
	for i: int in 5:
		button.button_down.emit()
		await process_frame
		button.button_up.emit()
		await process_frame
	button.button_down.emit()
	await wait(tokens.DURATION_FAST)
	check(near(button.scale, Vector2.ONE * tokens.PRESS_SCALE), "держат после серии тапов — вдавлена")
	button.button_up.emit()
	await wait(tokens.SPRING_DURATION)
	check(near(button.scale, Vector2.ONE), "отпустили — ровно 1")
	button.queue_free()
	await frames(1)


func test_reduced_motion() -> void:
	print("«Меньше анимаций»")
	settings.set_value("reduce_motion", true)
	var button: Button = add("game_button")
	await frames(2)
	button.button_down.emit()
	await frames(2)
	check(near(button.scale, Vector2.ONE), "нажатие без масштаба")
	button.button_up.emit()
	await frames(2)
	check(near(button.scale, Vector2.ONE), "отпускание без пружины")
	var toggle: Button = add("toggle")
	await frames(1)
	toggle.button_pressed = true
	await frames(2)
	check(is_equal_approx(toggle.get("_knob"), 1.0), "ручка тумблера сразу на месте")
	settings.set_value("reduce_motion", false)
	button.queue_free()
	toggle.queue_free()
	await frames(1)


func test_toggle() -> void:
	print("Тумблер")
	var toggle: Button = add("toggle")
	await frames(1)
	var states: Array[bool] = []
	toggle.toggled.connect(func(on: bool) -> void: states.append(on))
	check(toggle.size.y >= tokens.TOUCH_MIN, "зона касания не меньше TOUCH_MIN")
	sounds.clear()
	toggle.button_pressed = true
	await frames(2)
	var mid: float = toggle.get("_knob")
	check(mid > 0.0 and mid < 1.0, "ручка едет (%.2f)" % mid)
	await wait(tokens.DURATION_NORMAL)
	check(is_equal_approx(toggle.get("_knob"), 1.0) and states == [true], "включён: ручка справа, сигнал toggled")
	check(sounds == [tokens.SOUND_TOGGLE], "звук ui_toggle (%s)" % [sounds])
	toggle.set_pressed_no_signal(false)
	toggle.queue_redraw()
	await frames(2)
	check(is_equal_approx(toggle.get("_knob"), 0.0), "выключили из кода — ручка сразу слева")
	toggle.queue_free()
	await frames(1)


func test_slider() -> void:
	print("Ползунок")
	var slider: HSlider = add("game_slider")
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size.x = 200.0
	await frames(2)
	check(slider.size.y >= tokens.TOUCH_MIN, "зона касания не меньше TOUCH_MIN")
	slider.value = 0.6
	check(slider.value_text() == "60%", "значение в пузыре: " + slider.value_text())
	OS.delay_msec(int(tokens.SLIDER_TICK_INTERVAL * 1000.0) + 10)
	sounds.clear()
	for i: int in 10:
		slider.value = 0.1 * i
	check(sounds.count(tokens.SOUND_SLIDER_TICK) == 1, "10 делений подряд — один тик (%d)"
			% sounds.count(tokens.SOUND_SLIDER_TICK))
	OS.delay_msec(int(tokens.SLIDER_TICK_INTERVAL * 1000.0) + 10)
	slider.value = 0.3
	check(sounds.count(tokens.SOUND_SLIDER_TICK) == 2, "через паузу — снова тик")
	slider.queue_free()
	await frames(1)


func test_tabs() -> void:
	print("Вкладки")
	var pages: Control = Control.new()
	pages.custom_minimum_size = Vector2(300, 100)
	var tabs: PanelContainer = load(DIR + "segmented_tabs.tscn").instantiate()
	tabs.pages = pages
	for i: int in 3:
		var page: Control = Control.new()
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		pages.add_child(page)
	tabs.tabs = PackedStringArray(["Звук", "Экран", "Управление"])
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size.x = 400.0
	column.add_child(tabs)
	column.add_child(pages)
	stage.add_child(column)
	await frames(3)
	check(pages.get_child(0).visible and not pages.get_child(1).visible, "сначала — первая страница")
	var changed: Array[int] = []
	tabs.tab_changed.connect(func(index: int) -> void: changed.append(index))
	tabs.get_tab_button(2).pressed.emit()
	await frames(2)
	check(tabs.current == 2 and changed == [2], "нажали третью — tab_changed(2)")
	check(pages.get_child(2).visible and not pages.get_child(0).visible, "видна третья страница")
	check(pages.get_child(2).position.x > 0.0, "страница въезжает справа")
	await wait(tokens.DURATION_SMOOTH)
	var indicator: Control = tabs.get("_indicator")
	var target: Control = tabs.get_tab_button(2)
	check(near(indicator.position, target.position) and near(indicator.size, target.size),
			"индикатор доехал до выбранной")
	check(is_equal_approx(pages.get_child(2).position.x, 0.0) and is_equal_approx(pages.get_child(2).modulate.a, 1.0),
			"страница на месте и видна целиком")
	tabs.select(2)
	check(changed == [2], "повторный выбор той же — без сигнала")
	settings.set_value("reduce_motion", true)
	tabs.select(0)
	await frames(1)
	check(is_equal_approx(pages.get_child(0).position.x, 0.0), "«меньше анимаций» — страница без сдвига")
	settings.set_value("reduce_motion", false)
	column.queue_free()
	await frames(1)


func test_header() -> void:
	print("Шапка экрана")
	var header: HBoxContainer = add("screen_header")
	header.title = "Магазин"
	await frames(1)
	var backs: Array[bool] = []
	header.back_pressed.connect(func() -> void: backs.append(true))
	check(header.get_node("Title").text == "Магазин", "заголовок")
	sounds.clear()
	header.back_button.pressed.emit()
	check(backs.size() == 1 and sounds == [tokens.SOUND_BACK], "«Назад» — сигнал и звук ui_back")
	check(header.slot != null, "слот справа есть")
	header.queue_free()
	await frames(1)


## Нажатие или отпускание мыши в точке карусели (через _gui_input, как от движка)
func click(control: Control, at: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	control._gui_input(event)


func drag(control: Control, at: Vector2, speed: float) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.velocity = Vector2(speed, 0.0)
	control._gui_input(event)


func test_carousel() -> void:
	print("Карусель")
	var carousel: Control = load(DIR + "carousel.gd").new()
	carousel.size = Vector2(500, 300)
	stage.add_child(carousel)
	for i: int in 4:
		var card: PanelContainer = PanelContainer.new()
		var label: Label = Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = "Длинное название карточки номер %d, в две строки" % i if i == 2 else "Карточка"
		card.add_child(label)
		carousel.add_item(card)
	await frames(3)
	check(carousel.item_count() == 4, "четыре карточки")
	var heights: Array[float] = []
	for i: int in 4:
		heights.append(carousel.get_item(i).size.y)
	check(heights.min() == heights.max() and heights[0] >= tokens.CAROUSEL_CARD_HEIGHT,
			"все одной высоты, не ниже CAROUSEL_CARD_HEIGHT (%s)" % str(heights))
	check(heights[0] < 300, "высота не раздулась (%d)" % heights[0])
	var changes: Array[int] = []
	var activations: Array[int] = []
	carousel.current_changed.connect(func(index: int) -> void: changes.append(index))
	carousel.item_activated.connect(func(index: int) -> void: activations.append(index))
	var middle: Vector2 = carousel.size / 2.0

	sounds.clear()
	carousel.select(1)
	check(changes == [1] and sounds == [tokens.SOUND_SLIDER_TICK], "select — сигнал и щелчок")
	await wait(tokens.SPRING_DURATION)
	check(is_equal_approx(carousel.get("_shown"), 1.0), "доехала пружиной до 1")
	check(carousel.get_item(1).scale.is_equal_approx(Vector2.ONE)
			and carousel.get_item(0).scale.x < 1.0 and carousel.get_item(0).modulate.a < 1.0,
			"текущая крупная, соседняя меньше и бледнее")
	check(carousel.get_child(carousel.get_child_count() - 1) == carousel.get_item(1), "текущая — поверх соседних")
	carousel.select(99, false)
	check(carousel.current == 3 and is_equal_approx(carousel.get("_shown"), 3.0), "за край — на последнюю, сразу")

	# Касание соседней — она в центр; касание текущей — item_activated
	carousel.select(1, false)
	var left: Vector2 = carousel.item_rect(0).get_center()
	click(carousel, left, true)
	click(carousel, left, false)
	check(carousel.current == 0, "касание соседней — она текущая")
	await wait(tokens.SPRING_DURATION)
	click(carousel, middle, true)
	click(carousel, middle, false)
	check(activations == [0], "касание текущей — item_activated")

	# Медленное перетаскивание на шаг влево — следующая; маленькое — назад на место
	click(carousel, middle, true)
	drag(carousel, middle - Vector2(carousel.step() * 0.7, 0.0), 50.0)
	click(carousel, middle - Vector2(carousel.step() * 0.7, 0.0), false)
	check(carousel.current == 1 and activations == [0], "перетащили на шаг — следующая, без касания")
	await wait(tokens.SPRING_DURATION)
	click(carousel, middle, true)
	drag(carousel, middle - Vector2(20.0, 0.0), 50.0)
	click(carousel, middle - Vector2(20.0, 0.0), false)
	check(carousel.current == 1, "чуть сдвинули медленно — осталась")
	await wait(tokens.SPRING_DURATION)
	check(is_equal_approx(carousel.get("_shown"), 1.0), "вернулась на место пружиной")
	# Быстрый взмах — соседняя, даже если сдвиг мал
	click(carousel, middle, true)
	drag(carousel, middle - Vector2(20.0, 0.0), -tokens.SWIPE_SPEED * 2.0)
	click(carousel, middle - Vector2(20.0, 0.0), false)
	check(carousel.current == 2, "быстрый взмах — соседняя")
	# За первую не уезжает дальше CAROUSEL_OVERSCROLL
	carousel.select(0, false)
	click(carousel, middle, true)
	drag(carousel, middle + Vector2(carousel.step() * 3.0, 0.0), 50.0)
	check(carousel.get("_shown") >= -tokens.CAROUSEL_OVERSCROLL - 0.001, "за край — с упором")
	click(carousel, middle + Vector2(carousel.step() * 3.0, 0.0), false)
	check(carousel.current == 0, "за первую не листается")

	settings.set_value("reduce_motion", true)
	carousel.select(3)
	await frames(2)
	check(is_equal_approx(carousel.get("_shown"), 3.0), "«Меньше анимаций» — сразу на месте")
	settings.set_value("reduce_motion", false)
	carousel.queue_free()
	await frames(1)


func test_menu_parts() -> void:
	print("Точки страниц, мягкие края, фон меню")
	var dots: Control = load(DIR + "page_dots.gd").new()
	dots.count = 5
	check(dots.custom_minimum_size.x >= 5 * tokens.PAGE_DOT_CURRENT, "точки — место под все страницы")
	check(dots.mouse_filter == Control.MOUSE_FILTER_IGNORE, "точки касаний не ловят")
	dots.free()
	var fade: Control = load(DIR + "edge_fade.gd").new()
	check(fade.clip_children == CanvasItem.CLIP_CHILDREN_ONLY, "мягкие края — дети видны по маске")
	var carousel: Control = load(DIR + "carousel.gd").new()
	check(carousel.clip_children == CanvasItem.CLIP_CHILDREN_ONLY, "карусель — с мягкими краями")
	fade.free()
	carousel.free()
	var background: Control = add("menu_background")
	await frames(2)
	check(background.mouse_filter == Control.MOUSE_FILTER_IGNORE, "фон касаний не ловит")
	await wait(0.2)
	check(background.elapsed() > 0.0, "фон движется")
	settings.set_value("reduce_motion", true)
	check(background.elapsed() == 0.0, "«Меньше анимаций» — фон стоит")
	settings.set_value("reduce_motion", false)
	background.queue_free()
	await frames(1)


func test_gallery() -> void:
	print("Витрина")
	var gallery: Control = load(GALLERY).instantiate()
	root.add_child(gallery)
	await frames(3)
	var buttons: Array[Node] = gallery.find_children("*", "Button", true, false)
	check(buttons.size() >= 30, "компонентов много (%d кнопок)" % buttons.size())
	var reduce: Button = gallery.find_child("ReduceMotion", true, false)
	reduce.button_pressed = true
	await frames(1)
	check(settings.reduce_motion, "переключатель «меньше анимаций» работает")
	reduce.button_pressed = false
	gallery.queue_free()
	await frames(1)
	# Клавиша G в главном меню (отладочная сборка) открывает витрину
	change_scene_to_file(MAIN_MENU)
	await frames(5)
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_G
	key.pressed = true
	Input.parse_input_event(key)
	await frames(2)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await frames(5)
	check(current_scene != null and current_scene.name == "ComponentGallery", "G в главном меню — витрина")
