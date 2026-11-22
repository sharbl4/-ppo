extends "res://tests/test_white_nights.gd"

const MODEL = preload("res://levels/story/hockey_duel.gd")
var skating := 0


func run() -> void:
	var user_dir: RefCounted = USER_DIR_SCRIPT.new(self)
	catalog = load("res://core/levels.gd")
	state = root.get_node("GameState")
	router = root.get_node("UiRouter")
	progress = root.get_node("Progress")
	saves = root.get_node("SaveStore")
	sfx = root.get_node("Sfx")
	router.instant = true
	model_checks()
	check(not catalog.is_unlocked(catalog.find(catalog.CHAPTER_SIX)), "глава 6 закрыта до «Бесов»")
	for use_touch: bool in [false, true]:
		touch = use_touch
		await from_demons()
		if is_instance_valid(chapter) and chapter.scene_file_path == catalog.CHAPTER_SIX:
			await gambler()
		else:
			check(false, "стык в главу 6")
		state.go_to_scene(SELECT)
		await wait_scene(SELECT)
	saves.reload()
	check(progress.story_items.size() == 1, "повтор не дублирует билет")
	check(progress.story_items.get("double_petersburg_ticket", {}).get("seat") == "36", "билет и место переживают перезапуск")
	check(progress.is_level_completed(catalog.CHAPTER_SIX), "посадка сохраняет прохождение главы")
	check(saves.data.get("story_checkpoint", {}).get("boarded", false), "сохранён стык с финалом при посадке")
	progress.reset()
	saves.reload()
	check(progress.story_items.is_empty(), "сброс прогресса удаляет сюжетные предметы")
	user_dir.cleanup()
	print("Итого провалов: ", failures)
	quit(int(failures > 0))


func model_checks() -> void:
	var model := MODEL.new()
	var goals: Array[int] = []
	model.goal_scored.connect(func(phase: int) -> void: goals.append(phase))
	model.reset(1)
	model.released = true
	model.owner = "gena"
	model.puck = Vector2(model.GOAL_LINE + 2, 278)
	model.puck_velocity = Vector2(10, 0)
	model.step(0.001, 0, false)
	check(goals.is_empty(), "центр шайбы за линией ещё не гол: должна пересечь вся шайба")
	model.step(0.2, 0, false)
	check(goals.size() == 1, "пересечение всей шайбы засчитывает гол")
	model.reset(1)
	model.released = true
	model.owner = "gena"
	model.puck = Vector2(555, 238)
	model.puck_velocity = Vector2(700, 0)
	model.step(0.15, 0, false)
	check(goals.size() == 1 and model.bounce_count > 0, "мимо створа гола нет; шайба отражается от борта даже на большой скорости")
	for phase: int in [1, 2, 3]:
		model.reset(phase)
		var expected: Vector2 = model.puck
		model.skater.x = 500
		model.puck = Vector2(300, 230)
		model.damir.y = 275
		model.goal_y = 243
		model.retry("test")
		check(model.phase == phase and model.puck == expected and model.skater.x == 175 and not model.held
			and model.goal_y == (258 if phase == 2 else 278) and model.damir.y == (278 if phase == 1 else 238),
			"повтор фазы %d восстанавливает шайбу, ворота и Дамира" % phase)
	model.reset(3)
	model.owner = "gena"
	model.puck = Vector2(209, 238)
	model.held = true
	model.shoot(true)
	model.step(1.5, 0, false)
	check(model.bank_return and model.puck.x > model.damir.x, "бросок в борт огибает Дамира по геометрии льда")
	for phase: int in [2, 3]:
		model.reset(phase)
		var retries: int = model.reset_count
		model.owner = "gena"
		model.puck = model.damir - Vector2(20, 0)
		model.puck_velocity = Vector2(420, 0)
		model.step(0.03, 0, false)
		check(model.reset_count == retries + 1 and model.phase == phase and model.skater == Vector2(175, 278)
			and model.puck == Vector2(212, 278),
			"Дамир блокирует бросок фазы %d: автоматический повтор с исходных позиций" % phase)


func from_demons() -> void:
	state.go_to_scene(catalog.CHAPTER_FIVE)
	if not await wait_scene(catalog.CHAPTER_FIVE):
		check(false, "загружаются «Бесы»")
		return
	chapter = current_scene
	# Fixture starts at the final approach; the door, trigger and transition run unmodified.
	chapter._set_place(chapter.Place.ARENA, chapter.ARENA_DOOR - 64)
	await shot("00-arena-approach")
	motion(KEY_D, true)
	check(await wait_scene(catalog.CHAPTER_SIX), "обычное продолжение через дверь «Бесов» открывает «Игрока»")
	chapter = current_scene
	motion(KEY_D, false)
	check(chapter.place == chapter.Place.FOYER and absf(chapter.player.position.x - 320) < 5,
		"тот же зрительский вход и положение Гены")
	check(state.chapter_handoff.is_empty(), "данные стыка потреблены один раз")
	await shot("01-foyer")


