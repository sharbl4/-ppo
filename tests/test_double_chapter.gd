extends SceneTree

const TWO: String = "res://levels/story/chapter_02.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
var user_dir: RefCounted
var state: Node
var progress: Node
var saves: Node
var level: Node
var failures: int


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	state = root.get_node("GameState")
	progress = root.get_node("Progress")
	saves = root.get_node("SaveStore")
	await play(2, true)
	await play(0, false)
	await fresh_start_after_completion()
	await create_timer(0.45, true, false, true).timeout
	user_dir.cleanup()
	quit(int(failures > 0))


func check(ok: bool, description: String) -> void:
	print("ок: " if ok else "ПРОВАЛ: ", description)
	failures += int(not ok)


func settle(frames: int = 7) -> void:
	for i: int in frames:
		await physics_frame


func talk() -> void:
	for i: int in 320:
		await physics_frame
		if level._dialogue != null and is_instance_valid(level._dialogue):
			level._dialogue.advance()
		elif not level._busy and not level._traveling:
			break
	await settle()


func towards(target: float, jumping: bool = false, expect_arrival: bool = true) -> void:
	var right: bool = target >= level.player.position.x
	var action: StringName = &"move_right" if right else &"move_left"
	Input.action_press(action)
	if jumping:
		Input.action_press(&"jump")
	for i: int in 410:
		await physics_frame
		var x: float = level.player.position.x
		if (right and x >= target) or (not right and x <= target):
			break
		if not expect_arrival and (x < 430 or level.player.position.y > 365.0):
			break
	Input.action_release(action)
	if jumping:
		Input.action_release(&"jump")
	await settle(3)
	if expect_arrival:
		check(absf(level.player.position.x - target) < 12, "дошёл до %s (факт %.1f)" % [target, level.player.position.x])


func press(expected: String = "") -> void:
	await settle(2)
	check(level._act.visible and (expected.is_empty() or expected in level._act.text), "действие: " + expected)
	level._act.pressed.emit()
	await talk()


func shoot() -> void:
	await settle(2)
	check(level._throw.visible and not level._throw.disabled, "снежок доступен")
	level._throw.pressed.emit()
	await settle(33)


func hop_path(points: Array) -> void:
	for x: float in points:
		await towards(x, true)
		await settle(28)


func wait_for_flock() -> void:
	var crows: Array[Node] = level._hazards.get_children().filter(
		func(node: Node) -> bool: return node.get_script().resource_path.ends_with("/neftyaniki_crow.gd"))
	for i: int in 255:
		await physics_frame
		if crows.all(func(crow: Node) -> bool: return crow.position == crow.start_position and crow._age >= 3.3):
			return


func ferry_leg(exercise_failure: bool) -> void:
	await towards(342)
	check(is_equal_approx(state.checkpoint.x, 280), "чекпоинт на безопасном краю переправы")
	var vans: Array = level._hazards.ferries
	var missed: AnimatableBody2D
	if exercise_failure:
		# Arrive after the first departure, attempt the gap without the roof,
		# then catch the following vehicle at the same boarding point.
		for i: int in 270:
			await physics_frame
			for van: AnimatableBody2D in vans:
				if van.visible and van.position.x > 630 and van.position.x < 850:
					missed = van
					break
			if missed != null:
				break
		var lives: int = state.lives
		Input.action_press(&"jump")
		Input.action_press(&"move_right")
		for i: int in 80:
			await physics_frame
			if state.lives < lives:
				break
		Input.action_release(&"jump")
		Input.action_release(&"move_right")
		check(state.lives == lives - 1 and absf(level.player.position.x - 280) < 7,
			"без крыши провал не перепрыгнуть: падение вернуло к краю")
		await towards(342)
	var docked: AnimatableBody2D
	for i: int in 580:
		await physics_frame
		for van: AnimatableBody2D in vans:
			if van.visible and absf(van.position.x - 420) < 0.6:
				docked = van
				break
		if docked:
			break
	check(docked != null, "«Газель» остановилась у посадки")
	if docked == null:
		return
	if exercise_failure:
		var other: AnimatableBody2D = vans[0] if docked == vans[1] else vans[1]
		check(missed != null and docked != missed and not other.visible,
			"после пропуска приехала другая машина без перезапуска сцены")
	await towards(418, true)
	await settle(28)
	check(level.player.is_on_floor() and level.player.position.y < 260, "Гена приземлился на крышу")
	if exercise_failure:
		await shot("03b_gazelle")
	var carried: bool = false
	for i: int in 310:
		await physics_frame
		if level.player.position.x > 620 and level.player.position.x < 770 and level.player.is_on_floor():
			carried = true
		if absf(docked.position.x - 877) < 0.05:
			break
	check(carried and level.player.position.x > 850, "крыша довезла без управления по горизонтали")
	await towards(968, true)
	await settle(32)
	await towards(992)
	check(is_equal_approx(state.checkpoint.x, 985) and level.player.is_on_floor(), "дальний край доступен, чекпоинт обновлён")


