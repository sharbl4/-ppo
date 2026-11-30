extends SceneTree

const ONE: String = "res://levels/story/chapter_01.tscn"
const TWO: String = "res://levels/story/chapter_02.tscn"
const SAVE_KEY: String = "chkalovsk_checkpoint"
const SELECT: String = "res://ui/menus/level_select.tscn"
const COURSE_DRIVER: GDScript = preload("res://tests/support/chkalovsk_course_driver.gd")
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failures: int
var user_dir: RefCounted
var state: Node
var router: Node
var store: Node
var level: Node
var hero: CharacterBody2D
var saw_pursuer_jump: bool


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, claim: String) -> void:
	print("ок: " if condition else "ПРОВАЛ: ", claim)
	failures += int(not condition)


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	state = root.get_node("GameState")
	router = root.get_node("UiRouter")
	store = root.get_node("SaveStore")
	await start_ignores_old_stop()
	await countdown_pause_and_restart()
	await chapter(true, true)
	await chapter(false, false)
	user_dir.cleanup()
	quit(int(failures > 0))


func countdown_pause_and_restart() -> void:
	await load_chapter()
	check(not level._chase_countdown.visible, "в комнате отсчёта нет")
	level._set_place(level.Place.GARAGES, 284)
	level._begin_chase()
	level._begin_chase()
	check(level._chase_countdown.text == "3" and not level.chase and not level.vityok.active,
		"перед погоней один отсчёт, Витёк стоит")
	var before: float = state.level_time
	await shot("countdown-3")
	state.pause_game()
	var left: float = level._countdown_left
	await frames(80)
	check(is_equal_approx(level._countdown_left, left) and is_equal_approx(state.level_time, before),
		"пауза останавливает отсчёт, а таймер главы ждёт")
	await shot("countdown-pause")
	state.resume_game()
	var digits := ["3"]
	var stick: Control = level.get_node("TouchControls/LeftCorner")
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.pressed = true
	touch.position = stick.get_global_transform_with_canvas() * Vector2(74, 52)
	root.push_input(touch, true)
	for i in 265:
		await physics_frame
		if not level._chase_countdown.visible:
			break
		var digit: String = level._chase_countdown.text
		if digit != digits.back():
			digits.append(digit)
			await shot("countdown-" + digit)
	check(digits == ["3", "2", "1", "0"] and level.chase and level.vityok.active,
		"3, 2, 1, 0, затем старт")
	await frames(9)
	check(level.player.position.x > 335 and level.vityok.position.x == 210
		and not level.vityok.can_catch(), "зажатый стик сразу даёт бег, Витёк ждёт")
	touch.pressed = false
	root.push_input(touch, true)
	level.chase = false
	level.vityok.active = false
	level._begin_chase()
	state.pause_game()
	state.restart_level()
	await wait_for_scene("res://levels/story/chapter_01.tscn")
	await frames(9)
	level = current_scene
	check(not level._chase_countdown.visible and not level.chase and not state.timer_held,
		"рестарт на паузе отменяет отсчёт")
	await shot("countdown-restart")


