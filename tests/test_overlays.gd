extends SceneTree

## Тест окон и поверхностей интерфейса (ui/components): диалог, шторка, тост, карточка,
## значок, кошелёк, кольцо прогресса. Проверяет: confirm() открывает диалог с фокусом
## на «Отмена»; Escape и «назад» телефона закрывают верхнее окно, а не экран; фокус
## не уходит за окно и возвращается после закрытия; касания по затемнению; шторка сверху и
## снизу и её смахивание; закрытое окно удаляется само; «Меньше анимаций»; кошелёк следит
## за жетонами.
## Запуск:
##   timeout 90 <godot> --headless --path . --fixed-fps 60 -s tests/test_overlays.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): сцены и скрипты — через load().

const DIR: String = "res://ui/components/"
const THEME_PATH: String = "res://ui/theme/game_theme.tres"
const MENU_SCREEN: String = "res://core/menu_screen.gd"
const GALLERY: String = "res://ui/debug/component_gallery.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var tokens: GDScript
var settings: Node
var progress: Node
var sounds: Array[StringName] = []
# Экран, поверх которого открываем окна (MenuScreen, открыт «поверх» — «Назад» его закрывает)
var screen: Control
var screen_closed: bool = false
# Кнопка на экране под окнами (для проверки фокуса)
var screen_button: Button


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	tokens = load("res://ui/design/tokens.gd")
	settings = root.get_node("Settings")
	progress = root.get_node("Progress")
	root.get_node("Sfx").played.connect(func(id: StringName) -> void: sounds.append(id))
	settings.reduce_motion = false

	await test_confirm()
	await test_ok_and_cancel()
	await test_escape_order()
	await test_back_request()
	await test_focus_trap()
	await test_backdrop()
	await test_sheet_drag()
	await test_sheet_height()
	await test_reduced_motion()
	await test_toast()
	await test_wallet()
	await test_card()
	await test_badge()
	await test_ring()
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


## Новый экран-хозяин окон с кнопкой; прежний убираем
func fresh_screen() -> void:
	if is_instance_valid(screen):
		screen.free()
	screen = load(MENU_SCREEN).new()
	screen.theme = load(THEME_PATH)
	screen.overlay = true
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_closed = false
	screen.closed.connect(func() -> void: screen_closed = true)
	screen_button = load(DIR + "game_button.tscn").instantiate()
	screen_button.text = "Под окном"
	screen.add_child(screen_button)
	root.add_child(screen)
	await frames(2)
	screen_button.grab_focus()


func open_dialog(danger: bool = false) -> Control:
	return screen.confirm("Купить?", "Спишется 5 жетонов.", "Купить", func() -> void: pass, danger)


## Шторка с тремя строками; edge — 0 сверху (как в Sheet.Edge), 1 снизу
func open_sheet(edge: int = 0) -> Control:
	var sheet: Control = load(DIR + "sheet.gd").new()
	sheet.edge = edge
	sheet.title = "Шторка"
	for i: int in 3:
		var label: Label = Label.new()
		label.text = "Строка %d" % i
		sheet.body.add_child(label)
	sheet.open(screen)
	return sheet


func open_overlays() -> Array[Node]:
	return get_nodes_in_group(tokens.OVERLAY_GROUP)


func press_escape() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	Input.parse_input_event(key)
	await frames(1)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await frames(1)


