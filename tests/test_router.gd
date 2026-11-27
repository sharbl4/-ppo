extends SceneTree

## Тест переходов UiRouter: экран → экран (сдвиг, «назад» в обратную сторону), стек экранов
## и previous(), шторка в уровень и из него (опускается, сцена меняется под ней, поднимается,
## не дольше полсекунды, старая сцена замирает, новая оживает после шторки), «Заново»
## под шторкой, прерывание переходов, «Меньше анимаций», мгновенный режим, «Назад» меню
## идёт через стек.
## Запуск:
##   timeout 90 <godot> --headless --path . --fixed-fps 60 -s tests/test_router.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): сцены и скрипты — через load().

const MAIN_MENU: String = "res://ui/menus/main_menu.tscn"
const SHOP: String = "res://ui/menus/shop.tscn"
const CREDITS: String = "res://ui/menus/credits.tscn"
const LEVEL_SELECT: String = "res://ui/menus/level_select.tscn"
const SANDBOX: String = "res://levels/sandbox/level_sandbox.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var tokens: GDScript
var router: Node
var settings: Node
var game_state: Node
var finished: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	save_file = user_dir.path("save.json")
	tokens = load("res://ui/design/tokens.gd")
	router = root.get_node("UiRouter")
	settings = root.get_node("Settings")
	game_state = root.get_node("GameState")
	var save_store: Node = root.get_node("SaveStore")
	save_store.save_path = save_file
	DirAccess.remove_absolute(save_file)
	save_store.reload()
	router.transition_finished.connect(func(path: String) -> void: finished.append(path))
	settings.reduce_motion = false

	await test_screen_transition()
	await test_stack()
	await test_back_button()
	await test_curtain()
	await test_reload()
	await test_interrupt_screen()
	await test_interrupt_curtain()
	await test_reduced_motion()
	await test_instant()
	await test_route_resources()

	settings.reduce_motion = false
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func test_route_resources() -> void:
	var arena := "res://assets/sprites/performance/chapter_05-07.png"
	var metro := "res://assets/sprites/performance/chapter_06-05.png"
	var events: Array[String] = []
	router.route_resource_event.connect(func(phase: String, path: String, _time: int, _ready: bool) -> void:
		events.append(phase + path))
	var owner := Node.new()
	root.add_child(owner)
	router.prepare_stage(owner, arena)
	router.prepare_stage(owner, arena)
	check(events.count("request" + arena) == 1, "повтор запроса ресурса не создаёт вторую загрузку")
	owner.free()
	owner = Node.new()
	root.add_child(owner)
	router.prepare_stage(owner, metro)
	for i: int in 500:
		if "ready" + metro in events:
			break
		OS.delay_msec(1)
		await process_frame
	var texture: Texture2D = router.take_stage(owner, metro)
	check(texture != null, "роутер выдаёт готовый ресурс актуального этапа")
	check(router.take_stage(owner, arena) == null, "ресурс вышедшей сцены не достаётся новой")
	check(router.take_stage(owner, metro) == null, "роутер отдаёт ссылку один раз")
	var next: String = "res://levels/story/chapter_02.tscn"
	router.prepare_stage(owner, next, "PackedScene")
	for i: int in 500:
		if "ready" + next in events:
			break
		OS.delay_msec(1)
		await process_frame
	check(router.take_stage(owner, next) is PackedScene, "роутер подготавливает следующую главу как PackedScene")
	owner.free()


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


## Ждать конца перехода, не дольше max_sec; вернуть, сколько секунд он шёл
func wait_done(max_sec: float = 2.0) -> float:
	var count: int = 0
	while router.is_busy() and count < ceili(max_sec * 60.0):
		await process_frame
		count += 1
	return count / 60.0


func scene_path() -> String:
	return current_scene.scene_file_path if current_scene != null else ""


## Начать с главного меню (через роутер — стек с корня)
func from_main_menu() -> void:
	router.instant = true
	router.go(MAIN_MENU)
	await wait_done()
	router.instant = false
	finished.clear()


