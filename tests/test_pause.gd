extends SceneTree

## Тест паузы на настоящем уровне: автопауза при уходе в фон и потере фокуса,
## Escape, кнопка «назад» и кнопка в HUD, таймер на паузе стоит, «Заново» с паузы —
## как после проигрыша, на экранах проигрыша и победы пауза не открывается. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_pause.gd [-- 1.4]
## Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const LEVEL: String = "res://levels/sandbox/level_sandbox.tscn"
const WIN_SCREEN: String = "res://ui/screens/win_screen.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var game_state: Node
var save_store: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	save_file = user_dir.path("save.json")
	game_state = root.get_node("GameState")
	save_store = root.get_node("SaveStore")
	save_store.save_path = save_file
	DirAccess.remove_absolute(save_file)
	# Здесь проверяем паузу, а не переходы: «Заново» и «В меню» — без шторки, сразу
	root.get_node("UiRouter").instant = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		game_state.game_speed = float(args[0])
	print("Скорость игры ", game_state.game_speed)
	game_state.reset_game()

	await test_auto_pause()
	await test_escape_back_and_button()
	await test_restart_from_pause()
	await test_menu_from_pause()
	await test_no_pause_on_game_over()
	await test_no_pause_on_win()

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


func load_level() -> void:
	change_scene_to_file(LEVEL)
	# Уровень меняется в конце кадра, иногда на кадр позже — ждём запуска таймера
	for i in 30:
		await physics_frame
		if game_state.timer_running and current_scene.has_node("PauseScreen"):
			break
	await frames(3)


func pause_screen() -> CanvasLayer:
	return current_scene.get_node("PauseScreen")


## Сообщение от системы — как его рассылает движок: всем узлам от корня
func system(what: int) -> void:
	root.propagate_notification(what)
	await frames(1)


## Нажать и отпустить Escape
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


## Пауза открыта: игра стоит, экран паузы виден
func is_paused_by_player() -> bool:
	return paused and game_state.paused_by_player and pause_screen().is_shown()


## Таймер стоит, пока идут count физических кадров
func timer_stands(count: int) -> bool:
	var start: float = game_state.level_time
	await frames(count)
	return game_state.level_time == start