func mouse_button(pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = pos
	event.global_position = pos
	return event


func mouse_motion(pos: Vector2, speed: float) -> InputEventMouseMotion:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	event.velocity = Vector2(0.0, speed)
	return event


func test_confirm() -> void:
	print("confirm() — диалог с заголовком, текстом и фокусом на «Отмена»")
	await fresh_screen()
	sounds.clear()
	var dialog: Control = open_dialog()
	await frames(2)
	check(dialog.get_parent() == screen and dialog.visible and dialog.is_open, "диалог открыт поверх экрана")
	check(open_overlays() == [dialog], "диалог — в группе открытых окон")
	check(dialog.get_cancel_button().has_focus(), "фокус на «Отмена»")
	check(dialog.get_ok_button().text == "Купить" and dialog.get_cancel_button().text == "Отмена",
			"кнопки «Купить» и «Отмена»")
	check(dialog.title == "Купить?" and dialog.text == "Спишется 5 жетонов.", "заголовок и текст")
	check(dialog.get_ok_button().variant == 0, "«Да» — основная зелёная")
	check(dialog.get_meta(&"base_theme") == load(THEME_PATH), "у окна своя тема game_theme")
	check(&"ui_open" in sounds, "звук открытия")
	dialog.close()
	var danger: Control = open_dialog(true)
	check(danger.get_ok_button().variant == 3, "danger — «Да» красная")
	danger.close()
	await wait(0.5)


func test_ok_and_cancel() -> void:
	print("«Да» и «Отмена»: сигналы, закрытие, окно удаляется само")
	await fresh_screen()
	var dialog: Control = open_dialog()
	var events: Array[String] = []
	dialog.confirmed.connect(func() -> void: events.append("да"))
	dialog.canceled.connect(func() -> void: events.append("отмена"))
	dialog.closed.connect(func() -> void: events.append("закрыт"))
	await wait(0.3)
	sounds.clear()
	dialog.get_ok_button().pressed.emit()
	check(events == ["закрыт", "да"], "«Да»: сначала закрылся, потом confirmed (без canceled): %s" % [events])
	check(not dialog.is_open and open_overlays().is_empty(), "сразу вышел из открытых окон")
	check(&"ui_press" in sounds and not &"ui_close" in sounds, "звучит кнопка, без второго звука закрытия")
	dialog.get_ok_button().pressed.emit()
	check(events.size() == 2, "второй «Да» во время ухода ничего не делает")
	await wait(0.5)
	check(not is_instance_valid(dialog), "доиграл уход и удалился")

	dialog = open_dialog()
	events.clear()
	dialog.confirmed.connect(func() -> void: events.append("да"))
	dialog.canceled.connect(func() -> void: events.append("отмена"))
	dialog.get_cancel_button().pressed.emit()
	check(events == ["отмена"], "«Отмена» — canceled, без confirmed")
	await wait(0.5)
	check(not is_instance_valid(dialog), "после «Отмены» удалился")


func test_escape_order() -> void:
	print("Escape закрывает верхнее окно: диалог над шторкой, потом шторку, потом экран")
	await fresh_screen()
	var sheet: Control = open_sheet()
	await wait(0.4)
	var dialog: Control = open_dialog()
	await wait(0.3)
	sounds.clear()
	await press_escape()
	check(not dialog.is_open and sheet.is_open and not screen_closed, "первый Escape — только диалог")
	check(&"ui_close" in sounds, "звук закрытия")
	await press_escape()
	check(not sheet.is_open and not screen_closed, "второй Escape — шторка")
	await wait(0.5)
	await press_escape()
	check(screen_closed, "третий Escape — сам экран")


func test_back_request() -> void:
	print("«Назад» телефона закрывает окно, экран остаётся")
	await fresh_screen()
	var dialog: Control = open_dialog()
	await frames(2)
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(1)
	check(not dialog.is_open and not screen_closed, "закрылся диалог, экран на месте")
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(1)
	check(screen_closed, "второй «назад» — экран")


func test_focus_trap() -> void:
	print("Фокус не уходит за окно и возвращается после закрытия")
	await fresh_screen()
	check(screen_button.has_focus(), "до окна фокус на кнопке экрана")
	var dialog: Control = open_dialog()
	await frames(2)
	dialog.get_ok_button().grab_focus()
	await frames(1)
	screen_button.grab_focus()
	await frames(2)
	check(dialog.get_ok_button().has_focus(), "фокус ушёл за окно — вернулся на последний внутри")
	dialog.close()
	await frames(1)
	check(screen_button.has_focus(), "окно закрыто — фокус снова на кнопке экрана")
	await wait(0.5)


func test_backdrop() -> void:
	print("Касание по затемнению: диалог остаётся, шторка закрывается")
	await fresh_screen()
	var dialog: Control = open_dialog()
	await wait(0.3)
	var backdrop: Control = dialog.get_node("Backdrop")
	backdrop.gui_input.emit(mouse_button(true, Vector2(4, 4)))
	check(dialog.is_open, "диалог касанием мимо не закрыть — выбор явный")
	check(backdrop.mouse_filter == Control.MOUSE_FILTER_STOP, "затемнение ловит касания (экран под ним не нажать)")
	dialog.close()
	check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "уходящее окно касания пропускает")
	await wait(0.3)
	var sheet: Control = open_sheet()
	await wait(0.4)
	sheet.get_node("Backdrop").gui_input.emit(mouse_button(true, Vector2(4, 4)))
	check(not sheet.is_open, "шторка закрывается касанием по затемнению")
	await wait(0.5)