func test_screen_transition() -> void:
	print("Экран → экран: новый въезжает со сдвигом, конец — на месте")
	await from_main_menu()
	check(scene_path() == MAIN_MENU, "начали с главного меню")
	game_state.go_to_scene(SHOP)
	check(router.is_busy(), "переход идёт")
	await frames(4)
	var screen: Control = current_scene as Control
	check(scene_path() == SHOP, "магазин уже на экране")
	check(screen.position.x > 0.0, "въезжает справа (вперёд): x = %.1f" % screen.position.x)
	check(not router.get_curtain().visible, "между экранами меню — без шторки")
	var time: float = await wait_done()
	check(not router.is_busy() and finished == [SHOP], "переход закончился, сигнал transition_finished")
	check(screen.position.x == 0.0 and screen.modulate.a == 1.0, "экран на месте и непрозрачный")
	check(time <= tokens.DURATION_SMOOTH + 0.1, "не дольше DURATION_SMOOTH (%.2f с)" % time)
	game_state.go_to_scene(MAIN_MENU, true)
	await frames(4)
	check((current_scene as Control).position.x < 0.0, "«назад» — въезжает слева")
	await wait_done()


func test_stack() -> void:
	print("Стек экранов: вперёд кладёт, назад снимает, главное меню — корень")
	await from_main_menu()
	check(router.get_stack() == PackedStringArray([MAIN_MENU]), "после главного меню стек — только оно")
	router.go(SHOP)
	await wait_done()
	router.go(CREDITS)
	await wait_done()
	check(router.get_stack() == PackedStringArray([MAIN_MENU, SHOP, CREDITS]), "вперёд — наверх стека")
	check(router.previous() == SHOP, "previous() — экран под текущим")
	router.go(SHOP)
	await frames(4)
	check(router.get_stack() == PackedStringArray([MAIN_MENU, SHOP]), "переход на экран из стека снимает всё над ним")
	check((current_scene as Control).position.x < 0.0, "и это анимация «назад»")
	await wait_done()
	router.go(SANDBOX)
	await wait_done()
	check(not router.get_stack().has(SANDBOX), "уровни в стек не попадают")
	game_state.go_to_scene(MAIN_MENU)
	await wait_done()
	check(router.get_stack() == PackedStringArray([MAIN_MENU]), "в главное меню — стек с корня")


func test_back_button() -> void:
	print("«Назад» экрана меню идёт на экран под ним в стеке")
	await from_main_menu()
	router.go(SHOP)
	await wait_done()
	router.go(LEVEL_SELECT)
	await wait_done()
	current_scene.go_back()
	await wait_done()
	check(scene_path() == SHOP, "из выбора уровня «Назад» — в магазин, откуда пришли")
	current_scene.go_back()
	await wait_done()
	check(scene_path() == MAIN_MENU, "из магазина — в главное меню")
	# Сцену открыли мимо роутера (так делают тесты) — «Назад» ведёт в главное меню
	change_scene_to_file(CREDITS)
	await frames(3)
	check(router.previous() == MAIN_MENU, "экрана нет в стеке — previous() главное меню")


func test_curtain() -> void:
	print("Шторка в уровень: опускается, сцена меняется под ней, поднимается")
	await from_main_menu()
	var curtain: Control = router.get_curtain()
	var menu: Node = current_scene
	game_state.go_to_scene(SANDBOX)
	await frames(2)
	check(curtain.visible and curtain.position.y < 0.0, "шторка опускается сверху")
	check(paused, "старая сцена замерла под шторкой")
	check(curtain.find_child("Title", true, false).text == "Песочница", "на шторке — название уровня")
	check(curtain.mouse_filter == Control.MOUSE_FILTER_STOP, "шторка ловит касания")
	check(current_scene == menu, "пока опускается — сцена прежняя")
	await wait(tokens.CURTAIN_COVER)
	check(scene_path() == SANDBOX and curtain.visible, "сцена сменилась под шторкой")
	check(paused and game_state.level_time == 0.0,
			"пока шторка поднимается, уровень стоит: таймер не идёт")
	var time: float = await wait_done()
	check(scene_path() == SANDBOX and not curtain.visible, "шторка поднялась, уровень открыт")
	check(not paused, "и ожил")
	var total: float = tokens.CURTAIN_COVER + time
	check(total <= 0.5 + 0.05, "весь переход ≤ 0,5 с (%.2f)" % total)
	finished.clear()
	game_state.go_to_scene(MAIN_MENU)
	await frames(2)
	check(curtain.visible and curtain.find_child("Title", true, false).text == "", "из уровня — тоже шторка, без названия")
	await wait_done()
	check(scene_path() == MAIN_MENU and finished == [MAIN_MENU], "в главном меню, переход закончен")


