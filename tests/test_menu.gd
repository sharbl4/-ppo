extends SceneTree

## Тест клиента игры: заставка (сама через 1.5 с и пропуск клавишей), главное меню
## и все экраны из него, «Назад» — кнопкой, Escape и кнопкой «назад» телефона,
## карточки выбора уровня (рекорд / «не пройден» / «в разработке») и запуск уровня,
## настройки поверх паузы (Escape и «назад» закрывают их, а пауза остаётся),
## экран победы, рамка фокуса только после клавиатуры, Escape в главном меню
## спрашивает «Выйти из игры?». Последней проверкой «назад» телефона в главном меню
## закрывает игру: тест завершается кодом 0 сам. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_menu.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const SPLASH: String = "res://ui/menus/splash.tscn"
const MAIN_MENU: String = "res://ui/menus/main_menu.tscn"
const WIN_SCREEN: String = "res://ui/screens/win_screen.tscn"
const SANDBOX: String = "res://levels/sandbox/level_sandbox.tscn"
const CENTRAL: String = "res://levels/main/level_01_central.tscn"
const REMOVED_SOVIET: String = "res://levels/main/level_02_soviet.tscn"

# Кнопка главного меню -> корень экрана, который она открывает
const SCREENS: Dictionary = {
	"PlayButton": "LevelSelect",
	"ShopButton": "Shop",
	"MyLevelsButton": "MyLevels",
	"CreditsButton": "Credits",
	"CopyrightButton": "Copyright",
}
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
	save_store.reload()

	await test_splash()
	await test_main_menu_screens()
	await test_level_select()
	await test_settings_from_menu()
	await test_settings_over_pause()
	await test_win_screen()
	await test_focus_frame()
	await test_quit_dialog()

	# Дальше игра закрывается сама — убираем папку теста заранее
	user_dir.cleanup()
	print("Итого провалов: ", failed)
	if failed > 0:
		quit(1)
		return
	await test_go_back_quits()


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