func test_auto_pause() -> void:
	print("Автопауза")
	await load_level()
	var events: Dictionary = {
		"приложение ушло в фон": Node.NOTIFICATION_APPLICATION_PAUSED,
		"приложение потеряло фокус": Node.NOTIFICATION_APPLICATION_FOCUS_OUT,
		"окно потеряло фокус": Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT,
	}
	for text: String in events:
		Input.action_press("move_right")
		Input.action_press("jump")
		await frames(5)
		await system(events[text])
		check(is_paused_by_player(), text + " — пауза")
		check(not Input.is_action_pressed("move_right") and not Input.is_action_pressed("jump"),
				text + " — кнопки отпущены")
		check(not current_scene.get_node("TouchControls").can_process(),
				text + " — сенсорные кнопки не реагируют")
		check(await timer_stands(60), text + " — таймер стоит")
		# Вернулись в игру — пауза остаётся, ждём «Продолжить»
		await system(Node.NOTIFICATION_APPLICATION_RESUMED)
		await system(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await system(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		check(is_paused_by_player(), text + " — после возврата пауза осталась")
		pause_screen().get_button("ContinueButton").pressed.emit()
		await frames(1)
		check(not paused and not pause_screen().is_shown(), text + " — «Продолжить» снимает паузу")
		check(not await timer_stands(30), text + " — таймер снова идёт")


func test_escape_back_and_button() -> void:
	print("Escape, «назад», кнопка в HUD")
	await load_level()
	await press_escape()
	check(is_paused_by_player(), "Escape открывает паузу")
	await press_escape()
	check(not paused and not pause_screen().is_shown(), "Escape закрывает паузу")
	check(not is_quit_on_go_back(), "на уровне «назад» не закрывает игру")
	await system(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(is_paused_by_player(), "«назад» открывает паузу")
	await system(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not paused and not pause_screen().is_shown(), "«назад» на паузе — как «Продолжить»")
	var button: Button = current_scene.get_node("HUD/PauseButton")
	check(button.size == Vector2(48, 48), "зона касания кнопки 48×48 (%s)" % button.size)
	check(button.get_node("Icon").size == Vector2(32, 32), "видно 32×32")
	button.pressed.emit()
	await frames(1)
	check(is_paused_by_player(), "кнопка в HUD открывает паузу")
	game_state.resume_game()
	await frames(1)


func test_restart_from_pause() -> void:
	print("«Заново» с паузы")
	await load_level()
	var start_score: int = game_state.level_start_score
	game_state.add_score(5)
	game_state.set_level_tokens(2)
	await frames(30)
	game_state.pause_game()
	await frames(1)
	pause_screen().get_button("RestartButton").pressed.emit()
	await frames(5)
	check(not paused and not game_state.paused_by_player, "игра идёт")
	check(game_state.score == start_score and game_state.level_tokens == 0,
			"счёт и жетоны уровня откатились (%d, %d)" % [game_state.score, game_state.level_tokens])
	check(game_state.timer_running and game_state.level_time < 0.2,
			"таймер с нуля (%.2f)" % game_state.level_time)
	check(not pause_screen().is_shown(), "экран паузы скрыт")


func test_menu_from_pause() -> void:
	print("«В меню» с паузы")
	await load_level()
	game_state.pause_game()
	await frames(1)
	pause_screen().get_button("MenuButton").pressed.emit()
	await frames(5)
	check(not paused and not game_state.paused_by_player, "в меню игра не на паузе")
	check(not game_state.timer_running, "таймер остановлен")
	# «Назад» в меню закрывает игру само меню (проверяет test_menu), а не система
	check(current_scene.name == "MainMenu" and not is_quit_on_go_back(),
			"в меню «назад» решает главное меню")


func test_no_pause_on_game_over() -> void:
	print("Экран проигрыша: пауза не открывается")
	await load_level()
	for i: int in game_state.MAX_LIVES:
		game_state.lose_life()
	await frames(1)
	check(paused and current_scene.get_node("GameOverScreen").visible, "экран проигрыша")
	await system(Node.NOTIFICATION_APPLICATION_PAUSED)
	await system(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await press_escape()
	await system(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	current_scene.get_node("HUD/PauseButton").pressed.emit()
	await frames(1)
	check(not game_state.paused_by_player and not pause_screen().is_shown(),
			"ни автопауза, ни Escape, ни «назад», ни кнопка")
	check(paused and current_scene.get_node("GameOverScreen").visible, "экран проигрыша на месте")
	game_state.restart_level()
	await frames(5)


func test_no_pause_on_win() -> void:
	print("Финиш и экран победы: пауза не открывается")
	await load_level()
	# Момент финиша: уровень ещё на экране, но таймер уже остановлен
	game_state.finish_level(LEVEL)
	await system(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	current_scene.get_node("HUD/PauseButton").pressed.emit()
	await press_escape()
	check(not paused and not game_state.paused_by_player, "в момент финиша пауза не открывается")
	change_scene_to_file(WIN_SCREEN)
	await frames(5)
	await system(Node.NOTIFICATION_APPLICATION_PAUSED)
	await system(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	game_state.pause_game()
	await frames(1)
	check(not paused and not game_state.paused_by_player,
			"на экране победы ни автопауза, ни pause_game")
	# Escape и «назад» на экране победы — как «В меню» (каждый раз с экрана победы:
	# в главном меню они закрывают игру)
	await press_escape()
	await frames(3)
	check(current_scene.name == "MainMenu" and not paused, "Escape на экране победы — в меню, без паузы")
	change_scene_to_file(WIN_SCREEN)
	await frames(5)
	await system(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(current_scene.name == "MainMenu" and not paused, "«назад» на экране победы — в меню, без паузы")