func glide_leg(destination: float) -> void:
	var used_wings: bool = false
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	for i: int in 163:
		await physics_frame
		used_wings = used_wings or level.player.gliding
		if level.player.position.x >= destination:
			break
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	await settle(28)
	check(used_wings and level.player.is_on_floor() and level.player.position.x >= destination,
		"пролёт до %d с удержанием прыжка (факт %.1f)" % [destination, level.player.position.x])


func click(control: Control) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = control.get_global_transform_with_canvas() * (control.size * 0.5)
	event.global_position = event.position
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	await process_frame


func pause_cycle(where: String) -> void:
	var overlay: CanvasLayer = level.get_node("PauseScreen")
	var dialogue: Control = level._dialogue
	await click(level.get_node("HUD/PauseButton"))
	check(paused and overlay.is_shown(), where + ": кнопка HUD открывает паузу")
	if not overlay.is_shown():
		return
	await settle(30)
	var continue_button: Button = overlay.get_button("ContinueButton")
	await click(continue_button)
	check(not paused and not overlay.is_shown() and level._dialogue == dialogue,
		where + ": «Продолжить» возвращает игру в прежнее состояние")
	if paused:
		state.resume_game()
	await settle(15)


func shot(name: String) -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0].path_join(name + ".png"))


func open_chapter() -> void:
	state.change_level(TWO)
	for i: int in 300:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path == TWO and not root.get_node("UiRouter").is_busy():
			break
	level = current_scene
	assert(level.has_method(&"interact"), "Скрипт главы не загрузился")


func fresh_start_after_completion() -> void:
	await open_chapter()
	check(level.place == level.Place.BUS and not level.complete and progress.is_level_completed(TWO),
		"пройденная глава снова начинается в автобусе, отметка сохранена")
	var legacy: FileAccess = FileAccess.open(saves.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version": 3, "wallet_tokens": 4,
		"neftyaniki_checkpoint": {"stage": "refinery", "coin_held": true}}))
	legacy.close()
	saves.reload()
	check(progress.wallet_tokens == 5 and not saves.data.has("neftyaniki_checkpoint"),
		"миграция возвращает жетон из старого чекпоинта")
	saves.save()
	saves.reload()
	check(progress.wallet_tokens == 5, "повторная загрузка не добавляет второй жетон")
	level._set_place(level.Place.REFINERY, 472)
	level._start_bird()
	check(progress.wallet_tokens == 4, "сорока удерживает жетон только в текущей сцене")
	state.restart_level()
	for i: int in 300:
		await physics_frame
		if current_scene != null and current_scene != level and current_scene.scene_file_path == TWO \
				and not root.get_node("UiRouter").is_busy():
			break
	check(current_scene != null and current_scene.place == current_scene.Place.BUS and progress.wallet_tokens == 5,
		"перезапуск у ОНПЗ возвращает в автобус и возвращает временно украденный жетон")


