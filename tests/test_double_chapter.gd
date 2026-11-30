extends SceneTree

const OBSTACLE_DRIVER = preload("res://tests/support/story_obstacle_driver.gd")

const TWO: String = "res://levels/story/chapter_02.tscn"
const THREE: String = "res://levels/story/chapter_03.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
var user_dir: RefCounted
var state: Node
var progress: Node
var saves: Node
var level: Node
var failures: int
var street_trap_type: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	street_trap_type = load("res://levels/story/neftyaniki_street_trap.gd")
	user_dir = USER_DIR_SCRIPT.new(self)
	state = root.get_node("GameState")
	progress = root.get_node("Progress")
	saves = root.get_node("SaveStore")
	var bus_only := OS.get_cmdline_user_args().has("--bus-only")
	await play(2, true, bus_only)
	if bus_only:
		await finish_bus_sample()
	await play(0, false, bus_only)
	if bus_only:
		await finish_bus_sample()
	else:
		await menu_round_trip()
		await ice_trap()
		await street_trap_hits()
		await terminal_crossing()
		await parkour_pickups()
		await missed_bus_brake()
		await wings_retry()
		await fresh_start_after_completion()
	await create_timer(0.45, true, false, true).timeout
	user_dir.cleanup()
	street_trap_type = null
	print("Итого провалов: ", failures)
	quit(int(failures > 0))


func finish_bus_sample() -> void:
	var menu := "res://ui/menus/main_menu.tscn"
	state.go_to_scene(menu)
	await settle(45)
	check(current_scene != null and current_scene.scene_file_path == menu, "после поездки открыто главное меню")


func check(ok: bool, description: String) -> void:
	print("ок: " if ok else "ПРОВАЛ: ", description)
	failures += int(not ok)


func settle(frames: int = 7) -> void:
	for i: int in frames:
		await physics_frame


func terminal_crossing() -> void:
	await open_chapter()
	state.set_level_tokens(0)
	progress.wallet_tokens = 12
	level._set_place(level.Place.TERMINAL, level.TERMINAL_CROSSING_LEFT - 14.0)
	level.player.show()
	level.player.set_physics_process(true)
	await settle()
	await trigger_terminal_citation(&"move_right")
	check(progress.wallet_tokens == 7, "переход на красный списывает ровно пять монет")
	await towards(level.TERMINAL_CROSSING_RIGHT + 14.0)
	check(progress.wallet_tokens == 7, "во время одного перехода повторного штрафа нет")
	progress.wallet_tokens = 2
	level.scene_age = 0.0
	await trigger_terminal_citation(&"move_left")
	check(progress.wallet_tokens == 0, "штраф при подходе справа не уводит кошелёк в минус")
	await towards(level.TERMINAL_CROSSING_LEFT - 14.0)
	level.scene_age = level.TERMINAL_RED_SECONDS
	await towards(level.TERMINAL_CROSSING_RIGHT + 14.0)
	check(not level.terminal_red and not level._busy and progress.wallet_tokens == 0,
		"на зелёный герой проходит без остановки и штрафа")
	state.set_level_tokens(6)
	level.scene_age = 0.0
	await trigger_terminal_citation(&"move_left")
	check(state.level_tokens == 1, "штраф можно заплатить монетами, собранными в текущей главе")


func trigger_terminal_citation(action: StringName) -> void:
	Input.action_press(action)
	for i: int in 45:
		await physics_frame
		if level._busy:
			break
	Input.action_release(action)
	check(level._busy and not level.player.is_physics_processing(), "инспектор останавливает героя на красный")
	await talk()


func parkour_pickups() -> void:
	await open_chapter()
	level._set_place(level.Place.NEFTE, 395)
	level.player.show()
	level.player.set_physics_process(true)
	await settle()
	var before: int = state.level_tokens
	await jump_to_deck(395, 265)
	await towards(416)
	await jump_to_deck(454, 233)
	await towards(491)
	await jump_to_deck(531, 201)
	await towards(558)
	check(state.level_tokens == before + 3, "контейнер, стойка и навес дают по одной монете")
	level._set_place(level.Place.NEFTE, 395)
	await settle()
	await jump_to_deck(395, 265)
	check(state.level_tokens == before + 3, "после возврата на локацию монета на контейнере не появляется снова")