func test_reload() -> void:
	print("«Заново» — уровень загружается снова под шторкой")
	router.instant = true
	router.go(SANDBOX)
	await wait_done()
	router.instant = false
	var level: Node = current_scene
	game_state.restart_level()
	await frames(2)
	check(router.get_curtain().visible, "шторка опускается")
	await wait_done()
	check(scene_path() == SANDBOX and current_scene != level, "тот же уровень, новая сцена")
	check(not router.get_curtain().visible, "шторка поднялась")


func test_interrupt_screen() -> void:
	print("Прерывание: второй переход посреди первого доводит его и идёт дальше")
	await from_main_menu()
	router.go(SHOP)
	await frames(4)
	var shop: Control = current_scene as Control
	router.go(CREDITS)
	check(shop.position.x == 0.0 and shop.modulate.a == 1.0, "первый переход сразу в конце")
	await wait_done()
	check(scene_path() == CREDITS and (current_scene as Control).position.x == 0.0, "второй дошёл до конца")
	finished.clear()
	router.go(SHOP)
	router.go(SHOP)
	await wait_done()
	await frames(3)
	check(scene_path() == SHOP and finished == [SHOP], "двойное нажатие — один переход")


func test_interrupt_curtain() -> void:
	print("Прерывание шторки: пока она опускается, цель можно поменять")
	await from_main_menu()
	var menu: Node = current_scene
	router.go(SANDBOX)
	await frames(3)
	router.go(SHOP)
	check(not router.get_curtain().visible, "переход без шторки убрал её сразу")
	await wait_done()
	check(scene_path() == SHOP, "дошли туда, куда позвали последним")
	check(not paused, "пауза снята")
	check(not is_instance_valid(menu) or menu != current_scene, "уровень так и не открылся")
	router.go(SANDBOX)
	await frames(3)
	var y: float = router.get_curtain().position.y
	router.go(SANDBOX)
	check(router.get_curtain().position.y >= y, "повторный вызов продолжает шторку с того же места")
	await wait_done()
	check(scene_path() == SANDBOX and not router.get_curtain().visible, "уровень открыт")
	game_state.go_to_scene(MAIN_MENU)
	await wait_done()


func test_reduced_motion() -> void:
	print("«Меньше анимаций»: без сдвигов, шторка проявляется на месте")
	settings.reduce_motion = true
	await from_main_menu()
	router.go(SHOP)
	await frames(2)
	check((current_scene as Control).position.x == 0.0, "экран без сдвига")
	await wait_done()
	game_state.go_to_scene(SANDBOX)
	await frames(2)
	var curtain: Control = router.get_curtain()
	check(curtain.position.y == 0.0 and curtain.modulate.a < 1.0, "шторка не едет, а проявляется")
	var time: float = await wait_done()
	check(scene_path() == SANDBOX and time <= 2.0 * tokens.DURATION_FAST + 0.1, "и быстро (%.2f с)" % time)
	game_state.go_to_scene(MAIN_MENU)
	await wait_done()
	settings.reduce_motion = false


func test_instant() -> void:
	print("Мгновенный режим: сцена в следующих кадрах, без шторки и сдвига")
	router.instant = true
	router.go(SANDBOX)
	await frames(3)
	check(scene_path() == SANDBOX and not router.get_curtain().visible and not router.is_busy(),
			"уровень открыт сразу")
	router.go(MAIN_MENU)
	await frames(3)
	check(scene_path() == MAIN_MENU and (current_scene as Control).position.x == 0.0, "меню — без сдвига")
	router.instant = false
