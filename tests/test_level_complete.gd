extends SceneTree

## Тест экрана итогов уровня (ui/level_complete) и финального экрана победы:
## числа на итогах совпадают с GameState, «новый рекорд!» и звук new_record —
## только при рекорде, строки появляются по очереди (касание пропускает и не
## нажимает кнопку), рекорд мерцает, а с «меньше вспышек» — нет, кнопки «Дальше»,
## «Финал», «К уровням», «Заново» (счёт откатывается), «В меню», Escape и «назад»,
## отладочная скорость держится при «Дальше», экран победы — общий счёт и время,
## следующий уровень по умолчанию — из Levels.LIST (next_level финиша — переопределение). Запуск:
##   timeout 120 <godot> --headless --path . -s tests/test_level_complete.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const SANDBOX: String = "res://levels/sandbox/level_sandbox.tscn"
const CENTRAL: String = "res://levels/main/level_01_central.tscn"
const METRO: String = "res://levels/main/level_metro.tscn"
const LEVEL_COMPLETE: String = "res://ui/screens/level_complete.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
# Уровень не из Levels.LIST: простая сцена, которую тест сам кладёт в свою папку
var other_level_path: String
var save_file: String
var game_state: Node
# Звуки, сыгранные с последнего clear
var sounds: Array[StringName] = []
var save_store: Node
var settings: Node
var progress: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	other_level_path = user_dir.path("test_level_complete_other.tscn")
	save_file = user_dir.path("save.json")
	game_state = root.get_node("GameState")
	save_store = root.get_node("SaveStore")
	settings = root.get_node("Settings")
	progress = root.get_node("Progress")
	save_store.save_path = save_file
	DirAccess.remove_absolute(save_file)
	make_other_level()
	save_store.reload()
	root.get_node("Sfx").played.connect(func(id: StringName) -> void: sounds.append(id))

	await test_next_from_list()
	await test_central_finish()
	await test_numbers_and_record()
	await test_no_record()
	await test_skip()
	await test_record_pulse()
	await test_next_keeps_debug_speed()
	await test_replay()
	await test_final_and_win_screen()
	await test_bonus_level()
	await test_menu_and_back()

	settings.set_value("reduce_flashes", false)
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, message: String) -> void:
	if ok:
		print("  ок: ", message)
	else:
		failed += 1
		print("  ПРОВАЛ: ", message)


func frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