func jump_to_deck(x: float, height: float) -> void:
	Input.action_press(&"jump")
	await towards(x)
	await settle(35)
	Input.action_release(&"jump")
	check(level.player.is_on_floor() and absf(level.player.position.y + 12.0 - height) < 2.5,
		"обычного прыжка хватает до площадки на высоте %.0f" % (296.0 - height))


func missed_bus_brake() -> void:
	await open_chapter()
	state.reset_lives()
	await press("Встать")
	await settle(190)
	check(state.lives == state.MAX_LIVES - 1 and not level.bus_braking,
		"пропущенный поручень при торможении отнимает одну жизнь")
	await settle(190)
	check(state.lives == state.MAX_LIVES - 1, "одно торможение не отнимает жизнь повторно")


func wings_retry() -> void:
	await open_chapter()
	state.reset_lives()
	level._set_place(level.Place.MIRA_GLIDE, 605)
	level._checkpoint()
	level.player.show()
	level.player.set_physics_process(true)
	var wings: Area2D = level._hazards.wings
	await towards(666)
	check(wings.collected and state.has_bonus(&"glide"), "птичка подбирается у старта пролёта")
	await towards(600)
	await towards(639)
	check(wings.visible and not state.has_bonus(&"glide"), "при возврате к старту птичка снова доступна")
	for i: int in 2:
		await towards(666)
		level.player.hurt()
		await settle()
		check(level._hazards.wings == wings and wings.visible and not state.has_bonus(&"glide"),
			"после падения восстанавливается та же птичка")
	await towards(666)
	await restart_current_chapter()
	check(level.place == level.Place.MIRA_GLIDE and level._checkpoint_x == 605.0
		and level._hazards.wings.visible and not state.has_bonus(&"glide"),
		"перезапуск после подбора возвращает на чекпоинт с доступной птичкой")
	await towards(700)
	await glide_leg(943)
	await towards(954)
	check(level._checkpoint_x == level.FLIGHT_LANDING and level._hazards.wings == null,
		"после успешной переправы птичка больше не появляется")
	await restart_current_chapter()
	check(level.place == level.Place.MIRA_GLIDE and level._checkpoint_x == level.FLIGHT_LANDING
		and level._hazards.wings == null, "перезапуск сохраняет дальний берег")


func restart_current_chapter() -> void:
	state.restart_level()
	for i: int in 240:
		await physics_frame
		if current_scene != null and current_scene != level and not root.get_node("UiRouter").is_busy():
			break
	level = current_scene


func ice_trap() -> void:
	await open_chapter()
	level._set_place(level.Place.LOBBY, 785)
	level._checkpoint()
	var landing_y: float = level.ROUTE.LANDING_Y - 12.2
	check(is_equal_approx(level.player.position.y, landing_y) and is_equal_approx(state.checkpoint.y, landing_y),
		"позиция и чекпоинт на лестничной площадке учитывают высоту")
	level._set_place(level.Place.MIRA, 780)
	level._checkpoint()
	level.player.show()
	level.player.set_physics_process(true)
	var hazards: Node = level._hazards
	hazards.ice_phase = 0.0
	level._move(hazards.ICE_X)
	await settle(25)
	check(state.lives == 3, "наледь предупреждает до того, как наносит урон")
	await settle(75)
	check(state.lives == 2, "наледь отнимает одно сердце при попадании")
	hazards.ice_phase = 2.4
	level._move(770)
	await towards(830)
	check(state.lives == 2 and level.player.position.x > 810, "после падения по тротуару можно безопасно пройти")


func street_trap_at(x: float) -> Node2D:
	for child: Node in level._hazards.get_children():
		if child.get_script() == street_trap_type and is_equal_approx(child.position.x, x):
			return child
	return null