func gambler() -> void:
	print("Управление: ", "сенсорное" if touch else "клавиатура")
	await walk(510, "Гена сам проходит от дверей до трибун")
	await use_action("На трибуну", chapter._act)
	await move_until(KEY_D, func() -> bool: return chapter._busy, "Гена замечает сгиб билета")
	await say(1)
	await walk(610, "спускается по проходу трибуны")
	await shot("02-stands")
	await walk(805, "дошёл до вылетевшей шайбы")
	await use_action("Подобрать шайбу", chapter._act)
	await walk(848, "дошёл до Дамира у борта")
	await use_action("Спросить про билет", chapter._act)
	await say(4)
	check(chapter.place == chapter.Place.ICE and chapter.duel.practice, "сразу после разговора доступна разминка")
	await skate(207)
	await use_action("Подобрать шайбу", chapter._act)
	await use_action("Бросок", chapter._act)
	if not await use_action("Начать поединок", chapter._act):
		print("Разминка: ", chapter.duel.trial_slid, chapter.duel.trial_picked, chapter.duel.trial_shot)
		return
	# Missing the dodge really fails and repeats just this puck.
	var attempt: int = chapter.duel.reset_count
	check(await wait_for(func() -> bool: return chapter.duel.reset_count > attempt, 230), "пропущенный бросок возвращает первую фазу")
	check(chapter.score == 0 and chapter.duel.phase == 1, "пропуск не продвигает счёт")
	await wait_for(func() -> bool: return chapter.duel.windup > 0.65)
	await lane(0)
	await shot("03-windup")
	await wait_for(func() -> bool: return chapter.duel.released and chapter.duel.owner == "loose", 400)
	await lane(1)
	await fetch_puck()
	print("Подбор 1: ", chapter.duel.skater, " шайба ", chapter.duel.puck, " владение ", chapter.duel.held)
	await use_action("Бросок", chapter._act)
	var first_goal: bool = await wait_for(func() -> bool: return chapter.duel.phase == 2 and not chapter._busy, 260)
	check(first_goal, "первый настоящий гол в открытые ворота")
	if not first_goal:
		print("Шайба: ", chapter.duel.puck, " игрок: ", chapter.duel.skater, " причина: ", chapter.duel.last_reason)
		return
	await shot("04-moving-goal")
	await manual_retry(2)
	await skate(209)
	await use_action("Подобрать шайбу", chapter._act)
	check(await wait_for(func() -> bool:
		return chapter.duel.next_goal_y > 271 and chapter.duel.damir.y < 252, 600), "игрок видит подходящий момент второй фазы")
	await use_action("Бросок", chapter._act)
	var second_goal: bool = await wait_for(func() -> bool: return chapter.duel.phase == 3 and not chapter._busy, 260)
	check(second_goal, "второй гол по движущимся воротам")
	if not second_goal:
		print("Шайба: ", chapter.duel.puck, " ворота: ", chapter.duel.goal_y, " причина: ", chapter.duel.last_reason)
		return
	await manual_retry(3)
	await skate(209)
	await use_action("Подобрать шайбу", chapter._act)
	await lane(0)
	await use_action("В борт", chapter._bank, KEY_Q)
	await lane(1)
	await fetch_puck()
	await shot("05-bank-return")
	print("Возврат: ", chapter.duel.skater, " борт ", chapter.duel.bank_return, " объезд ", chapter.duel.went_around, " причина ", chapter.duel.last_reason)
	check(chapter.duel.bank_return and chapter.duel.went_around, "отскок от борта и объезд Дамира по другой дорожке")
	await use_action("Бросок", chapter._act)
	var third_goal: bool = await wait_for(func() -> bool: return chapter.ticket_visible, 240)
	check(third_goal, "третий гол отдаёт билет")
	if not third_goal:
		print("Шайба: ", chapter.duel.puck, " игрок: ", chapter.duel.skater, " причина: ", chapter.duel.last_reason)
		return
	check(chapter.score == 0, "табло вернулось на 0:0")
	await shot("06-ticket")
	await say(2)
	await walk(600, "Гена сам поднимается обратно по трибунам")
	await move_until(KEY_A, func() -> bool: return chapter.place == chapter.Place.FOYER, "сам возвращается в зрительский вход")
	await move_until(KEY_A, func() -> bool: return chapter.place == chapter.Place.EXIT, "сам выходит на площадь")
	await move_until(KEY_A, func() -> bool: return chapter._busy, "Птица приземляется и сама предлагает помощь")
	await say(3)
	await walk(915, "Гена подходит к Птице")
	await shot("07-arena-bird")
	await use_action("Лететь с Птицей", chapter._act)
	await wait_for(func() -> bool: return chapter.flight_progress > 0.45, 450)
	await shot("08-irtysh-flight")
	check(await wait_for(func() -> bool: return chapter.place == chapter.Place.METRO and not chapter._busy, 650), "Птица переносит Гену через Иртыш")
	check(not state.has_bonus(&"glide"), "летит сама Птица: бонус крыльев Гене не выдаётся")
	await shot("09-metro-entry")
	await walk(700, "Гена сам сбегает по лестнице")
	await move_until(KEY_D, func() -> bool: return chapter.place == chapter.Place.PASSAGE, "входит в реальный переход")
	await walk(500, "идёт по переходу с выставочными рамами")
	await shot("10-passage")
	await move_until(KEY_D, func() -> bool: return chapter.place == chapter.Place.PLATFORM, "выходит на игровую платформу")
	await walk(320, "видит лавочку, вывеску и сколотую плитку")
	await frames(160)
	await shot("11-platform-before")
	var bench: Vector2 = chapter.PLATFORM_BENCH
	var mark: Vector2 = chapter.PLATFORM_MARK
	await walk(chapter.PLATFORM_DOOR, "сам подходит к двери поезда")
	await use_action("Сесть в поезд", chapter._act)
	await wait_for(func() -> bool: return chapter.place == chapter.Place.TRAIN)
	await frames(90)
	await shot("12-tunnel")
	check(await wait_for(func() -> bool: return chapter.returned and not chapter._busy, 600), "поезд вернулся и открыл двери")
	check(chapter.place == chapter.Place.PLATFORM and chapter.PLATFORM_BENCH == bench and chapter.PLATFORM_MARK == mark,
		"тот же экземпляр сцены, ракурс, лавочка, варежка и скол плитки")
	await walk(320, "Гена прошёл по той же платформе")
	await shot("13-platform-after")
	await walk(74, "вернулся к выходу с платформы")
	await use_action("Подняться на улицу", chapter._act)
	await say(2)
	await say(1)
	check(chapter.bus_open and chapter.BIRD_STEP == Vector2(438, 282), "Птица на той же ступеньке, автобус открыл двери")
	check(not progress.is_level_completed(catalog.CHAPTER_SIX) or touch, "до посадки глава не сохранена пройденной")
	await walk(215, "игрок сам подвёл Гену к двери автобуса")
	await shot("14-bus-door")
	await use_action("Сесть в автобус", chapter._act)
	check(chapter.complete and chapter.place == chapter.Place.BUS, "глава завершается на посадке, без трёх оплат")
	await shot("15-boarded")


