extends "res://tests/test_demons.gd"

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
	await yard_checkpoint_checks()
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


func yard_checkpoint_checks() -> void:
	touch = false
	state.go_to_scene(catalog.CHAPTER_FIVE)
	if not await wait_scene(catalog.CHAPTER_FIVE):
		check(false, "повторный вход для проверок двора")
		return
	chapter = current_scene
	chapter.photo = chapter.Photo.HELD
	chapter._set_place(chapter.Place.KIROVSK, chapter.YARD_TURN)
	await use_action("Свернуть во двор", chapter._act)
	await walk(500, "вышли из укрытия к первому патрулю")
	var lives: int = state.lives
	check(await wait_for(func() -> bool: return chapter.patrol_alert[0] > 0 and chapter.patrol_chase[0] == 0, 550),
		"патруль показывает сигнал до погони")
	check(await wait_for(func() -> bool: return state.lives < lives, 270), "контакт патруля наносит урон")
	var x: float = state.checkpoint.x
	check(x == 430.0, "после контакта чекпоинт остался в укрытии перед двором")
	chapter.player.hurt()
	check(chapter.photo == chapter.Photo.HELD and chapter.yard_time == 0 and chapter.patrol_x[0] == 525,
		"падение возвращает патруль, собак и фото к чекпоинту")
	await frames(90)
	# A fixture stops Gena on the exposed part of the first pack's real sweep.
	chapter.player.position.x = 867
	chapter.yard_time = 7.8
	state.reset_lives()
	lives = state.lives
	check(await wait_for(func() -> bool: return chapter._cue.begins_with("Лай") and chapter.dog_age(0) < 1.05, 550),
		"лай слышен раньше рывка")
	check(await wait_for(func() -> bool: return state.lives < lives, 160), "контакт со стаей наносит урон")
	state.go_to_scene(SELECT)
	await wait_scene(SELECT)


func model_checks() -> void:
	var model := MODEL.new()
	var goals: Array[int] = []
	model.goal_scored.connect(func(phase: int) -> void: goals.append(phase))
	model.reset(1)
	model.released = true
	model.owner = "gena"
	model.puck = Vector2(model.GOAL_LINE - 3, 278)
	model.puck_velocity = Vector2(700, 0)
	model.step(0.006, 0, false)
	check(goals.is_empty(), "пока край шайбы на линии, гола нет")
	model.step(0.08, 0, false)
	check(goals.size() == 1 and not model.active, "полный переход линии в упор засчитывается единожды")
	model.step(0.20, 0, false)
	check(goals.size() == 1, "остановленная после гола модель не повторяет сигнал")
	for y: float in [238.0, 262.0]:
		model.reset(1)
		model.released = true
		model.owner = "gena"
		model.puck = Vector2(552, y)
		model.puck_velocity = Vector2(950, 0)
		model.step(0.065, 0, false)
		check(goals.size() == 1 and model.bounce_count > 0, "максимальная скорость: борт или штанга при y=%d" % int(y))
	model.puck = Vector2(601, 278)
	model.puck_velocity = Vector2(-950, 0)
	model.step(0.06, 0, false)
	check(goals.size() == 1, "вылет из-за сетки наружу не засчитывается")
	model.reset(1, true)
	check(model.pick() and not model.pick() and model.release() and not model.pick(), "быстрый повтор подбора и отпускания")
	model.step(0.2, 0, false)
	check(model.pick() and model.shoot() and not model.shoot() and not model.pick(), "быстрый повтор броска")
	model.reset(2)
	model.step(0.65, 0, false)
	model.puck = Vector2(570, model.goal_y)
	model.owner = "gena"
	model.puck_velocity = Vector2(700, 0)
	model.step(0.1, 0, false)
	check(goals == [1, 2], "движущийся створ засчитывает цель в момент пересечения")
	model.reset(1, true)
	model.puck = Vector2(30, 211)
	model.puck_velocity = Vector2(-780, -710)
	model.step(0.12, 0, false)
	check(model.bounce_count >= 2 and model.puck.x >= model.LEFT and model.puck.y >= model.TOP, "рикошет из угла")
	for phase: int in [1, 2, 3]:
		model.reset(phase)
		var expected: Vector2 = model.puck
		model.skater.x = 500
		model.puck = Vector2(300, 230)
		model.damir.y = 275
		model.retry("test")
		check(model.phase == phase and model.puck == expected and model.skater.x == 175 and not model.held,
			"повтор фазы %d восстановил исходные позиции" % phase)