## Подождать sec настоящих секунд (анимация итогов идёт по часам)
func wait(sec: float) -> void:
	var end: int = Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func wait_scene(scene_name: String, max_sec: float = 2.0) -> bool:
	var end: int = Time.get_ticks_msec() + int(max_sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			await frames(2)
			return true
	return false


## Надпись строки итогов (строки собираются в коде); нет такой строки — null
func stat(label_name: String) -> Label:
	return current_scene.find_child(label_name, true, false)


func text(label_name: String) -> String:
	return stat(label_name).text


func button(name: String) -> Button:
	return current_scene.get_node("%" + name)


## Пройти песочницу: level_time секунд, gained очков и tokens жетонов за уровень.
## next_level — переопределение у финиша (пусто — по Levels.LIST). Ждём экран итогов
## Сцена «другого уровня» (не из Levels.LIST): на неё ведёт next_level финиша
func make_other_level() -> void:
	var other: Node2D = Node2D.new()
	other.name = "OtherLevel"
	var packed: PackedScene = PackedScene.new()
	packed.pack(other)
	ResourceSaver.save(packed, other_level_path)
	other.free()


## last — как будто песочница последний основной уровень (после неё на диске могут
## быть настоящие уровни, а тесту нужен «Финал»). Переход к итогам отложен, поэтому
## подменить следующий уровень сразу после финиша успеваем
func finish_sandbox(next_level: String, level_time: float, gained: int, tokens: int,
		last: bool = false) -> void:
	change_scene_to_file(SANDBOX)
	await wait_scene("LevelSandbox")
	for i in 30:
		await physics_frame
		if game_state.timer_running:
			break
	game_state.add_score(gained)
	game_state.add_tokens(tokens)
	game_state.level_time = level_time
	var finish: Area2D = current_scene.get_node("FinishGates")
	finish.set("next_level", next_level)
	sounds.clear()
	finish.call("_on_body_entered", current_scene.get_node("Player"))
	if last:
		game_state.last_level_path = load("res://core/levels.gd").CHAPTER_SIX
		game_state.last_next_level = ""
	check(await wait_scene("LevelComplete"), "финиш открывает итоги уровня")
	# Итоги открываются под шторкой (UiRouter): касания до экрана доходят, когда она поднялась
	var router: Node = root.get_node("UiRouter")
	var end: int = Time.get_ticks_msec() + 1000
	while router.is_busy() and Time.get_ticks_msec() < end:
		await process_frame


## Дождаться, пока появятся все строки и кнопки
func wait_reveal() -> void:
	for i in 60:
		if not current_scene.get("revealing"):
			break
		await wait(0.05)
	await frames(1)


func rows_shown() -> bool:
	for row: Control in current_scene.get("rows"):
		if row.modulate.a < 1.0:
			return false
	return true


func buttons_shown() -> bool:
	for name: String in ["NextButton", "RestartButton", "MenuButton"]:
		if button(name).disabled:
			return false
	return current_scene.get_node("%Buttons").modulate.a == 1.0


## Клик мышью в точку экрана (координаты экрана игры 640×360)
func click(pos: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_final_transform() * pos
	event.global_position = event.position
	event.pressed = true
	Input.parse_input_event(event)
	await frames(1)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await frames(1)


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


func test_next_from_list() -> void:
	print("Следующий уровень — по Levels.LIST")
	var levels: GDScript = load("res://core/levels.gd")
	var list: Array = levels.LIST
	var mains: Array = []
	for level: Dictionary in list:
		if level["kind"] == "story":
			mains.append(level["path"])
	var in_order: bool = true
	for i in mains.size() - 1:
		if levels.next_in_list(mains[i]) != mains[i + 1]:
			in_order = false
	check(in_order, "за каждым основным — следующий основной по списку")
	check(levels.next_in_list(mains[-1]) == "", "после последнего основного — пусто (финал)")
	check(levels.next_in_list(METRO) == "" and levels.next_main(METRO) == "", "после бонусного — пусто")
	check(levels.next_in_list(other_level_path) == "", "уровня нет в списке — пусто")
	# По умолчанию идём только на уровни, которые можно сыграть: сцена есть, а уровень
	# в работе (wip) — только в отладочной сборке
	var expected: String = ""
	var release: String = ""
	for i in range(levels.find(SANDBOX) + 1, list.size()):
		var index: int = i
		if list[index]["kind"] != "main":
			continue
		if expected == "" and levels.is_available(index):
			expected = list[index]["path"]
		if release == "" and levels.is_ready(index):
			release = list[index]["path"]
	check(levels.next_main(SANDBOX) == expected,
			"после песочницы — первый доступный основной: «%s»" % expected)
	levels.show_wip = false
	check(levels.next_main(SANDBOX) == release,
			"обычная сборка: уровни в работе пропускаются — «%s»" % release)
	levels.show_wip = OS.is_debug_build()

	game_state.reset_game()
	await finish_sandbox("", 30.0, 0, 0)
	check(game_state.last_next_level == expected, "финиш без next_level берёт уровень из списка")
	await wait_reveal()
	check(button("NextButton").text == ("Дальше" if expected != "" else "К уровням"),
			"кнопка — «%s»" % button("NextButton").text)
	game_state.reset_game()
	await finish_sandbox(other_level_path, 30.0, 0, 0)
	check(game_state.last_next_level == other_level_path, "next_level у финиша переопределяет список")
	await wait_reveal()


func test_central_finish() -> void:
	print("Финиш Центрального округа")
	game_state.reset_game()
	change_scene_to_file(CENTRAL)
	if not await wait_scene("CentralDistrict"):
		check(false, "Центральный округ открывается")
		return
	var exit: Area2D = current_scene.get_node("DistrictExit")
	current_scene.call("_on_guard_defeated")
	await frames(2)
	check(exit.monitoring, "после охранника открывается финиш")
	exit.call("_on_body_entered", current_scene.get_node("Player"))
	check(await wait_scene("LevelComplete"), "финиш открывает итоги Центрального округа")
	check(game_state.last_level_path == CENTRAL and game_state.last_next_level.is_empty(),
			"итоги относятся к Центральному округу, перехода в другой район нет")


func test_numbers_and_record() -> void:
	print("Итоги: числа и первый рекорд")
	progress.records = {}
	progress.wallet_tokens = 10
	game_state.reset_game()
	await finish_sandbox(other_level_path, 50.0, 15, 3)
	check(not buttons_shown(), "пока строки появляются, кнопки не нажать")
	check(not game_state.can_pause(), "на итогах пауза не открывается (таймер стоит)")
	check(current_scene.get_node("%LevelTitle").text == "Песочница", "название уровня из списка")
	await wait_reveal()
	var life_bonus: int = game_state.MAX_LIVES * game_state.LIFE_BONUS
	check(text("TimeLabel") == "Время: 00:50.0 — новый рекорд!", text("TimeLabel"))
	check(text("LevelScoreLabel") == "Очки за уровень: %d — новый рекорд!" % (15 + life_bonus),
			text("LevelScoreLabel"))
	check(text("LifeBonusLabel") == "Бонус за жизни: +%d" % life_bonus, text("LifeBonusLabel"))
	check(text("LevelTokensLabel") == "Жетоны за уровень: 3", text("LevelTokensLabel"))
	check(text("WalletLabel") == "Всего жетонов: 13", text("WalletLabel"))
	check(stat("DebugLabel") == null, "без отладки строки «отладка» нет")
	check(sounds.count(&"new_record") == 1, "звук new_record — один раз (%s)" % [sounds])
	check(sounds.count(&"tally") >= 3, "остальные строки — со звуком tally (%d)" % sounds.count(&"tally"))
	check(rows_shown() and buttons_shown(), "в конце видны все строки и кнопки")
	check(button("NextButton").text == "Дальше", "есть следующий уровень — «Дальше»")
	check(button("NextButton").has_focus(), "фокус на «Дальше»")


func test_no_record() -> void:
	print("Итоги хуже рекорда")
	game_state.reset_game()
	await finish_sandbox(other_level_path, 70.0, 0, 0)
	await wait_reveal()
	check(text("TimeLabel") == "Время: 01:10.0 (лучшее 00:50.0)", text("TimeLabel"))
	check(text("LevelScoreLabel").ends_with("(лучший %d)" % (15 + game_state.MAX_LIVES * game_state.LIFE_BONUS)),
			text("LevelScoreLabel"))
	check(not &"new_record" in sounds, "без рекорда звука new_record нет")
	game_state.game_speed = 1.5
	game_state.reset_game()
	await finish_sandbox(other_level_path, 10.0, 0, 0)
	await wait_reveal()
	check(stat("DebugLabel") != null, "с отладочной скоростью — «рекорд не засчитан»")
	check(not "рекорд!" in text("TimeLabel"), "и рекорда нет")
	game_state.game_speed = game_state.DEFAULT_GAME_SPEED


func test_skip() -> void:
	print("Касание пропускает появление и не нажимает кнопку")
	game_state.reset_game()
	await finish_sandbox(other_level_path, 90.0, 0, 0)
	var next_center: Vector2 = button("NextButton").get_global_rect().get_center()
	check(not rows_shown(), "строки ещё появляются")
	await click(next_center)
	check(rows_shown() and buttons_shown(), "после касания видно всё")
	await frames(5)
	check(current_scene.name == "LevelComplete", "касание в месте «Дальше» кнопку не нажало")
	await wait(0.3)
	await click(next_center)
	check(await wait_scene("OtherLevel"), "следующее касание уже нажимает «Дальше»")


func test_record_pulse() -> void:
	print("Рекорд мерцает, с «меньше вспышек» — нет")
	for reduce: bool in [false, true]:
		settings.set_value("reduce_flashes", reduce)
		progress.records = {}
		game_state.reset_game()
		await finish_sandbox(other_level_path, 40.0, 0, 0)
		var label: Label = stat("TimeLabel")
		var row: Control = label.get_parent()
		# Строка появилась (непрозрачна) — потом смотрим, тускнеет ли она
		var appeared: bool = false
		var dimmed: bool = false
		# Окно с запасом: под нагрузкой шторка поднимается дольше
		var end: int = Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < end and not dimmed:
			await process_frame
			if row.modulate.a == 1.0:
				appeared = true
			elif appeared:
				dimmed = true
		var gold: Color = label.get_theme_color(&"font_color")
		var always_gold: bool = appeared and not dimmed and gold.is_equal_approx(UiTokens.GOLD_DARK)
		check(gold.is_equal_approx(UiTokens.GOLD_DARK), "рекорд — золотой")
		if reduce:
			check(always_gold, "с «меньше вспышек» рекорд просто золотой")
		else:
			check(not always_gold, "рекорд мерцает")
		await wait_reveal()
	settings.set_value("reduce_flashes", false)


func test_next_keeps_debug_speed() -> void:
	print("«Дальше» — следующий уровень, отладочная скорость держится")
	game_state.reset_game()
	game_state.game_speed = 1.4
	# Следующий — снова песочница: у испытательного стенда нет level.gd (темпа)
	await finish_sandbox(SANDBOX, 30.0, 0, 0)
	await wait_reveal()
	button("NextButton").pressed.emit()
	check(await wait_scene("LevelSandbox"), "«Дальше» открывает следующий уровень")
	await frames(3)
	check(is_equal_approx(game_state.game_speed, 1.4) and is_equal_approx(Engine.time_scale, 1.4),
			"скорость 1.4 держится (time_scale %.2f)" % Engine.time_scale)
	game_state.game_speed = game_state.DEFAULT_GAME_SPEED


func test_replay() -> void:
	print("«Заново» — тот же уровень, счёт к началу уровня")
	game_state.reset_game()
	# Как будто уже прошли уровень на 100 очков: на его финише start_level()
	game_state.add_score(100)
	game_state.start_level()
	game_state.run_time = 20.0
	var wallet_before: int = progress.wallet_tokens
	await finish_sandbox(other_level_path, 30.0, 7, 2)
	await wait_reveal()
	check(game_state.score > 100 and is_equal_approx(game_state.run_time, 50.0), "после финиша счёт и время выросли")
	button("RestartButton").pressed.emit()
	check(await wait_scene("LevelSandbox"), "«Заново» — снова песочница")
	for i in 30:
		await physics_frame
		if game_state.timer_running:
			break
	check(game_state.score == 100, "счёт откатился к началу уровня (%d)" % game_state.score)
	check(is_equal_approx(game_state.run_time, 20.0), "общее время тоже (%.1f)" % game_state.run_time)
	check(progress.wallet_tokens == wallet_before + 2, "жетоны остались в кошельке")
	check(not progress.get_record(SANDBOX).is_empty(), "рекорд на месте")


func test_final_and_win_screen() -> void:
	print("Последний основной уровень — «Финал», экран победы")
	game_state.reset_game()
	await finish_sandbox("", 25.0, 5, 0, true)
	await wait_reveal()
	check(button("NextButton").text == "Финал", "без следующего уровня — «Финал»")
	var total: int = game_state.score
	button("NextButton").pressed.emit()
	check(await wait_scene("FinalScene"), "«Финал» — финальная сцена")
	check(current_scene.get_node("%HoursLabel").text.begins_with("Спустя "), "финальная сцена: прошло время")
	check(current_scene.get_node("%FinalLabel").text == "Из Омска не выбраться",
			"финальная сцена: итоговый титр")
	current_scene.get_node("%NextButton").pressed.emit()
	check(await wait_scene("WinScreen"), "«Дальше» — экран победы")
	check(current_scene.get_node("%ScoreLabel").text == "Общий счёт: %d" % total,
			current_scene.get_node("%ScoreLabel").text)
	check(current_scene.get_node("%TimeLabel").text == "Общее время: 00:25.0",
			current_scene.get_node("%TimeLabel").text)
	current_scene.get_node("%RestartButton").pressed.emit()
	check(await wait_scene("CrimeAndPunishment"), "«Играть заново» — с первого уровня")
	check(game_state.score == 0 and game_state.run_time == 0.0, "с нуля: счёт и время")


func test_bonus_level() -> void:
	print("Бонусный уровень — «К уровням»")
	game_state.last_level_path = METRO
	game_state.last_next_level = ""
	change_scene_to_file(LEVEL_COMPLETE)
	await wait_scene("LevelComplete")
	check(load("res://core/levels.gd").find(METRO) == -1, "метро отсутствует в каталоге")
	await wait_reveal()
	check(button("NextButton").text == "К уровням", "кнопка «К уровням»")
	button("NextButton").pressed.emit()
	check(await wait_scene("LevelSelect"), "«К уровням» — выбор уровня")


func test_menu_and_back() -> void:
	print("«В меню», Escape и «назад»")
	game_state.last_level_path = SANDBOX
	for way: String in ["кнопка «В меню»", "Escape", "«назад» телефона"]:
		change_scene_to_file(LEVEL_COMPLETE)
		await wait_scene("LevelComplete")
		match way:
			"кнопка «В меню»":
				await wait_reveal()
				button("MenuButton").pressed.emit()
			"Escape":
				# Даже пока строки появляются
				await press_key(KEY_ESCAPE)
			_:
				root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		check(await wait_scene("MainMenu"), way + " → главное меню")