func start_ignores_old_stop() -> void:
	await load_chapter()
	var stop: int = level.Place.STOP
	var room: int = level.Place.ROOM
	var legacy: FileAccess = FileAccess.open(store.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version": 3, SAVE_KEY: {"place": stop, "keys": true, "token": true}}))
	legacy.close()
	store.reload()
	state.go_to_scene("res://ui/menus/main_menu.tscn")
	await wait_for_scene("res://ui/menus/main_menu.tscn")
	await click_at(current_scene.get_node("%PlayButton"))
	await wait_for_scene(SELECT)
	var play: Button = current_scene.get_node("%PlayButton")
	check(play.text == "Играть", "в выборе главы осталась кнопка «Играть»")
	play.pressed.emit()
	await wait_for_scene(ONE)
	level = current_scene
	check(level.place == room and state.level_tokens == 0 and not store.data.has(SAVE_KEY),
		"старая точка у остановки не мешает началу в комнате")
	level._set_place(stop, 90)
	var pause_layer: CanvasLayer = level.get_node("PauseScreen")
	state.pause_game()
	for i: int in 26:
		await process_frame
	var restart_in_pause: Button = pause_layer.get_button("RestartButton")
	check(restart_in_pause != null and restart_in_pause.text == "С начала", "из паузы понятно, как начать главу заново")
	if restart_in_pause != null:
		await click_at(restart_in_pause)
	else:
		state.restart_level()
	await frames(1)
	await wait_for_scene(ONE)
	level = current_scene
	store.reload()
	check(level.place == level.Place.ROOM and state.level_tokens == 0 and not store.data.has(SAVE_KEY),
		"«С начала» из паузы возвращает в комнату и убирает только текущий чекпоинт")


func load_chapter() -> void:
	state.go_to_scene(ONE)
	await wait_for_scene(ONE)
	level = current_scene
	hero = level.get_node("Player")


func wait_for_scene(path: String) -> void:
	for i: int in 300:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path == path and not router.is_busy():
			return
	check(false, "переход в " + path)


func frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func action(name: StringName, code: Key) -> void:
	var button: Button = level._screen.find_child(String(name), true, false)
	check(button != null and button.visible and not button.disabled, "доступно действие " + String(name))
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	var released: InputEventKey = InputEventKey.new()
	released.physical_keycode = code
	Input.parse_input_event(released)
	await frames(3)


func finish_dialogues() -> void:
	for _i: int in 300:
		await physics_frame
		if not level._transition and not level._busy:
			return
		if level._dialogue != null and is_instance_valid(level._dialogue):
			level._dialogue.advance()


func walk_to(x: float, jumps: Array[float] = []) -> void:
	var right: bool = hero.position.x < x
	var direction: StringName = &"move_right" if right else &"move_left"
	var jump_tick: int = -100
	for i: int in 550:
		Input.action_press(direction)
		await physics_frame
		var xx: float = hero.position.x
		if level.chase and level.vityok.position.y < 287 and level.vityok.velocity.y < 0:
			saw_pursuer_jump = true
		if i - jump_tick == 21:
			Input.action_release(&"jump")
		for start: float in jumps:
			if right and xx >= start and xx < start + 6 and hero.is_on_floor() and i - jump_tick > 22:
				Input.action_press(&"jump")
				jump_tick = i
		if (right and xx >= x) or (not right and xx <= x) or level._transition:
			break
	Input.action_release(direction)
	Input.action_release(&"jump")
	await frames(14)
	check(absf(hero.position.x - x) < 15 or level._transition, "дошёл до позиции %s в участке %s (факт %s)" % [x, level.place, hero.position.x])


func use_at(x: float, jumps: Array[float] = []) -> void:
	await walk_to(x, jumps)
	await action(&"Interact", KEY_E)
	await finish_dialogues()
	await frames(15)
	if level.place == level.Place.PASSAGE:
		var args: PackedStringArray = OS.get_cmdline_user_args()
		check(await COURSE_DRIVER.cross(self, level, args[0] if not args.is_empty() else ""),
			"платформенный переход пройден с обычным управлением")
		await action(&"Interact", KEY_E)
		await finish_dialogues()
		await frames(15)


func pause_during_dialogue() -> void:
	var dialogue: Control = level._dialogue
	var pause_layer: CanvasLayer = level.get_node("PauseScreen")
	var pause_button: Button = level.get_node("HUD/PauseButton")
	await click_at(pause_button)
	check(paused and pause_layer.is_shown(), "пауза открывается по кнопке во время диалога")
	for i: int in 26:
		await process_frame
	var resume: Button = pause_layer.get_button("ContinueButton")
	if resume != null:
		await click_at(resume)
	check(not paused and level._dialogue == dialogue and level._busy,
		"«Продолжить» получает клик и возвращает к той же реплике")
	if paused:
		state.resume_game()


func click_at(control: Control) -> void:
	var at: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.global_position = at
	click.pressed = true
	root.push_input(click, true)
	await process_frame
	var release: InputEventMouseButton = click.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)
	await process_frame