func test_sheet_drag() -> void:
	await sheet_drag(0, "сверху", "вверх")
	await sheet_drag(1, "снизу", "вниз")


## Смахивание шторки с края edge: away — куда она уходит за экран (−1 вверх, 1 вниз)
func sheet_drag(edge: int, edge_name: String, away_name: String) -> void:
	print("Шторку %s смахивают %s: коротко — возвращается, далеко или быстро — закрывается" % [edge_name, away_name])
	var away: float = -1.0 if edge == 0 else 1.0
	await fresh_screen()
	var sheet: Control = open_sheet(edge)
	await wait(0.5)
	var panel: Control = sheet.get_node("Panel")
	if edge == 0:
		check(is_equal_approx(panel.position.y, 0.0), "открытая шторка — у верхнего края")
		check(panel.theme_type_variation == &"PanelSheetTop", "своя вариация: скруглён низ")
	else:
		check(is_equal_approx(panel.position.y + panel.size.y, sheet.size.y), "открытая шторка — у нижнего края")
		check(panel.theme_type_variation == &"PanelSheet", "своя вариация: скруглён верх")
	var grip: Control = panel.find_child("Grip", true, false)
	var header: Control = panel.find_child("Header", true, false)
	var body: Control = panel.find_child("Body", true, false)
	if edge == 0:
		check(grip.get_index() > header.get_index() and header.get_parent() == grip.get_parent(),
				"ручка внизу, под содержимым")
	else:
		check(grip.get_index() < header.get_index(), "ручка наверху, над заголовком")
	check(header.get_global_rect().position.y < body.get_global_rect().position.y, "заголовок над содержимым")
	var start: Vector2 = Vector2(100, panel.position.y + 10)
	grip.gui_input.emit(mouse_button(true, start))
	grip.gui_input.emit(mouse_motion(start + Vector2(0, 10 * away), 50.0 * away))
	check(is_equal_approx(sheet._drop, 10.0), "шторка едет за пальцем %s" % away_name)
	check(is_equal_approx(panel.position.y, -10.0) if edge == 0
			else is_equal_approx(panel.position.y + panel.size.y, sheet.size.y + 10.0), "и уходит за край")
	grip.gui_input.emit(mouse_motion(start - Vector2(0, 30 * away), -50.0 * away))
	check(sheet._drop == 0.0, "от края не тянется")
	grip.gui_input.emit(mouse_motion(start + Vector2(0, 12 * away), 50.0 * away))
	grip.gui_input.emit(mouse_button(false, start + Vector2(0, 12 * away)))
	await wait(0.4)
	check(sheet.is_open and sheet._drop == 0.0, "коротко и медленно — вернулась на место")
	var far: float = panel.size.y * tokens.SHEET_DISMISS_SHARE + 5.0
	header.gui_input.emit(mouse_button(true, start))
	header.gui_input.emit(mouse_motion(start + Vector2(0, far * away), 50.0 * away))
	header.gui_input.emit(mouse_button(false, start + Vector2(0, far * away)))
	check(not sheet.is_open, "утащили за заголовок дальше доли высоты — закрылась")
	await wait(0.5)
	check(not is_instance_valid(sheet), "и удалилась")
	sheet = open_sheet(edge)
	await wait(0.5)
	grip = sheet.find_child("Grip", true, false)
	grip.gui_input.emit(mouse_button(true, start))
	grip.gui_input.emit(mouse_motion(start + Vector2(0, 8 * away), (tokens.SHEET_FLING_SPEED + 100.0) * away))
	grip.gui_input.emit(mouse_button(false, start + Vector2(0, 8 * away)))
	check(not sheet.is_open, "быстрый взмах %s — закрылась" % away_name)
	await wait(0.5)
	sheet = open_sheet(edge)
	await wait(0.5)
	grip = sheet.find_child("Grip", true, false)
	grip.gui_input.emit(mouse_button(true, start))
	grip.gui_input.emit(mouse_motion(start - Vector2(0, 8 * away), -(tokens.SHEET_FLING_SPEED + 100.0) * away))
	grip.gui_input.emit(mouse_button(false, start - Vector2(0, 8 * away)))
	check(sheet.is_open, "быстрый взмах в другую сторону — не закрывает")
	sheet.close()
	await wait(0.5)