func from_demons() -> void:
	state.go_to_scene(catalog.CHAPTER_FIVE)
	if not await wait_scene(catalog.CHAPTER_FIVE):
		check(false, "загружаются «Бесы»")
		return
	chapter = current_scene
	chapter.photo = chapter.Photo.HELD
	chapter._set_place(chapter.Place.BRIDGE, chapter.LEFT_BANK + 146)
	await shot("08b-left-descent")
	await walk(chapter.DESCENT_END + 36, "спуск с моста и левобережный чекпоинт")
	await shot("09-left-approach")
	await walk(chapter.SUVOROV_APPROACH + 21, "пешеходным ходом к Суворова")
	await shot("09a-to-suvorov")
	await move_into(chapter.Place.KIROVSK, "вход в Старый Кировск")
	await yard_route()
	await walk(chapter.ARENA_DOOR - 24, "Дамир виден за стеклом у входа 3")
	await shot("13-arena-entry")
	await shot_ice("00-arena-approach")
	motion(KEY_D, true)
	check(await wait_scene(catalog.CHAPTER_SIX), "обычное продолжение через дверь «Бесов» открывает «Игрока»")
	chapter = current_scene
	motion(KEY_D, false)
	check(chapter.place == chapter.Place.FOYER and absf(chapter.player.position.x - 320) < 5,
		"тот же зрительский вход и положение Гены")
	check(state.chapter_handoff.is_empty(), "данные стыка потреблены один раз")
	await shot_ice("01-foyer")