func throw_at(x: float) -> void:
	await walk_to(x)
	await action(&"Throw", KEY_F)
	await frames(25)
	await finish_dialogues()


func shot(file: String) -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0].path_join(file + ".png"))


func chapter(with_keys: bool, extra_checks: bool) -> void:
	await load_chapter()
	check(level.place == level.Place.ROOM and state.level_time < 0.1, "утро начинается в комнате, таймер стоит")
	if extra_checks:
		await shot("01_room")
		await walk_to(345)
		await action(&"Interact", KEY_E)
		await pause_during_dialogue()
		await finish_dialogues()
		await frames(15)
		check(level.ticket_seen, "билет на вечерний поезд можно осмотреть до выхода")
		await frames(180)
		check(not level._heading.visible, "заголовок места исчезает")
	await use_at(250)
	if with_keys:
		await use_at(497)
	check(level.keys_taken == with_keys and level.morning_done, "реплики мамы и необязательные ключи")
	await use_at(575)
	await walk_to(344, [274])
	if extra_checks:
		check(hero.is_on_floor() and absf(hero.position.y + 12.0 - 258.0) < 0.5,
			"Гена приземляется на крышу машины")
	await walk_to(540, [450])
	if extra_checks:
		await shot("02_courtyard")
	await use_at(950, [627])
	await use_at(370)
	if extra_checks:
		await shot("03_rocket_and_cinema")
	if extra_checks:
		await walk_to(640)
		await shot("14_letov_sign")
		await use_at(level.WALL_ENTRANCE)
		check(level.place == level.Place.LETOV, "указатель на Космическом проспекте ведёт к стене Летова")
		await walk_to(315)
		await shot("15_wall_tokens")
		await walk_to(388)
		await action(&"Interact", KEY_E)
		check(level.cassette_seen, "кассета Летова")
		var music: Node = root.get_node("Sfx").music
		var cassette: AudioStreamPlayer2D = music._speakers[&"letov"].player
		check(cassette.playing and cassette.stream.resource_path.ends_with("/23_letov_cassette.mp3"),
			"кассетник у стены воспроизводит новый MP3")
		await finish_dialogues()
		check(cassette.playing, "кассетник продолжает играть после осмотра")
		await shot("04_letov")
		await walk_to(1330)
		check(state.level_tokens - level.course_tokens == 3, "у стены Летова можно собрать три жетона")
		await use_at(1450)
		check(not music.has_speaker(&"letov"), "выход со стены отключает кассетник")
		check(level.place == level.Place.KOSMOS and absf(hero.position.x - level.WALL_ENTRANCE) < 34,
			"дальний выход со стены возвращает к указателю на проспекте")
		await use_at(level.WALL_ENTRANCE)
		check(level._pickups.get_child_count() == 0 and state.level_tokens - level.course_tokens == 3,
			"при повторном входе жетоны у стены не появляются снова")
		await use_at(76)
		check(level.place == level.Place.KOSMOS, "ближний выход со стены тоже ведёт на проспект")
	await use_at(855)
	if extra_checks:
		await shot("17_alley_sign")
		await use_at(level.ALLEY_ENTRANCE)
		await shot("16_alley_tokens")
		await use_at(388)
		check(level.syringes_seen, "осмотр шприцев в отдельном тупике")
		await walk_to(583)
		check(state.level_tokens - level.course_tokens == 6, "ещё три жетона можно собрать в гаражном тупике")
		await use_at(78)
		check(level.place == level.Place.GARAGES, "из тупика можно вернуться к гаражам")
	await use_at(284)
	check(level.chase, "разговор запускает погоню")
	if extra_checks:
		await frames(180)
		check(level.chase_retries == 1 and absf(hero.position.x - 257) < 10 and state.lives == 3,
			"Витёк ловит героя и возвращает к лавочке без урона")
		await use_at(284)
	saw_pursuer_jump = false
	await walk_to(1233, [405, 639, 928])
	check(saw_pursuer_jump, "Витёк прыгает через сугроб в погоне")
	await finish_dialogues()
	check(level.place == level.Place.CAFE and state.has_checkpoint, "погоня окончена, кофейня — чекпоинт")
	if extra_checks:
		await shot("05_cafe")
	await use_at(339)
	if extra_checks:
		var wallet: int = root.get_node("Progress").wallet_tokens
		var token_chip: Control = level.get_node("HUD").get_node("%Tokens")
		check(token_chip.target == wallet + 7 + level.course_tokens, "HUD складывает кошелёк и жетоны текущего уровня")
		check(level.place == level.Place.CAFE and level.keys_taken and state.level_tokens - level.course_tokens == 7
			and not store.data.has(SAVE_KEY), "жетоны и ключи хранятся в текущем прохождении")
	await use_at(570)
	await use_at(223)
	check(level.snow == 3, "мальчишка даёт три снежка")
	await throw_at(319)
	await throw_at(508)
	check(level.bucket_hit and level.tin_hit and level.snow == 1, "снежки попали в ведро и жестянку")
	await use_at(783)
	check(level.snow == 3, "сугроб перед входом пополняет снежки")
	await throw_at(833)
	check(level.ice_hit, "лёд сбит с задвижки")
	await use_at(930)
	if extra_checks:
		await shot("06_valya")
		state.lose_life()
		state.lose_life()
		state.lose_life()
		await frames(5)
		check(state.lives == 3 and level.returned_logs == 0 and level.snow == 3 and hero.position.x < 145,
			"после проигрыша бой и снежки восстановлены у входа")
	await use_at(318)
	check(level.carrying_log and level.returned_logs == 0, "поднятое полено ещё нужно отнести")
	await use_at(397)
	await use_at(511)
	await use_at(397)
	check(level.battle == level.Battle.AXE and level.returned_logs == 2, "два полена → фаза топора")
	await throw_at(758)
	check(level.battle == level.Battle.PIES and level.boss_ice_hit, "снежок по задвижке → фаза пирожков")
	if extra_checks:
		await use_at(644)
		check(level.pie_eaten and level._slow > 0, "горячий пирожок замедляет героя")
	var lives: int = state.lives
	await use_at(810)
	check(level.reward_given and state.lives == lives + 1, "пирожок в дорогу даёт отдельную жизнь")
	level._reward()
	check(state.lives == lives + 1, "повторное действие не выдаёт жизнь")
	await use_at(855)
	await walk_to(640)
	if extra_checks:
		await shot("07_bus_stop")
	await walk_to(700)
	await action(&"Interact", KEY_E)
	await finish_dialogues()
	for i: int in 175:
		await physics_frame
		if current_scene != level or level.hero_turned:
			break
	if current_scene == level:
		check(level.keys_jingled == with_keys, "звон слышен только с взятыми ключами")
		check(level.hero_turned and not level.reflection_turned, "Гена уже отвернулся, отражение запаздывает")
		if extra_checks:
			await shot("08_reflection")
	await wait_for_scene(TWO)
	var sequel: Node = current_scene
	check(sequel.place == sequel.Place.BUS and sequel.ride == sequel.Ride.SEAT,
		"вторая глава начинается на том же месте в салоне")
	sequel._act.pressed.emit()
	await frames(5)
	check(not sequel.player.visible, "сначала Гена встаёт с сиденья")
	await frames(24)
	var arrived: CharacterBody2D = current_scene.get_node("Player")
	var start: float = arrived.position.x
	Input.action_press(&"move_right")
	await frames(16)
	Input.action_release(&"move_right")
	check(arrived.position.x > start + 20, "в «Двойнике» управление возвращается")
	check(store.get_dictionary(SAVE_KEY).is_empty(), "после финала чекпоинт главы снят")
	var progress: Node = root.get_node("Progress")
	check(progress.is_level_completed(ONE), "финиш первой главы сохраняет её завершение")
	store.save()
	progress._completed_levels.clear()
	store.reload()
	check(progress.is_level_completed(ONE), "завершение первой главы восстановлено с диска")