func skate(target: float) -> void:
	var age := 0
	while age < 370 and absf(chapter.duel.skater.x - target) > 6:
		var game: RefCounted = chapter.duel
		var difference: float = target - game.skater.x
		var stopping: float = game.speed * absf(game.speed) / 210.0
		var want: int = 0 if absf(difference) <= absf(stopping) + 3 else (1 if difference > 0 else -1)
		steer(want)
		await frames(1)
		age += 1
	steer(0)
	await frames(48)
	check(absf(chapter.duel.skater.x - target) < 22, "скольжение и торможение к %.0f" % target)


func lane(index: int) -> void:
	if chapter.duel.lane != index:
		if touch:
			var stick: Control = chapter.get_node("TouchControls/LeftCorner")
			var point: Vector2 = stick.get_global_transform_with_canvas() * (stick.size / 2.0 + Vector2(0, -25))
			root.push_input(touch_event(point, true, 2), true)
			await frames(2)
			root.push_input(touch_event(point, false, 2), true)
		else:
			key(KEY_SPACE, true)
			await frames(2)
			key(KEY_SPACE, false)
		await frames(24)
	check(chapter.duel.lane == index, "смена дорожки на льду")


func fetch_puck() -> void:
	for i: int in 650:
		var game: RefCounted = chapter.duel
		if game.can_pick():
			steer(0)
			await use_action("Подобрать шайбу", chapter._act)
			return
		var difference: float = game.puck.x - game.skater.x
		steer(1 if difference > 16 else (-1 if difference < -16 else 0))
		await frames(1)
	steer(0)
	check(false, "доступен подбор отскока: " + str(chapter.duel.puck))


func steer(want: int) -> void:
	if skating == want:
		return
	if skating != 0:
		motion(KEY_D if skating == 1 else KEY_A, false)
	skating = want
	if want != 0:
		motion(KEY_D if want == 1 else KEY_A, true)


func manual_retry(phase: int) -> void:
	await use_action("Повтор", chapter._retry, KEY_R)
	check(chapter.duel.phase == phase and chapter.duel.skater.x == 175 and chapter.duel.puck.x == 212,
		"кнопка повтора сохраняет текущую фазу %d" % phase)


func shot(name: String) -> void:
	var folder: String = OS.get_environment("CHAPTER6_FRAMES")
	if folder.is_empty() or DisplayServer.get_name() == "headless" or touch:
		return
	await frames(3)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(name + ".png")) == OK, "кадр " + name)
