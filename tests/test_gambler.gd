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
	await yard_contact()
	saves.reload()
	check(progress.story_items.size() == 1, "повтор не дублирует билет")
	check(progress.story_items.get("double_petersburg_ticket", {}).get("seat") == "36", "билет и место переживают перезапуск")
	check(progress.is_level_completed(catalog.CHAPTER_SIX), "эпилог сохраняет прохождение главы")
	check(saves.data.get("story_checkpoint", {}).get("completed", false), "завершение сохраняется после перезапуска")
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
	model.step(0.02, 1, false)
	check(model.held and not model.pick(), "шайба подбирается автоматически и остаётся единственной")
	model.look_towards(Vector2(-1, -1))
	check(model.shoot() and model.puck_velocity.x < 0 and model.puck_velocity.y < 0
			and not model.shoot(), "быстрый поворот меняет направление единственного броска")
	model.reset(2)
	model.step(0.65, 0, false)
	model.held = false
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
	await walk(chapter.ARENA_DOOR - 24, "Гена подошёл к входу 3")
	await shot("13-arena-entry")
	await shot_ice("00-arena-approach")
	# Older saves can still contain the boarding flag from another playthrough.
	saves.data["story_checkpoint"] = {"chapter": 6, "boarded": true}
	saves.save()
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
	check(chapter.duel.held, "в разминке шайба подобрана движением")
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
	await wait_for(func() -> bool: return not chapter.duel.bank_attack, 600)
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
	await skate(211)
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
	await skate(211)
	var game: RefCounted = chapter.duel
	game.skater = Vector2(471, 240)
	game.look_towards(Vector2(1, -1))
	await frames(2)
	await use_action("Бросок", chapter._act)
	await shot_ice("05-bank-return")
	var third_goal: bool = await wait_for(func() -> bool: return chapter.ticket_visible, 240)
	check(third_goal, "третий гол отдаёт билет")
	if not third_goal:
		print("Шайба: ", chapter.duel.puck, " игрок: ", chapter.duel.skater, " причина: ", chapter.duel.last_reason)
		return
	check(chapter.score == 0, "табло вернулось на 0:0")
	await shot_ice("06-ticket")
	await say(2)
	check(chapter._action().is_empty(), "после получения билета кнопка поединка отсутствует")
	chapter.interact()
	check(chapter.place == chapter.Place.STANDS and not chapter._busy, "повторное нажатие не запускает хоккей")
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
	check(chapter.bus_open and chapter.BIRD_STEP == Vector2(438, 282), "Птица на той же ступеньке, автобус открыл двери")
	if not touch:
		await walk(chapter.STAIR_END + 20, "после поездки можно дойти до конца спуска")
		check(chapter.place == chapter.Place.METRO, "спуск после поездки не запускает посадку заново")
	check(not progress.is_level_completed(catalog.CHAPTER_SIX) or touch, "до посадки глава не сохранена пройденной")
	await move_into(chapter.Place.BUS, "Гена сам подошёл и вошёл в автобус № 24", KEY_A)
	await say(2)
	await shot_ice("15-boarded")
	await walk(chapter.BUS_RAIL_X, "Гена подобрал жетон и дошёл до поручня")
	if not touch:
		var hearts: int = state.lives
		check(await wait_for(func() -> bool: return state.lives == hearts - 1, 240),
			"торможение без поручня отнимает жизнь в последнем автобусе")
		await walk(chapter.BUS_RAIL_X, "Гена снова подбирает жетон и подходит к поручню")
	await use_action("Взяться за поручень", chapter._act)
	await walk(chapter.FARE_TARGET_X[0], "дошёл до Галины Петровны")
	await use_action("Оплатить проезд", chapter._act)
	await say(2)
	await walk(chapter.FARE_TOKEN_X[1], "подобрал второй жетон")
	await walk(chapter.FARE_TARGET_X[1], "дошёл до бабы Вали")
	await use_action("Передать жетон", chapter._act)
	await say(2)
	await walk(chapter.FARE_TOKEN_X[2], "подобрал третий жетон")
	await walk(chapter.FARE_TARGET_X[2], "дошёл до Часового")
	await use_action("Отдать последний жетон", chapter._act)
	await walk(375, "вернулся к Двойнику")
	await use_action("Подойти к Двойнику", chapter._act)
	await say(4)
	check(await wait_for(func() -> bool: return chapter._layer.has_node(^"OmskInterlude")),
		"переход начинается в автобусе")
	var interlude: Control = chapter._layer.get_node(^"OmskInterlude")
	var caption: Label = interlude.get_node(^"Caption")
	var bird: TextureRect = interlude.get_node(^"Bird")
	var meme: TextureRect = interlude.get_node(^"Meme")
	check("Гена так и не смог" in caption.text and not bird.visible and not meme.visible, "сначала титр о Гене")
	await check_interlude_hold(interlude, caption)
	check(await wait_for(func() -> bool: return caption.text == "Не пытайтесь покинуть Омск." and bird.visible),
		"второй кадр — предупреждение с Омской птицей")
	await check_interlude_hold(interlude, bird)
	check(await wait_for(func() -> bool: return meme.visible and not caption.visible and not bird.visible),
		"третий кадр — мем «Омск — Омск»")
	await check_interlude_hold(interlude, meme)
	check(await wait_for(func() -> bool: return chapter.place == chapter.Place.HOME and not chapter._busy),
		"после трёх кадров начинается эпилог")
	await walk(476, "Гена подошёл к своей двери")
	check(chapter.player.visible and chapter.player.z_index > chapter._actors.z_index,
		"Гена нарисован поверх двери")
	await shot_ice("16-home-door")
	await use_action("Открыть дверь", chapter._act)
	await say(2)
	await say(1)


func check_interlude_hold(shade: Control, content: Control) -> void:
	check(await wait_for(func() -> bool:
		return shade.modulate.a >= 0.999 and content.modulate.a >= 0.999),
		"вставка плавно появилась: " + str(content.name))
	var visible_seconds := 0.0
	while is_instance_valid(shade) and shade.modulate.a >= 0.999 and content.modulate.a >= 0.999:
		visible_seconds += root.get_process_delta_time() / Engine.time_scale
		await process_frame
		if visible_seconds > 5.3:
			break
	check(absf(visible_seconds - 5.0) < 0.12, "вставка держится пять секунд: %.2f" % visible_seconds)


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
			var point: Vector2 = stick.get_global_transform_with_canvas() * (stick.size / 2.0 + Vector2(0, -40 if index == 0 else 40))
			root.push_input(touch_event(point, true, 2), true)
			await frames(37)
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
		if game.held:
			steer(0)
			game.look_towards(Vector2.RIGHT)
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