func test_sheet_height() -> void:
	print("Длинная шторка не выше доли экрана")
	await fresh_screen()
	var sheet: Control = load(DIR + "sheet.gd").new()
	for i: int in 40:
		var label: Label = Label.new()
		label.text = "Строка %d" % i
		sheet.body.add_child(label)
	sheet.open(screen)
	await wait(0.5)
	var panel: Control = sheet.get_node("Panel")
	check(panel.size.y <= sheet.size.y * tokens.SHEET_MAX_HEIGHT + 0.5,
			"высота %.0f из %.0f" % [panel.size.y, sheet.size.y])
	check(panel.size.x <= tokens.SHEET_WIDTH, "ширина не больше SHEET_WIDTH")
	sheet.close()
	await wait(0.5)


func test_reduced_motion() -> void:
	print("«Меньше анимаций»: диалог без масштаба, шторка не выезжает, а проявляется")
	settings.reduce_motion = true
	await fresh_screen()
	var dialog: Control = open_dialog()
	var dialog_panel: Control = dialog.find_child("Panel", true, false)
	await frames(2)
	check(dialog_panel.scale == Vector2.ONE, "диалог сразу в полный размер")
	dialog.close()
	await wait(0.3)
	check(not is_instance_valid(dialog), "закрылся быстро (проявление короткое)")
	var sheet: Control = open_sheet()
	await frames(2)
	check(sheet._drop == 0.0, "шторка сразу на месте")
	await wait(0.2)
	check(is_equal_approx(sheet.get_node("Panel").modulate.a, 1.0), "и проявилась")
	sheet.close()
	await wait(0.3)
	settings.reduce_motion = false


func test_toast() -> void:
	print("Тост: появляется сверху, новый убирает прежний, уходит сам")
	await fresh_screen()
	var toast_script: GDScript = load(DIR + "toast.gd")
	var first: Control = toast_script.show_message(screen, "Первый", &"check")
	await frames(2)
	check(first.get_text() == "Первый" and first.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"текст, касания не ловит")
	var second: Control = toast_script.show_message(screen, "Второй")
	await frames(2)
	check(not is_instance_valid(first) and get_nodes_in_group(&"ui_toast") == [second], "новый убрал прежний")
	await wait(0.4)
	var panel: Control = second.get_node("Panel")
	check(panel.position.y >= 0.0 and is_equal_approx(panel.modulate.a, 1.0), "виден сверху")
	await wait(tokens.TOAST_TIME + 0.5)
	check(not is_instance_valid(second), "через TOAST_TIME ушёл и удалился")


func test_wallet() -> void:
	print("Кошелёк: wallet_changed и прокрутка числа")
	var before: int = progress.wallet_tokens
	var changes: Array[int] = []
	var on_change: Callable = func(count: int) -> void: changes.append(count)
	progress.wallet_changed.connect(on_change)
	await fresh_screen()
	var chip: Control = load(DIR + "wallet_chip.tscn").instantiate()
	screen.add_child(chip)
	await frames(1)
	check(chip.get_text() == str(before), "показывает кошелёк игрока")
	sounds.clear()
	progress.add_to_wallet(10)
	check(changes == [before + 10], "add_to_wallet — сигнал wallet_changed с новым числом")
	await wait(tokens.DURATION_TRANSITION / 3.0)
	check(chip.shown > before and chip.shown < before + 10, "число прокручивается (сейчас %d)" % chip.shown)
	check(&"token" in sounds, "на прибавке — звук жетона")
	await wait(tokens.DURATION_TRANSITION)
	check(chip.get_text() == str(before + 10), "докрутилось до нового")
	progress.wallet_tokens = before + 10
	check(changes.size() == 1, "то же число — без сигнала")
	settings.reduce_motion = true
	progress.add_to_wallet(-10)
	check(chip.get_text() == str(before), "«Меньше анимаций» — число сразу")
	settings.reduce_motion = false
	progress.wallet_changed.disconnect(on_change)