## Ждать, пока узел удалится (окно доиграет уход), не дольше max_sec
func wait_freed(node: Node, max_sec: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(max_sec * 1000.0)
	while is_instance_valid(node) and Time.get_ticks_msec() < end:
		await process_frame
	return not is_instance_valid(node)


## Ждём сцену с таким корнем не дольше max_sec настоящих секунд. true — дождались
func wait_scene(scene_name: String, max_sec: float = 1.0) -> bool:
	var end: int = Time.get_ticks_msec() + int(max_sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			await frames(2)
			return true
	return false


func open(path: String, scene_name: String) -> void:
	change_scene_to_file(path)
	await wait_scene(scene_name)


func press_key(keycode: Key) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	Input.parse_input_event(key)
	await frames(1)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await frames(1)


## Кнопка «назад» на телефоне — движок рассылает её всем узлам от корня
func go_back_request() -> void:
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(1)


## Касание (мышь) в точке игрового экрана (координаты 640×360).
## Событие идёт в координатах окна: headless-окно маленькое и растянуто,
## поэтому точку переводим — иначе (4, 4) окна попадает в кнопку «Назад»
func click(pos: Vector2) -> void:
	var window_pos: Vector2 = root.get_final_transform() * pos
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = window_pos
	event.global_position = window_pos
	event.pressed = true
	Input.parse_input_event(event)
	await frames(1)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await frames(1)


## Видна ли рамка фокуса у кнопок на экране root
func focus_frame_shown(screen_root: Control) -> bool:
	return not screen_root.theme.get_stylebox(&"focus", &"Button") is StyleBoxEmpty


func button(path: String) -> Button:
	return current_scene.get_node(path)


func test_splash() -> void:
	print("Заставка")
	var start: int = Time.get_ticks_msec()
	change_scene_to_file(SPLASH)
	check(await wait_scene("Splash"), "заставка открылась")
	check(await wait_scene("MainMenu", 3.0), "сама ушла в главное меню")
	var shown: float = (Time.get_ticks_msec() - start) / 1000.0
	check(shown >= 1.4, "показывалась %.1f с (≥ 1.5)" % shown)
	check(ProjectSettings.get_setting("application/run/main_scene") == SPLASH, "заставка — главная сцена")

	change_scene_to_file(SPLASH)
	await wait_scene("Splash")
	start = Time.get_ticks_msec()
	await press_key(KEY_SPACE)
	check(await wait_scene("MainMenu", 0.5), "клавиша пропускает заставку (%d мс)" % (Time.get_ticks_msec() - start))


func test_main_menu_screens() -> void:
	print("Главное меню и экраны из него")
	await open(MAIN_MENU, "MainMenu")
	check(button("%ExitButton").visible == (not OS.has_feature("mobile") or OS.has_feature("aurora")),
			"«Выход» на ПК виден")
	check(not is_quit_on_go_back(), "в меню «назад» решает игра, а не система")
	for button_name: String in SCREENS:
		var screen: String = SCREENS[button_name]
		# Три способа вернуться: кнопка «Назад», Escape, «назад» телефона
		for way: String in ["кнопка «Назад»", "Escape", "«назад» телефона"]:
			button("%" + button_name).pressed.emit()
			if not await wait_scene(screen):
				check(false, "%s открывает %s" % [button_name, screen])
				await open(MAIN_MENU, "MainMenu")
				continue
			if screen == "Copyright" and way == "кнопка «Назад»":
				var copy: RichTextLabel = current_scene.get_node("%Copy")
				var licenses: Button = current_scene.get_node("%LicensesButton")
				check(copy.text.contains("SHERTWG") and copy.text.contains("OpenStreetMap"),
						"экран авторского права показывает сведения об игре и карте")
				licenses.pressed.emit()
				check(copy.text.contains("Jovanny Lemonad") and copy.text.contains("Cole Bemis")
						and copy.text.contains("SIL Open Font License") and copy.text.contains("Godot Engine"),
						"лицензионные уведомления доступны без сети")
				licenses.pressed.emit()
				check(copy.text.contains("Карта маршрута"), "можно вернуться к сведениям об игре")
			match way:
				"кнопка «Назад»":
					(current_scene.find_child("BackButton", true, false) as Button).pressed.emit()
				"Escape":
					await press_key(KEY_ESCAPE)
				_:
					await go_back_request()
			check(await wait_scene("MainMenu"), "%s: %s → главное меню" % [screen, way])


func card_text(card: Node) -> String:
	var texts: PackedStringArray = []
	for label: Node in card.find_children("*", "Label", true, false):
		texts.append(label.text)
	return " | ".join(texts).to_lower()


## Первый готовый (не в работе) и не пройденный уровень; таких нет — 0
func first_ready_not_completed() -> int:
	var levels: GDScript = load("res://core/levels.gd")
	for i: int in levels.LIST.size():
		if levels.LIST[i]["kind"] in ["story", "main"] and levels.is_ready(i) and levels.is_unlocked(i) and not levels.is_completed(i):
			return i
	return 0


## Уровни в работе (wip): в обычной сборке — «в разработке» и не сыграть, в отладочной —
## играбельны с бейджем «в работе». На них экран по умолчанию не открывается
func test_wip_levels() -> void:
	var levels: GDScript = load("res://core/levels.gd")
	var wip: Array[int] = []
	for i: int in levels.LIST.size():
		if levels.is_wip(i) and levels.exists(i):
			wip.append(i)
	if wip.is_empty():
		print("  (уровней в работе со сценой нет — проверка wip пропущена)")
		return
	check(levels.show_wip == OS.is_debug_build(), "уровни в работе играбельны только в отладочной сборке")
	var carousel: Control = current_scene.get_node("%Carousel")
	var debug_ok: bool = true
	for i: int in wip:
		var card: Control = carousel.get_item(i)
		if not card.get_meta(&"playable") or not "в работе" in card_text(card):
			debug_ok = false
	check(debug_ok, "отладочная сборка: уровни в работе играбельны, бейдж «в работе»")
	check(not levels.is_wip(carousel.current), "экран открылся не на уровне в работе")
	carousel.select(wip[0], false)
	check(not current_scene.get_node("%PlayButton").disabled, "отладочная: «Играть» на уровне в работе включена")

	levels.show_wip = false
	await open("res://ui/menus/level_select.tscn", "LevelSelect")
	carousel = current_scene.get_node("%Carousel")
	var release_ok: bool = true
	for i: int in wip:
		var card: Control = carousel.get_item(i)
		if card.get_meta(&"playable") or not "в разработке" in card_text(card) or "в работе" in card_text(card):
			release_ok = false
	check(release_ok, "обычная сборка: уровни в работе — «в разработке», не сыграть")
	carousel.select(wip[0], false)
	check(current_scene.get_node("%PlayButton").disabled, "обычная: «Играть» на уровне в работе выключена")
	levels.show_wip = OS.is_debug_build()
	await open("res://ui/menus/level_select.tscn", "LevelSelect")


func test_level_select() -> void:
	print("Выбор уровня")
	progress.records = {}
	await open("res://ui/menus/level_select.tscn", "LevelSelect")
	var carousel: Control = current_scene.get_node("%Carousel")
	var list: Array = load("res://core/levels.gd").LIST
	check(carousel.item_count() == list.size(), "карточек столько же, сколько уровней (%d)" % list.size())
	var levels: GDScript = load("res://core/levels.gd")
	var chapter_one: int = levels.find(levels.CHAPTER_ONE)
	var chapter_two: int = levels.find(levels.CHAPTER_TWO)
	check(levels.find(REMOVED_SOVIET) == -1 and not ResourceLoader.exists(REMOVED_SOVIET),
			"Советский округ удалён из списка и из игры")
	var first: Control = carousel.get_item(chapter_one)
	check(first.get_meta(&"playable") and "глава 1" in card_text(first), "глава 1 открыта")
	check(carousel.current == chapter_one, "выбор открывается на главе 1")
	check(not carousel.get_item(chapter_two).get_meta(&"playable"), "глава 2 закрыта до посадки в автобус")
	check(carousel.item_count() == 6, "ровно шесть сюжетных карточек")
	for removed: String in levels.RETIRED:
		check(levels.find(removed) == -1, "внесюжетный уровень скрыт: " + removed)
	check_level_cards_fit(carousel)
	var future_ok: bool = true
	for i in range(1, carousel.item_count()):
		var card: Control = carousel.get_item(i)
		var exists: bool = ResourceLoader.exists(list[i]["path"])
		if not exists and (card.get_meta(&"playable") or not "в разработке" in card_text(card)):
			future_ok = false
	check(future_ok, "несделанные уровни — не сыграть, «в разработке»")
	await test_wip_levels()
	# Экран открыт заново — карусель новая
	carousel = current_scene.get_node("%Carousel")
	check("глава 6" in card_text(carousel.get_item(5)), "последняя карточка — глава 6")
	carousel.select(carousel.item_count() - 1, false)
	check(current_scene.get_node("%PlayButton").disabled, "на закрытой карточке «Играть» выключена")
	carousel.select(chapter_one, false)
	check(not current_scene.get_node("%PlayButton").disabled, "на открытой — включена")

	# Отладочная клавиша U: «открыть все уровни» до выхода, повторно — выключить
	var header: Control = current_scene.get_node("%Header")
	await press_key(KEY_U)
	check(levels.debug_unlock_all and "всё открыто" in header.title, "U — все уровни открыты (отладка)")
	check(current_scene.get_node("%Carousel").item_count() == list.size(),
			"карточки перестроены")
	check_level_cards_fit(carousel)
	await press_key(KEY_U)
	check(not levels.debug_unlock_all and not "всё открыто" in header.title, "U ещё раз — как было")

	progress.records = {CENTRAL: {"time": 83.4, "score": 120}}
	await open(MAIN_MENU, "MainMenu")
	await open("res://ui/menus/level_select.tscn", "LevelSelect")
	carousel = current_scene.get_node("%Carousel")
	check(levels.next_main(CENTRAL) != REMOVED_SOVIET, "после финиша нет перехода в Советский округ")
	progress.mark_level_completed(levels.CHAPTER_ONE)
	await open(MAIN_MENU, "MainMenu")
	await open("res://ui/menus/level_select.tscn", "LevelSelect")
	carousel = current_scene.get_node("%Carousel")
	var start: int = first_ready_not_completed()
	check(carousel.current == start and start == chapter_two, "после главы 1 открывается «Двойник»")
	check(progress.get_record(CENTRAL).get("score") == 120, "рекорд убранной сцены сохранился")
	check_level_cards_fit(carousel)
	var router := root.get_node("UiRouter")
	router.allow_level_fixtures = false
	for removed: String in levels.RETIRED:
		game_state.change_level(removed)
		await frames(3)
		check(await wait_scene("LevelSelect"), "старый маршрут возвращает к выбору глав")
	router.allow_level_fixtures = true

	current_scene.get_node("%PlayButton").pressed.emit()
	check(await wait_scene("TheDouble", 2.0), "«Играть» продолжает с главы 2")
	for i in 30:
		await physics_frame
		if game_state.timer_running:
			break
	check(game_state.timer_running, "уровень пошёл")
	progress.records = {}


func check_level_cards_fit(carousel: Control) -> void:
	var selected: int = carousel.current
	var all_fit: bool = true
	var visible_area := Rect2(Vector2.ZERO, carousel.size)
	for i: int in carousel.item_count():
		carousel.select(i, false)
		var card: Control = carousel.get_item(i)
		var drawn: Rect2 = card.get_transform() * Rect2(Vector2.ZERO, card.size)
		all_fit = all_fit and visible_area.encloses(drawn)
	carousel.select(selected, false)
	check(all_fit, "выбранные карточки полностью внутри карусели")
	check(current_scene.get_node("%Dots").count == carousel.item_count(), "у каждой карточки одна точка")


func test_settings_from_menu() -> void:
	print("Настройки из меню")
	await open(MAIN_MENU, "MainMenu")
	button("%SettingsButton").pressed.emit()
	await frames(1)
	var sheet: Control = current_scene.get_node_or_null("SettingsSheet")
	check(sheet != null and sheet.is_open and sheet.edge == 0, "настройки — шторка сверху поверх меню")
	check(current_scene.name == "MainMenu", "меню осталось под шторкой")
	var names: PackedStringArray = sheet.tabs.tabs
	check(names == PackedStringArray(["Звук", "Экран", "Кнопки", "Игра", "Доступность", "Данные"]),
			"вкладки: " + ", ".join(names))
	var controls: Dictionary = sheet.controls
	await frames(4)
	var volume_row: HBoxContainer = controls["music"].get_parent()
	var value_label: Label = volume_row.get_child(volume_row.get_child_count() - 1)
	var scroll: ScrollContainer = sheet._scroll
	var visible_right: float = scroll.get_global_rect().end.x
	if scroll.get_v_scroll_bar().visible:
		visible_right = scroll.get_v_scroll_bar().get_global_rect().position.x
	check(value_label.get_global_rect().end.x <= visible_right + 0.5,
			"ползунок музыки и значение помещаются до полосы прокрутки")
	var tab_bar: ScrollContainer = sheet.tabs.get_parent()
	check(not tab_bar.get_h_scroll_bar().visible, "все шесть вкладок настроек помещаются на штатной ширине")
	check(controls["music"].get_class() == "HSlider" and controls["show_timer"].get_class() == "Button"
			and controls.has("reduce_motion") and controls.has("battery_saver")
			and controls.has("keep_screen_on"), "ползунки и мобильные настройки на месте")
	controls["music"].value = 0.35
	check(is_equal_approx(settings.music_volume, 0.35), "ползунок музыки применился сразу")
	controls["show_timer"].button_pressed = false
	check(not settings.show_timer, "тумблер таймера применился сразу")
	sheet.tabs.select(5)
	await frames(2)
	check(sheet.tabs.current == 5 and sheet.find_child("ResetButton", true, false).is_visible_in_tree(),
			"вкладка «Данные» открывается")
	sheet.find_child("ResetButton", true, false).pressed.emit()
	await frames(1)
	var dialog: Node = current_scene.get_node_or_null("ResetDialog")
	check(dialog != null and dialog.is_open, "«Сбросить прогресс» — с подтверждением поверх шторки")
	await press_key(KEY_ESCAPE)
	check(not dialog.is_open and sheet.is_open, "Escape — сначала диалог, шторка осталась")
	await press_key(KEY_ESCAPE)
	check(not sheet.is_open and current_scene.name == "MainMenu", "Escape ещё раз — шторка закрылась, меню на месте")
	check(await wait_freed(sheet, 1.0), "шторка ушла и удалилась")
	var file: FileAccess = FileAccess.open(save_file, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	check(is_equal_approx(data["settings"]["music"], 0.35) and data["settings"]["show_timer"] == false,
			"настройки записаны в save.json")
	settings.set_value("music", settings.DEFAULT_MUSIC_VOLUME)
	settings.set_value("show_timer", true)


func test_settings_over_pause() -> void:
	print("Настройки поверх паузы")
	game_state.reset_game()
	await open(SANDBOX, "LevelSandbox")
	for i in 30:
		await physics_frame
		if game_state.timer_running:
			break
	await frames(3)
	var pause: CanvasLayer = current_scene.get_node("PauseScreen")
	game_state.pause_game()
	await frames(1)
	check(pause.is_shown() and paused, "пауза открыта")
	for way: String in ["Escape", "«назад» телефона"]:
		pause.get_button("SettingsButton").pressed.emit()
		await frames(1)
		var settings_screen: Node = pause.get("settings")
		check(settings_screen != null and settings_screen.is_inside_tree() and settings_screen.edge == 0,
				"«Настройки» — шторка сверху поверх паузы")
		if way == "Escape":
			await press_key(KEY_ESCAPE)
		else:
			await go_back_request()
		await frames(1)
		check(pause.get("settings") == null and not settings_screen.is_open, way + " закрывает настройки")
		check(await wait_freed(settings_screen, 1.0), way + ": шторка ушла и удалилась")
		check(pause.is_shown() and paused and game_state.paused_by_player, way + ": пауза осталась")
	await press_key(KEY_ESCAPE)
	check(not paused and not pause.is_shown(), "Escape ещё раз — игра продолжается")
	game_state.pause_game()
	await frames(1)
	pause.get_button("MenuButton").pressed.emit()
	check(await wait_scene("MainMenu"), "из паузы — в меню")


func test_win_screen() -> void:
	print("Экран победы")
	await open(WIN_SCREEN, "WinScreen")
	await go_back_request()
	check(await wait_scene("MainMenu"), "«назад» телефона → главное меню")


func test_focus_frame() -> void:
	print("Рамка фокуса — только после клавиатуры")
	await open(MAIN_MENU, "MainMenu")
	await click(Vector2(4, 4))
	check(not focus_frame_shown(current_scene), "после касания рамки нет")
	await press_key(KEY_DOWN)
	check(focus_frame_shown(current_scene), "после стрелки рамка видна")
	await click(Vector2(4, 4))
	check(not focus_frame_shown(current_scene), "касание снова прячет")
	await press_key(KEY_TAB)
	check(focus_frame_shown(current_scene), "Tab показывает")
	button("%CreditsButton").pressed.emit()
	await wait_scene("Credits")
	check(focus_frame_shown(current_scene), "режим клавиатуры держится на другом экране")
	await click(Vector2(4, 4))
	check(not focus_frame_shown(current_scene), "и прячется там касанием")

	game_state.reset_game()
	await open(SANDBOX, "LevelSandbox")
	for i in 30:
		await physics_frame
		if game_state.timer_running:
			break
	await frames(3)
	var pause_root: Control = current_scene.get_node("PauseScreen/Root")
	game_state.pause_game()
	await frames(1)
	check(not focus_frame_shown(pause_root), "пауза после касаний — без рамки")
	await press_key(KEY_DOWN)
	check(focus_frame_shown(pause_root), "пауза: стрелка показывает рамку")
	await click(Vector2(4, 4))
	check(not focus_frame_shown(pause_root), "пауза: касание прячет")
	game_state.resume_game()
	await frames(1)


func test_quit_dialog() -> void:
	print("Escape в главном меню — «Выйти из игры?»")
	await open(MAIN_MENU, "MainMenu")
	await press_key(KEY_ESCAPE)
	await frames(2)
	var dialog: Control = current_scene.get_node_or_null("QuitDialog")
	check(dialog != null and dialog.visible, "окно «Выйти из игры?» открылось, игра идёт")
	if dialog == null:
		return
	check(dialog.get_cancel_button().has_focus(), "фокус на «Отмена»")
	var quits: bool = false
	for connection: Dictionary in dialog.confirmed.get_connections():
		var handler: Callable = connection["callable"]
		if handler.get_object() == current_scene and handler.get_method() == &"go_back":
			quits = true
	check(quits, "«Выйти» закрывает игру")
	await press_key(KEY_ESCAPE)
	await frames(2)
	check(not dialog.is_open and current_scene.name == "MainMenu",
			"Escape ещё раз — окно закрылось, остались в меню")
	check(await wait_freed(dialog, 1.0), "окно доиграло уход и удалилось")
	await press_key(KEY_ESCAPE)
	await frames(2)
	dialog = current_scene.get_node_or_null("QuitDialog")
	check(dialog != null, "окно открывается снова")
	if dialog != null:
		dialog.get_cancel_button().pressed.emit()
		check(await wait_freed(dialog, 1.0), "«Отмена» закрывает окно")


func test_go_back_quits() -> void:
	print("«назад» телефона в главном меню закрывает игру (тест должен завершиться сам с кодом 0)")
	await open(MAIN_MENU, "MainMenu")
	await go_back_request()
	await frames(30)
	print("  ПРОВАЛ: игра не закрылась")
	quit(1)