func play(wallet: int, fare: bool) -> void:
	var failures_before: int = failures
	progress.wallet_tokens = wallet
	await open_chapter()
	check(level.ride == level.Ride.SEAT, "глава начинается у окна")
	var token_chip: Control = level.get_node("HUD").get_node("%Tokens")
	check(token_chip.target == wallet, "HUD показывает общий кошелёк в начале главы")
	if fare:
		await pause_cycle("В салоне")
	await press("Встать")
	await settle(54)
	check(level.bus_braking, "перед рывком видно предупреждение")
	await press("Держаться")
	var entry_x: float = level.controller_x
	await settle(28)
	check(level.ride == level.Ride.APPROACH and level.controller_moving
		and level.controller_x < entry_x and level.controller_x > level.CONTROLLER_STOP,
		"контролёр идёт от края салона, билет нельзя показать до его подхода")
	await towards(360)
	for i: int in 140:
		if level.ride == level.Ride.INSPECT:
			break
		await settle(1)
	if fare:
		await click(level._act)
		check(level._dialogue != null, "открылась реплика контролёра")
		await pause_cycle("Во время реплики контролёра")
		await talk()
	else:
		await press("Показать билет")
	await press("жетон" if fare else "Спрятаться")
	if fare:
		check(progress.wallet_tokens == wallet - 1 and level.paid_fare, "контролёр забирает ровно один жетон")
		check(token_chip.target == wallet - 1, "оплата сразу меняет общий счётчик")
	else:
		await settle(310)
		await talk()
		for i: int in 140:
			if level.ride == level.Ride.INSPECT:
				break
			await settle(1)
		check(level.bus_retries == 1 and level.ride == level.Ride.INSPECT, "поимка возвращает к контролёру")
		await press("Спрятаться")
		for hideout: float in level.RIDER_SHELTERS:
			await towards(hideout)
			await press("Укрыться")
		check(level.hidden_count == 3 and progress.wallet_tokens == 0, "укрытия работают без жетонов")
	await towards(565)
	await press("Кнопка выхода")
	await settle(53)
	if fare:
		await shot("01_ghost_exit")
	await settle(150)
	await talk()
	check(level.ride == level.Ride.ARRIVED and level.left_reflection, "отражение ушло, герой доехал до завода")
	if fare:
		await shot("01b_refinery_window")
	await press("Выйти")
	check(level.stole_coin == fare and progress.wallet_tokens == 0, "добыча соответствует содержимому кармана")
	if fare:
		await shot("02_onpz")
	await towards(586)
	level.player.facing = -1
	for i: int in 3:
		await shoot()
	check(level.bird == level.Bird.THIEF and level.snow == 0, "при промахах сорока остаётся у навеса")
	await press("Набрать снега")
	check(level.snow == 3, "снег пополняется")
	level.player.facing = 1
	await shoot()
	await towards(732)
	await press("Подобрать")
	level._recover_bird_loot()
	check(level.bird_recoveries == 1 and progress.wallet_tokens == (1 if fare else 0), "добыча возвращается ровно один раз")
	check(token_chip.target == progress.wallet_tokens, "HUD показывает возвращённый жетон")
	await towards(861)
	await press("Нефтезаводской")
	check(level._checkpoint_place == level.Place.NEFTE and state.has_checkpoint
		and not saves.data.has("neftyaniki_checkpoint"), "после сороки есть чекпоинт текущей попытки")
	if failures != failures_before:
		return
	await towards(402)
	if fare:
		await shot("03_neftezavodskaya")
	# Stay on the first flock's line until one of the dives connects.
	if fare:
		await towards(581)
		for i: int in 180:
			if state.lives < 3:
				break
			await physics_frame
		check(state.lives < 3, "налёт вороны отнимает сердце")
		await settle(24)
	await towards(1140)
	await press("К переправе")
	if level.place != level.Place.CROSSING:
		return
	await ferry_leg(fare)
	if failures != failures_before:
		return
	await hop_path([1094, 1197])
	await towards(1216)
	await hop_path([1327])
	await towards(1469)
	await hop_path([1580])
	await towards(1721)
	await hop_path([1828])
	await towards(1982)
	await press("проспект Мира")
	if level.place != level.Place.MIRA:
		return
	await towards(425)
	await hop_path([525, 623, 722, 819, 918, 1022, 1117])
	await towards(1298)
	await press("К «Кристаллу»")
	if level.place != level.Place.MIRA_GLIDE:
		return
	await towards(276)
	await hop_path([390])
	await towards(432)
	await wait_for_flock()
	var scooter: Node2D = level._hazards.get_children().filter(func(node: Node) -> bool: return "Scooter" in node.name)[0]
	for i: int in 75:
		await physics_frame
		if scooter.position.x < 508.0:
			break
	await hop_path([550])
	await towards(700)
	check(state.has_bonus(&"glide") and is_equal_approx(state.checkpoint.x, 605), "крылья перед «Кристаллом» доступны на маршруте")
	if fare:
		var lives: int = state.lives
		await towards(792, false, false)
		await settle(39)
		check((state.lives < lives or state.lives == 3) and absf(level.player.position.x - 605) < 10,
			"неудачный пролёт вернул к чекпоинту")
		await towards(700)
		check(state.has_bonus(&"glide"), "крылья вернулись после падения")
		await settle(330)
		check(not state.has_bonus(&"glide") and level._hazards.wings.visible, "крылья возвращаются и по истечении времени")
		await towards(645)
		await towards(700)
	await glide_leg(943)
	await towards(955)
	check(is_equal_approx(state.checkpoint.x, 950), "чекпоинт после первого пролёта")
	await towards(1188)
	if fare:
		await shot("04_kristall")
	await towards(1454)
	await press("Дальше по Мира")
	if level.place != level.Place.MIRA_FLIGHT:
		return
	await towards(413)
	await hop_path([507])
	await towards(612)
	check(state.has_bonus(&"glide") and level.player.position.y < 265
		and is_equal_approx(state.checkpoint.x, 380), "вторые крылья на доступном возвышении")
	if fare:
		await shot("04b_mira_takeoff")
	# Wait for both birds to return to their posts before committing to the long flight.
	await wait_for_flock()
	await glide_leg(938)
	await towards(1130)
	await press("К кампусу")
	if level.place != level.Place.CAMPUS:
		return
	if fare:
		await shot("05_campus_6")
	await towards(395)
	for x: float in [493, 588, 681, 783, 893]:
		await towards(x, true)
		await settle(20)
	if fare:
		await shot("06_main_and_one")
	await towards(1200)
	await hop_path([1310, 1410])
	await towards(1598)
	await press("Терминалу")
	await towards(367)
	if fare:
		await shot("07_terminal")
	await towards(719)
	await press("Во внутренний двор")
	check(level._checkpoint_place == level.Place.COURT and state.has_checkpoint, "есть чекпоинт перед Двойником")
	if level.place != level.Place.COURT:
		return
	if fare:
		while state.lives > 1:
			state.lose_life()
		state.lose_life()
		await settle(12)
		check(level.place == level.Place.COURT and level.snow == 3 and state.lives == 3, "рестарт двора восстанавливает снег и ловушки")
	await towards(581)
	await press("Поговорить")
	await towards(650, true)
	await settle(65)
	check(level.double.demo_ready, "Двойник повторяет шаг и прыжок")
	await press("Начать испытание")
	if fare:
		await towards(618, false, false)
		check(level.double.phase == level.double.Phase.WAIT and level.snow == 3, "провал ловушки возвращает к лавочке")
		await towards(581)
		await press("Поговорить")
		await towards(650, true)
		await settle(65)
		await press("Начать испытание")
	await towards(570)
	await towards(496)
	await settle(68)
	check(level.double.phase == level.double.Phase.ICE, "резкий поворот заставил Двойника поскользнуться")
	await towards(646)
	await shoot()
	await towards(709)
	await settle(72)
	check(level.double.phase == level.double.Phase.BOARD, "наледь задержала Двойника")
	await towards(758)
	await towards(822, true)
	await settle(92)
	check(level.double.phase == level.double.Phase.WON, "Двойник приземлился на доску и стал бронзовым")
	await towards(581)
	await press("Сесть рядом")
	check(level.seated, "можно посидеть рядом")
	await press("Встать")
	await towards(978)
	if fare:
		await shot("08_building8")
	await press("Войти")
	check(level.place == level.Place.LOBBY and level.complete and progress.is_level_completed(TWO),
		"Гена входит в вестибюль УЛК-8, глава зачтена")
	if fare:
		check(not state.timer_running, "после финиша таймер главы остановлен")
		await pause_cycle("Сразу после входа в вестибюль")
		await shot("09_lobby")