func street_trap_hits() -> void:
	await open_chapter()
	for site: Array in [[level.Place.APRIL, level._hazards.APRIL_VENT],
			[level.Place.KOROLEV, level._hazards.KOROLEV_BLOWER],
			[level.Place.ZAOZERNAYA, level._hazards.ZAOZERNAYA_CAR]]:
		state.reset_lives()
		level.player._invulnerable = false
		level._set_place(site[0], site[1])
		level.player.show()
		level.player.set_physics_process(true)
		var trap := street_trap_at(site[1])
		check(trap != null, "ловушка создана на %s" % level.TITLES[site[0]])
		if trap == null:
			continue
		await settle(20)
		check(trap.phase == street_trap_type.Phase.WARNING and state.lives == 3,
			"сигнал «%s» появляется без урона" % street_trap_type.SIGN_LABELS[trap.kind])
		await settle(45)
		check(state.lives == 2, "«%s» отнимает ровно одно сердце" % street_trap_type.SIGN_LABELS[trap.kind])
		await settle(105)
		check(trap.phase == street_trap_type.Phase.CLEAR and state.lives == 2,
			"ловушка заканчивается и не наносит повторный урон стоящему рядом")
		level._move(site[1] - street_trap_type.TRIGGER_DISTANCE[trap.kind] - 36.0)
		await settle(3)
		check(trap.phase == street_trap_type.Phase.ARMED, "ловушка взводится снова после отхода")


func cross_street_trap(x: float, jump: bool = false) -> void:
	await towards(x - 67.0)
	var trap := street_trap_at(x)
	check(trap != null, "ловушка на маршруте в точке %.0f" % x)
	if trap == null:
		return
	var lives: int = state.lives
	var wait_for: int = street_trap_type.Phase.ACTIVE if jump else street_trap_type.Phase.CLEAR
	for i: int in 145:
		if trap.phase >= wait_for:
			break
		await physics_frame
	if jump:
		check(trap.phase == street_trap_type.Phase.ACTIVE, "перепрыгиваем работающую ловушку")
		await hop_path([x + 48.0])
	else:
		check(trap.phase == street_trap_type.Phase.CLEAR, "у ловушки есть безопасное окно")
		await towards(x + 58.0)
	check(state.lives == lives, "ловушка «%s» пройдена без урона" % street_trap_type.SIGN_LABELS[trap.kind])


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
		if not jumping and OBSTACLE_DRIVER.blocked(level.player):
			await jump_obstacle()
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


func walk_end(next: int) -> bool:
	var entry: int = level.place
	Input.action_press(&"move_right")
	for i: int in 975:
		await physics_frame
		if level.place != entry:
			break
		if OBSTACLE_DRIVER.blocked(level.player):
			await jump_obstacle()
	Input.action_release(&"move_right")
	await talk()
	var arrived: bool = level.place == next
	check(arrived, "пеший переход: %s → %s (факт %s)" %
		[level.TITLES[entry], level.TITLES[next], level.TITLES[level.place]])
	return arrived


func jump_obstacle() -> void:
	Input.action_press(&"jump")
	await settle(9)
	Input.action_release(&"jump")


func phone_route() -> void:
	await settle(3)
	check(level._alt.visible, "телефонный маршрут доступен на улице")
	level._alt.pressed.emit()
	await settle(3)
	check(level._phone != null and level._phone.leg_title == "Площадь Лицкевича"
		and level._phone.step == 1 and not level.player.is_physics_processing(), "телефон показывает первый участок маршрута")
	await shot("03_phone")
	if level._phone != null:
		level._phone.closed.emit()
	await settle(3)
	check(level.player.is_physics_processing(), "закрытие телефона возвращает управление")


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
	var bus: AnimatableBody2D = level._hazards.shuttle
	check(bus != null, "у провала есть «Газель»")
	if bus == null:
		return
	if exercise_failure:
		for i: int in 340:
			await physics_frame
			if bus.position.x > 660.0:
				break
		var lives: int = state.lives
		Input.action_press(&"jump")
		Input.action_press(&"move_right")
		for i: int in 100:
			await physics_frame
			if state.lives < lives:
				break
		Input.action_release(&"jump")
		Input.action_release(&"move_right")
		check(state.lives == lives - 1 and absf(level.player.position.x - 280) < 7,
			"падение в провал вернуло к месту посадки")
		await towards(342)
		var went_back: bool = false
		for i: int in 660:
			await physics_frame
			went_back = went_back or (bus.position.x < 770 and bus.position.x > 600 and bus.get_node("Visual").scale.x < 0.0)
			if absf(bus.position.x - 420) < 0.1:
				break
		check(went_back and bus == level._hazards.shuttle, "та же «Газель» вернулась к посадке")
	var docked: bool = false
	for i: int in 750:
		await physics_frame
		docked = absf(bus.position.x - 420) < 0.10
		if docked:
			break
	check(docked, "«Газель» остановилась у посадки")
	if not docked:
		return
	await towards(418, true)
	await settle(28)
	check(level.player.is_on_floor() and level.player.position.y < 260, "Гена приземлился на крышу")
	if exercise_failure:
		await shot("07b_gazelle")
	var carried: bool = false
	for i: int in 350:
		await physics_frame
		if level.player.position.x > 620 and level.player.position.x < 770 and level.player.is_on_floor():
			carried = true
		if absf(bus.position.x - 877) < 0.05:
			break
	check(carried and level.player.position.x > 850, "«Газель» довезла без управления по горизонтали")
	await towards(968, true)
	await settle(32)
	await towards(992)
	check(is_equal_approx(state.checkpoint.x, 985) and level.player.is_on_floor(), "дальний берег доступен, чекпоинт обновлён")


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