func test_card() -> void:
	print("Карточка: выбранная, нажатие целиком, Enter")
	await fresh_screen()
	var card: Control = load(DIR + "card.tscn").instantiate()
	card.custom_minimum_size = Vector2(100, 60)
	screen.add_child(card)
	await frames(2)
	check(card.theme_type_variation == &"PanelCard" and card.focus_mode == Control.FOCUS_NONE,
			"обычная — не нажимается и без фокуса")
	card.selected = true
	check(card.theme_type_variation == &"PanelCardSelected", "выбранная — своя вариация")
	var presses: Array[int] = [0]
	card.pressed.connect(func() -> void: presses[0] += 1)
	card._gui_input(mouse_button(true, Vector2(10, 10)))
	card._gui_input(mouse_button(false, Vector2(10, 10)))
	check(presses[0] == 0, "не interactive — нажатий нет")
	card.interactive = true
	sounds.clear()
	card._gui_input(mouse_button(true, Vector2(10, 10)))
	await wait(0.1)
	check(card.scale.x < 1.0, "нажата — сжимается")
	card._gui_input(mouse_button(false, Vector2(10, 10)))
	check(presses[0] == 1 and &"ui_press" in sounds, "отпустили на карточке — pressed и звук")
	card._gui_input(mouse_button(true, Vector2(10, 10)))
	card._gui_input(mouse_button(false, Vector2(500, 300)))
	check(presses[0] == 1, "увели палец с карточки — не нажата")
	var accept: InputEventAction = InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	card._gui_input(accept)
	check(presses[0] == 2, "Enter — нажата")
	await wait(tokens.SPRING_DURATION + 0.1)
	check(card.scale.is_equal_approx(Vector2.ONE), "пружина вернула масштаб")


func test_badge() -> void:
	print("Значок: тоны и текст")
	await fresh_screen()
	var badge: Control = load(DIR + "badge.tscn").instantiate()
	badge.text = "Рекорд"
	screen.add_child(badge)
	var styles: Array[StringName] = [&"Badge", &"BadgeGold", &"BadgeDanger", &"BadgeWarning", &"BadgeNeutral"]
	var ok: bool = true
	for tone: int in styles.size():
		badge.tone = tone
		ok = ok and badge.theme_type_variation == styles[tone]
	check(ok, "каждый тон — своя вариация темы")
	badge.tone = 2
	var label: Label = badge.find_children("*", "Label", true, false)[0]
	check(label.theme_type_variation == &"LabelBadgeOnDark" and label.text == "Рекорд",
			"на красном текст белый")
	badge.tone = 1
	check(label.theme_type_variation == &"LabelBadge", "на золотом — ink")


func test_ring() -> void:
	print("Кольцо прогресса: значение в пределах, плавно и сразу")
	await fresh_screen()
	var ring: Control = load(DIR + "progress_ring.tscn").instantiate()
	screen.add_child(ring)
	ring.value = 1.5
	check(ring.value == 1.0, "больше 1 — 1")
	ring.value = -1.0
	check(ring.value == 0.0, "меньше 0 — 0")
	check(ring.custom_minimum_size == Vector2.ONE * tokens.RING_SIZE, "размер RING_SIZE")
	ring.small = true
	check(ring.custom_minimum_size == Vector2.ONE * tokens.RING_SIZE_SMALL, "маленькое — RING_SIZE_SMALL")
	ring.animate_to(0.5)
	await frames(3)
	check(ring.value > 0.0 and ring.value < 0.5, "animate_to — плавно")
	await wait(tokens.DURATION_NORMAL)
	check(is_equal_approx(ring.value, 0.5), "дошло до 0.5")
	settings.reduce_motion = true
	ring.animate_to(0.8)
	await frames(1)
	check(is_equal_approx(ring.value, 0.8), "«Меньше анимаций» — сразу")
	settings.reduce_motion = false


func test_gallery() -> void:
	print("Витрина: новые компоненты и кнопки окон")
	if is_instance_valid(screen):
		screen.free()
	var gallery: Control = load(GALLERY).instantiate()
	root.add_child(gallery)
	await frames(2)
	for button_name: String in ["OpenDialog", "OpenDangerDialog", "OpenSheetTop", "OpenSheetBottom", "ShowToast"]:
		check(gallery.find_child(button_name, true, false) != null, "кнопка %s" % button_name)
	check(gallery.find_child("Wallet", true, false) != null, "кошелёк на витрине")
	gallery.find_child("OpenSheetBottom", true, false).pressed.emit()
	await wait(0.4)
	check(open_overlays().size() == 1 and open_overlays()[0].edge == 1, "шторка снизу открывается с витрины")
	await press_escape()
	await wait(0.4)
	gallery.find_child("OpenSheetTop", true, false).pressed.emit()
	await wait(0.4)
	check(open_overlays().size() == 1 and open_overlays()[0].edge == 0, "шторка сверху открывается с витрины")
	await press_escape()
	check(open_overlays().is_empty() and is_instance_valid(gallery), "Escape закрыл шторку, витрина на месте")
	gallery.free()
