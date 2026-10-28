extends SceneTree

## Тест базовых компонентов интерфейса (ui/components): кнопки, тумблер, ползунок,
## вкладки, шапка экрана, витрина. Проверяет варианты и размеры, свой звук (без общего
## щелчка), отклик нажатием и пружиной, прерывание анимаций быстрыми тапами,
## «Меньше анимаций». Запуск:
##   timeout 90 <godot> --headless --path . --fixed-fps 60 -s tests/test_components.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): сцены и скрипты — через load().

const DIR: String = "res://ui/components/"
const THEME_PATH: String = "res://ui/theme/game_theme.tres"
const GALLERY: String = "res://ui/debug/component_gallery.tscn"
const MAIN_MENU: String = "res://ui/menus/main_menu.tscn"

var failed: int = 0
var tokens: GDScript
var settings: Node
var sfx: Node
var sounds: Array[StringName] = []
# Корень с темой: компоненты кладём сюда
var stage: Control


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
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
	await test_gallery()

	settings.reduce_motion = false
	print("Итого провалов: ", failed)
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
	print("Кнопка: свой звук, без общего щелчка")
	var button: Button = add("game_button")
	var plain: Button = Button.new()
	stage.add_child(plain)
	await frames(1)
	sounds.clear()
	button.pressed.emit()
	check(sounds == [tokens.SOUND_PRESS], "компонент: один звук ui_press (%s)" % [sounds])
	sounds.clear()
	plain.pressed.emit()
	check(sounds == [&"click"], "обычная кнопка — общий щелчок")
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