func menu_round_trip() -> void:
	check(current_scene != null and current_scene.scene_file_path == THREE,
		"перед повторным входом в пройденную вторую главу открыта третья")
	saves.save()
	progress._completed_levels.clear()
	saves.reload()
	check(progress.is_level_completed(TWO), "завершение второй главы восстановлено с диска")
	# После финиша прежняя сцена второй главы освобождена переходом в третью.
	await open_chapter()
	var overlay: CanvasLayer = level.get_node("PauseScreen")
	await click(level.get_node("HUD/PauseButton"))
	await settle(30)
	await click(overlay.get_button("MenuButton"))
	for i: int in 300:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path == "res://ui/menus/main_menu.tscn" and not root.get_node("UiRouter").is_busy():
			break
	check(current_scene != null and current_scene.scene_file_path == "res://ui/menus/main_menu.tscn",
		"из повторно открытой второй главы можно выйти в главное меню")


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
	legacy = FileAccess.open(saves.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version": 3, "wallet_tokens": 5,
		"neftyaniki_checkpoint": {"stage": "mira_glide", "has_wings": false}}))
	legacy.close()
	saves.reload()
	await open_chapter()
	check(level.place == level.Place.BUS and not state.has_bonus(&"glide")
		and not saves.data.has("neftyaniki_checkpoint"), "устаревшая точка после крыльев не пропускает новый маршрут")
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