func gambler() -> void:
	print("Управление: ", "сенсорное" if touch else "клавиатура")
	await walk(510, "Гена сам проходит от дверей до трибун")
	await use_action("На трибуну", chapter._act)
	await move_until(KEY_D, func() -> bool: return chapter._busy, "Гена слышит тренировочные команды Ги Буше")
	await say(4)
	await walk(705, "спускается по проходу трибуны")
	await shot_ice("02-stands")
	await walk(805, "дошёл до вылетевшей шайбы")
	await use_action("Подобрать шайбу", chapter._act)
	await walk(848, "дошёл до Дамира у борта")
	await use_action("Спросить про билет", chapter._act)
	await say(4)
	check(chapter.place == chapter.Place.ICE and chapter.duel.practice, "сразу после разговора доступна разминка")
	await skate(237)
	await use_action("Подобрать шайбу", chapter._act)
	await use_action("Бросок", chapter._act)
	if not await use_action("Начать поединок", chapter._act):
		print("Разминка: ", chapter.duel.trial_slid, chapter.duel.trial_picked, chapter.duel.trial_shot)
		return
	# Missing the dodge really fails and repeats just this puck.
	var attempt: int = chapter.duel.reset_count
	check(await wait_for(func() -> bool: return chapter.duel.reset_count > attempt, 230), "пропущенный бросок возвращает первую фазу")
	check(chapter.score == 0 and chapter.duel.phase == 1, "пропуск не продвигает счёт")
	check(chapter.duel.bank_attack, "после прямого броска Дамир готовит бросок в борт")
	await shot_ice("03a-bank-windup")
	await use_action("Повтор", chapter._retry, KEY_R)
	await wait_for(func() -> bool: return chapter.duel.windup > 0.65)
	await lane(0)
	await shot_ice("03-windup")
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
	await shot_ice("04-moving-goal")
	await manual_retry(2)
	await skate(211)
	await use_action("Подобрать шайбу", chapter._act)
	check(await wait_for(func() -> bool:
		var game: RefCounted = chapter.duel
		var flight: float = (game.GOAL_LINE - game.puck.x) / 418.0
		var goal: float = game._goal_at(game.elapsed + flight)
		return goal > 273 and game.damir.y < 251, 650), "подходящее окно движущихся ворот")
	await use_action("Бросок", chapter._act)
	var paused_puck: Vector2 = chapter.duel.puck
	state.pause_game()
	await frames(25)
	check(chapter.duel.puck == paused_puck, "на паузе шайба в полёте стоит")
	state.resume_game()
	var second_goal: bool = await wait_for(func() -> bool: return chapter.score == 2, 260)
	check(second_goal, "второй гол по движущимся воротам")
	if not second_goal:
		print("Шайба: ", chapter.duel.puck, " ворота: ", chapter.duel.goal_y, " причина: ", chapter.duel.last_reason)
		return
	var previous_instance: int = chapter.get_instance_id()
	state.restart_level()
	check(await wait_for(func() -> bool:
		return (is_instance_valid(current_scene) and current_scene.scene_file_path == catalog.CHAPTER_SIX
			and current_scene.get_instance_id() != previous_instance and not router.is_busy())), "загрузка чекпоинта сразу после гола")
	chapter = current_scene
	check(chapter.score == 2 and chapter.duel.phase == 3, "рестарт сохранил два гола, началась третья фаза")
	await manual_retry(3)
	await skate(211)
	await use_action("Подобрать шайбу", chapter._act)
	await lane(0)
	await frames(46)
	await use_action("Прицел", chapter._bank, KEY_Q)
	await use_action("Бросок", chapter._act)
	await lane(1)
	await frames(48)
	await fetch_puck()
	await shot_ice("05-bank-return")
	check(chapter.duel.bank_return and chapter.duel.went_around, "шайба сошла с борта, Гена объехал капитана")
	await use_action("Бросок", chapter._act)
	var third_goal: bool = await wait_for(func() -> bool: return chapter.ticket_visible, 240)
	check(third_goal, "третий гол отдаёт билет")
	if not third_goal:
		print("Шайба: ", chapter.duel.puck, " игрок: ", chapter.duel.skater, " причина: ", chapter.duel.last_reason)
		return
	check(chapter.score == 0, "табло вернулось на 0:0")
	await shot_ice("06-ticket")
	await say(2)
	await walk(600, "Гена сам поднимается обратно по трибунам")
	await move_until(KEY_A, func() -> bool: return chapter.place == chapter.Place.FOYER, "сам возвращается в зрительский вход")
	await move_until(KEY_A, func() -> bool: return chapter.place == chapter.Place.EXIT, "сам выходит на площадь")
	await move_until(KEY_A, func() -> bool: return chapter._busy, "Птица приземляется и сама предлагает помощь")
	await say(3)
	await walk(915, "Гена подходит к Птице")
	await shot_ice("07-arena-bird")
	await use_action("Лететь с Птицей", chapter._act)
	await wait_for(func() -> bool: return chapter.flight_progress > 0.45, 450)
	await shot_ice("08-irtysh-flight")
	check(await wait_for(func() -> bool: return chapter.place == chapter.Place.METRO and not chapter._busy, 650), "Птица переносит Гену через Иртыш")
	check(not state.has_bonus(&"glide"), "летит сама Птица: бонус крыльев Гене не выдаётся")
	await shot_ice("09-metro-entry")
	await walk(559, "Гена прошёл под первым пролётом навеса")
	await shot_ice("09b-metro-stairs")
	await walk(700, "Гена сам сбегает по лестнице")
	await move_until(KEY_D, func() -> bool: return chapter.place == chapter.Place.PASSAGE, "входит в реальный переход")
	await walk(500, "идёт по переходу с выставочными рамами")
	await shot_ice("10-passage")
	await move_until(KEY_D, func() -> bool: return chapter.place == chapter.Place.PLATFORM, "выходит на игровую платформу")
	await walk(320, "видит лавочку, вывеску и сколотую плитку")
	await frames(160)
	await shot_ice("11-platform-before")
	var bench: Vector2 = chapter.PLATFORM_BENCH
	var mark: Vector2 = chapter.PLATFORM_MARK
	await walk(chapter.PLATFORM_DOOR, "сам подходит к двери поезда")
	await use_action("Сесть в поезд", chapter._act)
	await wait_for(func() -> bool: return chapter.place == chapter.Place.TRAIN)
	await frames(90)
	await shot_ice("12-tunnel")
	check(await wait_for(func() -> bool: return chapter.returned and not chapter._busy, 600), "поезд вернулся и открыл двери")
	check(chapter.place == chapter.Place.PLATFORM and chapter.PLATFORM_BENCH == bench and chapter.PLATFORM_MARK == mark,
		"тот же экземпляр сцены, ракурс, лавочка, варежка и скол плитки")
	await walk(320, "Гена прошёл по той же платформе")
	await shot_ice("13-platform-after")
	await walk(74, "вернулся к выходу с платформы")
	await use_action("Подняться на улицу", chapter._act)
	await say(2)
	await say(1)
	check(chapter.bus_open and chapter.BIRD_STEP == Vector2(438, 282), "Птица на той же ступеньке, автобус открыл двери")
	if not touch:
		await walk(chapter.STAIR_END + 20, "после поездки можно дойти до конца спуска")
		check(chapter.place == chapter.Place.METRO, "спуск после поездки не запускает посадку заново")
	check(not progress.is_level_completed(catalog.CHAPTER_SIX) or touch, "до посадки глава не сохранена пройденной")
	await walk(215, "игрок сам подвёл Гену к двери автобуса")
	await shot_ice("14-bus-door")
	await use_action("Сесть в автобус", chapter._act)
	check(chapter.complete and chapter.place == chapter.Place.BUS, "глава завершается на посадке, без трёх оплат")
	await shot_ice("15-boarded")


func skate(target: float) -> void:
	var age := 0
	while age < 370 and absf(chapter.duel.skater.x - target) > 6:
		var game: RefCounted = chapter.duel
		var difference: float = target - game.skater.x
		var stopping: float = game.speed * game.speed / 760.0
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
	check(chapter.duel.phase == phase and chapter.duel.skater.x == 175 and chapter.duel.puck.x == 207,
		"кнопка повтора сохраняет текущую фазу %d" % phase)


func shot_ice(name: String) -> void:
	var folder: String = OS.get_environment("CHAPTER6_FRAMES")
	if folder.is_empty() or DisplayServer.get_name() == "headless" or touch:
		return
	await frames(3)
	if OS.get_environment("CHAPTER56_CAPTURE") == "1":
		RenderingServer.force_draw(false)
	else:
		await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(name + ".png")) == OK, "кадр " + name)



func shot(name: String) -> void:
	if not touch:
		await super.shot(name)