func play(wallet: int, fare: bool, bus_only: bool) -> void:
	var failures_before: int = failures
	progress.wallet_tokens = wallet
	await open_chapter()
	check(level.ride == level.Ride.SEAT, "глава начинается у окна")
	var token_chip: Control = level.get_node("HUD").get_node("%Tokens")
	check(token_chip.target == wallet, "HUD показывает общий кошелёк в начале главы")
	if fare:
		await pause_cycle("В салоне")
		await shot("00_paz_seat")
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
		check(level._dialogue != null, "нажатие по нижнему действию открывает реплику контролёра")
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
	await settle(176)
	await talk()
	var parked: float = level.bus_window_offset
	await settle(12)
	check(level.ride == level.Ride.ARRIVED and level.left_reflection and level.bus_door == 1.0
		and level.bus_window_offset == parked, "отражение ушло, автобус остановился и открыл двери")
	if fare:
		await shot("01b_refinery_window")
	await press("Выйти")
	check(level.stole_coin == fare and progress.wallet_tokens == 0, "добыча соответствует содержимому кармана")
	if fare:
		await shot("02_onpz")
	if bus_only:
		return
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
	await press("Лицкевича")
	check(level._checkpoint_place == level.Place.NEFTE and state.has_checkpoint
		and not saves.data.has("neftyaniki_checkpoint"), "после сороки есть чекпоинт текущей попытки")
	if failures != failures_before:
		return
	await towards(420)
	await phone_route()
	if fare:
		await shot("03_lickevicha")
	await towards(940)
	if not await walk_end(level.Place.APRIL):
		return
	await towards(452)
	if fare:
		await shot("04_april")
	await towards(1210)
	await cross_street_trap(level._hazards.APRIL_VENT, true)
	await towards(1652)
	await hop_path([1772])
	await towards(2024)
	await towards(2424)
	await cross_street_trap(level._hazards.APRIL_BLOWER, true)
	if not await walk_end(level.Place.KHIMIK):
		return
	await towards(410)
	if fare: await shot("05_khimik")
	if not await walk_end(level.Place.KOROLEV):
		return
	await towards(721)
	if fare: await shot("06_korolev")
	await towards(916)
	await hop_path([1030, 1155])
	await cross_street_trap(level._hazards.KOROLEV_BLOWER)
	await towards(1640)
	if not await walk_end(level.Place.ZAOZERNAYA):
		return
	await towards(539)
	if fare: await shot("07_zaozernaya")
	await towards(1153)
	await cross_street_trap(level._hazards.ZAOZERNAYA_CAR)
	if not await walk_end(level.Place.CROSSING):
		return
	await ferry_leg(fare)
	if failures != failures_before:
		return
	if not await walk_end(level.Place.TELECENTER):
		return
	await towards(354)
	if fare: await shot("08_telecenter")
	await cross_street_trap(level._hazards.TELECENTER_VENT)
	if not await walk_end(level.Place.MIRA):
		return
	await towards(412)
	if fare: await shot("09_mira")
	await hop_path([525, 623, 722, 819, 918, 1030])
	await towards(1082)
	await hop_path([1200])
	if not await walk_end(level.Place.MIRA_GLIDE):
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
	check(state.has_bonus(&"glide") and is_equal_approx(state.checkpoint.x, 605), "крылья доступны у ограды Мира")
	if fare:
		var lives: int = state.lives
		await towards(792, false, false)
		await settle(39)
		check((state.lives < lives or state.lives == 3) and absf(level.player.position.x - 605) < 10,
			"неудачный пролёт вернул к точке разбега")
		await towards(700)
		check(state.has_bonus(&"glide"), "крылья вернулись после падения")
		await settle(330)
		check(not state.has_bonus(&"glide") and level._hazards.wings.visible, "крылья возвращаются по истечении времени")
		await towards(645)
		await towards(700)
	await glide_leg(943)
	await towards(954)
	check(is_equal_approx(state.checkpoint.x, 945), "чекпоинт после первого пролёта")
	if not await walk_end(level.Place.MIRA_FLIGHT):
		return
	await towards(413)
	await hop_path([507])
	await towards(612)
	check(state.has_bonus(&"glide") and level.player.position.y < 265
		and is_equal_approx(state.checkpoint.x, 380), "вторые крылья на возвышении доступны")
	if fare: await shot("10_takeoff")
	await wait_for_flock()
	await glide_leg(938)
	if not await walk_end(level.Place.SIBADI):
		return
	await towards(437)
	if fare: await shot("11_sibadi")
	if not await walk_end(level.Place.FOOD):
		return
	await towards(414)
	if fare: await shot("12_food")
	if not await walk_end(level.Place.MED):
		return
	await towards(415)
	if fare: await shot("13_med")
	if not await walk_end(level.Place.TERMINAL):
		return
	await towards(402)
	if fare: await shot("14_terminal")
	level.scene_age = level.TERMINAL_RED_SECONDS
	await towards(755)
	check(level.place == level.Place.TERMINAL and level._action().is_empty(),
		"пересечение проезда у Терминала оставляет Гену на тротуаре Мира")
	if fare: await shot("14b_mira_driveway")
	if fare:
		level.alternate()
		await settle(3)
		check(level._phone != null and not level._phone.next_legs.is_empty()
			and level._phone.next_legs[0] == level.TITLES[level.Place.CAMPUS],
			"телефон ведёт от Терминала сразу к главному корпусу")
		if level._phone != null:
			await shot("14c_mira_phone")
			level._phone.closed.emit()
			await settle(3)
	if not await walk_end(level.Place.CAMPUS):
		return
	await towards(198)
	if fare: await shot("16b_ulk1_mira")
	await towards(level.KIOSK)
	if fare: await shot("17_belyashi")
	await press("У беляшной")
	check(level._action() == "", "разговор у беляшной срабатывает один раз")
	await towards(975)
	if fare: await shot("18_main")
	if fare:
		await towards(1323)
		await shot("18b_engineers_boulevard")
	await towards(level.MAIN_DOOR)
	await press("Во двор главного корпуса")
	check(level.place == level.Place.COURT and not level.complete, "с Мира заходишь во двор главного корпуса")
	check(level._checkpoint_place == level.Place.COURT and state.has_checkpoint, "есть чекпоинт перед Двойником")
	if fare:
		await towards(level.COURT_DOOR)
		await press("Проверить дверь")
		check(level.place == level.Place.COURT and not level.campus_pass, "дверь без пропуска закрыта")
		while state.lives > 1:
			state.lose_life()
		state.lose_life()
		await settle(12)
		check(level.place == level.Place.COURT and level.snow == 3 and state.lives == 3, "рестарт двора восстанавливает снег и ловушки")
		for frame: int in 380:
			await physics_frame
			if level._hud._story_hint.visible:
				break
		check(level._hud._story_hint.visible and level._hud._hint_target.x == level.BENCH,
			"застрявшему у закрытой двери стрелка указывает на Двойника, который держит пропуск")
	await towards(level.BENCH)
	if fare: await shot("18c_double_courtyard")
	await settle(2)
	check(level._act.visible and "Поговорить" in level._act.text, "у лавочки можно поговорить с Двойником")
	level._act.pressed.emit()
	check(level._dialogue != null and not level._dialogue._skip.visible,
		"в первом разговоре с Двойником нет кнопки пропуска")
	await talk()
	check(not level._hud._story_hint.visible, "стрелка исчезает после разговора и смены цели")
	await towards(650, true)
	await settle(65)
	check(level.double.demo_ready, "Двойник повторяет шаг и прыжок")
	await press("Начать испытание")
	if fare:
		await towards(618, false, false)
		check(level.double.phase == level.double.Phase.WAIT and level.snow == 3, "провал ловушки возвращает на старт")
		check(level._dialogue != null and not level._dialogue._skip.visible,
			"после провала Двойник объясняет маршрут без кнопки пропуска")
		await talk()
		check(level._dialogue == null and not level._busy and "Повторить попытку" in level.goal,
			"после объяснения возвращаются управление и цель")
		await restart_current_chapter()
		check(level.place == level.Place.COURT and level._dialogue != null and not level._dialogue._skip.visible,
			"после перезапуска двора объяснение также идёт без кнопки пропуска")
		await talk()
		await press("Повторить попытку")
		check(level.double.phase == level.double.Phase.COFFEE and not level.campus_pass, "после объяснения можно начать повтор")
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
	check(level.double.phase == level.double.Phase.WON and level.double.position.x >= level.double.BOARD.x
		and not level.campus_pass, "Двойник остался у доски, пропуск лежит рядом")
	if fare:
		await towards(level.COURT_DOOR)
		await press("Проверить дверь")
		check(level.place == level.Place.COURT and not level.campus_pass, "победа сама по себе не открывает дверь")
	await towards(level.double.pass_x)
	if fare: await shot("18d_dropped_pass")
	await press("Поднять пропуск")
	check(level.campus_pass and level._action().is_empty(), "пропуск взят и больше не выдаётся")
	if fare:
		while state.lives > 1:
			state.lose_life()
		state.lose_life()
		await settle(12)
		check(level.campus_pass and level.double.phase == level.double.Phase.WON and level.place == level.Place.COURT,
			"контрольная точка после пропуска сохраняет победу")
	await towards(level.COURT_DOOR)
	if fare: await shot("18e_courtyard_door")
	await press("Показать пропуск")
	check(level.place == level.Place.LOBBY and level.campus_pass and not level.complete,
		"пропуск открывает вестибюль, глава продолжается")

	if fare:
		await pause_cycle("В вестибюле")
		await shot("19_lobby")
	for next: int in [level.Place.FLOOR2, level.Place.FLOOR3, level.Place.FLOOR4]:
		await towards(655)
		check(level.player.position.y < 213.0, "Гена поднялся по лестнице ногами")
		if fare: await shot("20_stair_%d" % next)
		if not await walk_end(next):
			return
	check(not level.complete, "на лестничной площадке 4-го этажа глава ещё не завершена")
	if fare: await shot("21_floor4")
	Input.action_press(&"move_right")
	for frame: int in 150:
		if not is_instance_valid(level) or level.complete:
			break
		await physics_frame
	Input.action_release(&"move_right")
	check(progress.is_level_completed(TWO), "глава завершилась в коридоре 4-го этажа")
	for frame: int in 165:
		if current_scene != null and current_scene.scene_file_path == THREE:
			break
		await physics_frame
	check(current_scene != null and current_scene.scene_file_path == THREE, "из коридора началась третья глава")
	if fare:
		await shot("22_chapter3")
