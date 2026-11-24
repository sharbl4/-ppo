extends "res://tests/test_white_nights.gd"



func run() -> void:
	var user_dir: RefCounted = USER_DIR_SCRIPT.new(self)
	catalog = load("res://core/levels.gd")
	state = root.get_node("GameState")
	router = root.get_node("UiRouter")
	progress = root.get_node("Progress")
	saves = root.get_node("SaveStore")
	sfx = root.get_node("Sfx")
	sfx.played.connect(func(id: StringName) -> void: cues.append(id))
	router.instant = true
	var index: int = catalog.find(catalog.CHAPTER_FIVE)
	check(catalog.is_ready(index) and not catalog.is_unlocked(index), "«Бесы» закрыты до «Белых ночей»")
	progress.mark_level_completed(catalog.CHAPTER_THREE)
	if await select_chapter(catalog.find(catalog.CHAPTER_FOUR)):
		await route(false)
		if is_instance_valid(chapter) and chapter.scene_file_path == catalog.CHAPTER_FIVE:
			check(not progress.is_level_completed(catalog.CHAPTER_FIVE), "до входа в арену глава не пройдена")
			await demons()
	saves.reload()
	check(progress.is_level_completed(catalog.CHAPTER_FIVE), "глава 5 записана на диск после входа")
	check(catalog.is_unlocked(index), "прошедшему главу 4 доступна карточка «Бесов»")
	await ball_retry()
	for audio: AudioStreamPlayer in sfx.players:
		audio.stop()
	await frames(4)
	user_dir.cleanup()
	print("Итого провалов: ", failures)
	quit(int(failures > 0))


func demons() -> void:
	await walk(chapter.HALL_DOOR, "игрок пробежал площадь до главного входа")
	await use_action("Войти в вокзал", chapter._act)
	await shot("02a-vestibule")
	await walk(473, "игрок прошёл в зал ожидания")
	await shot("02-hall")
	await walk(907, "дошёл до подхода к перрону")
	await use_action("К перрону", chapter._act)
	await walk(493, "состав стоит у платформы")
	await shot("03-platform")
	var first_minute: int = chapter.delayed_minutes
	check(await wait_for(func() -> bool: return chapter.delayed_minutes == first_minute + 1, 600),
		"повтор объявления сдвигает отправление на одну минуту")
	await walk(chapter.READER, "дошли до сканера")
	await use_action("Сканировать билет", chapter._act)
	check(chapter.ticket_scanned and chapter.ticket_text == chapter.DESTINATION, "сканер принял билет, бумага пока прежняя")
	check(await wait_for(func() -> bool:
		return chapter.ticket_text.length() > 3 and chapter.ticket_text.length() < chapter.DESTINATION.length()),
		"Петербург исчезает по буквам")
	await shot("04-ticket")
	await say(2)
	check(chapter.ticket_text == "ОМСК" and chapter.SEAT == "36" and chapter.CARRIAGE == "07",
		"назначение — Омск, вагон и место прежние")
	await walk(110, "возврат вдоль перрона")
	await use_action("Вернуться в зал", chapter._act)
	await walk(chapter.LOST_FOUND, "бюро находок в зале")
	await use_action("Обратиться в бюро находок", chapter._act)
	await shot("04a-photo-ticket")
	await say(2)
	check(chapter.photo == chapter.Photo.HELD, "получено фото билета Двойника и адрес гаражей")
	await walk(112, "к выходу из вокзала")
	await use_action("На улицу", chapter._act)
	await say(1)
	for pile: Rect2 in chapter.SNOW_PILES:
		await jump_over(pile.position.x, pile.end.x)
	await walk(chapter.SNOW_GATE, "прошли между валами до Ильдара")
	for i: int in 3:
		await use_action("Расчистить калитку", chapter._act)
	await say(1)
	await board_bus(chapter.Place.RIVER, "ВОКЗАЛ → ПЛОЩАДЬ БУХГОЛЬЦА", "04b-bus-to-square")
	await walk(340, "площадь Бухгольца и шар на постаменте")
	await shot("05-square")
	await walk(643, "шар катится вслед за Геной по набережной")
	await shot("06-river-chase")
	for obstacle: Rect2 in chapter.RIVER_OBSTACLES:
		await jump_over(obstacle.position.x, obstacle.end.x)
	await walk(1830, "дошли до конца набережной")
	check(await wait_for(func() -> bool: return chapter.ball_finished), "погоня закончилась до моста")
	await move_into(chapter.Place.BRIDGE, "подъём на мост с правого берега")
	check(chapter.photo == chapter.Photo.HELD, "фото осталось у Гены после «Державы»")
	await bridge_route()
	await yard_route()
	await walk(chapter.ARENA_FRONT, "главный фасад арены виден с площади")
	check(chapter._ambient.playing, "на подходе уже слышно трибуны")
	await shot("12-arena")
	await walk(chapter.ARENA_DOOR - 24, "зрительский вход и остекление")
	check(chapter.captain_seen, "за стеклом замечен Дамир с планшеткой")
	check(not progress.is_level_completed(catalog.CHAPTER_FIVE), "перед порогом сохранение ещё не завершено")
	await shot("13-arena-entry")
	await move_until(KEY_D, func() -> bool:
		return (is_instance_valid(current_scene) and current_scene.scene_file_path == catalog.CHAPTER_SIX) \
			or (is_instance_valid(chapter) and chapter.place == chapter.Place.FOYER),
		"игрок сам пересёк порог зрительского входа")
	check(progress.is_level_completed(catalog.CHAPTER_FIVE), "финиш главы у входа сохранён")
	if ResourceLoader.exists(catalog.CHAPTER_SIX):
		check(await wait_scene(catalog.CHAPTER_SIX), "из зрительского входа продолжается глава «Игрок»")
		chapter = current_scene
		check(chapter.place == chapter.Place.FOYER and absf(chapter.player.position.x - 320) < 5,
			"тот же вход и ракурс в главе 6")
		state.go_to_scene(SELECT, true)
		await wait_scene(SELECT)
	else:
		check(chapter.complete, "«Бесы» завершены")
		await shot("14-foyer")
		touch = true
		await use_action("К выбору глав", chapter._act)
		check(await wait_scene(SELECT), "кнопка выхода работает от касания")


func bridge_route() -> void:
	await walk(236, "проход вдоль подпорной стенки")
	await shot("07-right-approach")
	var entrance: Vector2 = state.checkpoint
	var lives: int = state.lives
	var first: Vector2 = chapter.BRIDGE_GAPS[0]
	await walk(first.x - 44, "Гена сам вышел на тротуар моста")
	await wait_for(func() -> bool: return chapter.wind_age < 1.3 or fposmod(chapter.wind_age, chapter.WIND_PERIOD) < 1.2)
	await walk(first.x + 17, "проба падения в первом разрыве")
	check(await wait_for(func() -> bool: return state.lives == lives - 1), "падение снимает жизнь")
	check(chapter.player.position.distance_to(entrance) < 1 and chapter.photo == chapter.Photo.HELD,
		"падение возвращает к первому чекпоинту с фотографией")
	await walk(first.x - 46, "повторный подход к разрыву")
	check(await wait_for(func() -> bool: return chapter.wind == chapter.Wind.WARNING),
		"снег и вороны показывают скорый порыв")
	await shot("08-bridge")
	check(await wait_for(func() -> bool: return chapter.wind == chapter.Wind.GUST), "после предупреждения приходит порыв")
	for gap: Vector2 in chapter.BRIDGE_GAPS:
		await walk(gap.x - 32, "подход к разрыву на тротуаре")
		check(await wait_for(func() -> bool:
			return fposmod(chapter.wind_age + chapter.BRIDGE_GAPS.find(gap) * 1.31,
				chapter.WIND_PERIOD) < 1.25),
			"найдена пауза между порывами")
		await jump_over(gap.x, gap.y)
		if gap == chapter.BRIDGE_GAPS[1]:
			await shot("08a-irtysh")
	await walk(chapter.LEFT_BANK + 146, "спуск с пролёта к берегу")
	await shot("08b-left-descent")
	await walk(chapter.DESCENT_END + 36, "Гена сбежал по спуску на Левый берег")
	check(chapter.left_checkpoint and state.checkpoint.x > 2100, "чекпоинт после спуска")
	await shot("09-left-approach")
	await walk(chapter.PARK_TURN - 32, "переход у указателя на Старый Кировск")
	await shot("09b-kirovsk-turn")
	await walk(chapter.PARK_TURN + 310, "тропинка вдоль поймы")
	await shot("09c-bank-path")
	await walk(chapter.SUVOROV_APPROACH + 21, "по дорожке за поворотом добежали к улице Суворова")
	await shot("09a-to-suvorov")
	await move_into(chapter.Place.KIROVSK, "сворачиваем в Старый Кировск")


func yard_route() -> void:
	await walk(chapter.YARD_TURN, "компания заняла тротуар у магазина")
	await shot("10-kirovsk-shop")
	await use_action("Свернуть во двор", chapter._act)
	await walk(434, "Гена занял укрытие перед первым патрулём")
	var lives: int = state.lives
	await frames(485)
	check(state.lives == lives and chapter.patrol_alert[0] == 0, "укрытие позволяет увидеть полный цикл")
	await shot("11-kirovsk-yard")
	var first: Rect2 = chapter.YARD_OBSTACLES[0]
	await jump_over(first.position.x, first.end.x)
	await walk(811, "из второго дворового проезда видно выход стаи")
	await wait_for(func() -> bool: return chapter.dog_age(0) > 1.25 and chapter.dog_age(0) < 2.1, 520)
	await shot("11b-dogs")
	await wait_for(func() -> bool: return chapter.dog_age(0) > 2.7 and chapter.dog_age(0) < 3.4, 520)
	var second: Rect2 = chapter.YARD_OBSTACLES[1]
	await jump_over(second.position.x, second.end.x)
	await walk(1050, "укрытие между патрулём и второй стаей")
	await wait_for(func() -> bool:
		return chapter.dog_age(1) > 2.75 and (chapter.patrol_x[1] < 1100 or chapter.patrol_x[1] > 1160), 750)
	await move_until(KEY_D, func() -> bool: return chapter.photo == chapter.Photo.STOLEN,
		"парень выхватил фото у гаражей", 245)
	check(chapter.photo == chapter.Photo.STOLEN, "фото временно у парня")
	await shot("11c-garages")
	var old_instance: int = chapter.get_instance_id()
	state.restart_level()
	check(await wait_for(func() -> bool:
		return (is_instance_valid(current_scene) and current_scene.scene_file_path == catalog.CHAPTER_FIVE
			and current_scene.get_instance_id() != old_instance and not router.is_busy())), "рестарт во время погони загрузил двор")
	chapter = current_scene
	check(chapter.photo == chapter.Photo.HELD and chapter.player.position.x < chapter.THEFT
		and chapter.yard_time < 0.25, "фото снова у Гены, угрозы сброшены")
	await move_until(KEY_D, func() -> bool: return chapter.photo == chapter.Photo.STOLEN, "повтор кражи после чекпоинта", 145)

	for i: int in range(2, chapter.YARD_OBSTACLES.size()):
		var obstacle: Rect2 = chapter.YARD_OBSTACLES[i]
		await jump_over(obstacle.position.x, obstacle.end.x)
	await walk(chapter.DROP, "парень скрылся у шиномонтажа")
	check(await wait_for(func() -> bool: return chapter.photo == chapter.Photo.DROPPED),
		"фотография лежит на земле")
	await shot("11a-photo")
	await use_action("Поднять фотографию", chapter._act)
	await walk(chapter.MARAT, "подошли к Марату")
	await use_action("Показать фото Марату", chapter._act)
	await say(6)
	check(chapter.photo == chapter.Photo.RECOVERED and chapter.marat_spoken, "фото возвращено, Марат указал путь к арене")
	await move_into(chapter.Place.ARENA, "Гена пешком дошёл до Лукашевича")
	await walk(577, "первый открытый вид арены с Лукашевича")
	await shot("12a-arena-first")


func board_bus(destination: int, caption: String, frame_name: String) -> void:
	if not await move_into(chapter.Place.RIDE, "Гена сел в автобус · " + caption):
		return
	var previous_photo: int = chapter.photo
	check(chapter.ride_caption == caption and not chapter.player.visible
		and not chapter.player.is_physics_processing() and chapter._ambient.playing,
		"вид из салона, нужный маршрут и звук автобуса")
	await frames(38)
	await shot(frame_name)
	check(await wait_for(func() -> bool: return chapter.place == destination), "автобус прибыл к месту")
	check(chapter.photo == previous_photo and chapter.player.visible and chapter.player.is_physics_processing(),
		"после поездки управление и фотография у Гены")


func jump_over(left: float, right: float) -> void:
	if chapter.player.position.x < left - 32:
		await walk(left - 32, "подход к препятствию")
	key(KEY_SPACE, true)
	await move_until(KEY_D, func() -> bool:
		return chapter.player.position.x >= right + 18 and chapter.player.is_on_floor()
	, "препятствие перепрыгнуто", 85)
	key(KEY_SPACE, false)


func ball_retry() -> void:
	# Test both chase reset paths without spending the third life on the full route.
	touch = false
	state.go_to_scene(catalog.CHAPTER_FIVE)
	if not await wait_scene(catalog.CHAPTER_FIVE):
		check(false, "повторный запуск «Бесов»")
		return
	chapter = current_scene
	check(chapter.photo == chapter.Photo.ABSENT and not chapter.ticket_scanned,
		"повтор с карточки начинает историю заново")
	chapter.photo = chapter.Photo.HELD
	chapter._set_place(chapter.Place.RIVER, 415)
	await walk(chapter.BALL_START + 2, "шар сорвался с постамента")
	var lives: int = state.lives
	check(await wait_for(func() -> bool: return state.lives == lives - 1),
		"если остановиться, «Держава» догоняет Гену")
	check(chapter.photo == chapter.Photo.HELD and not chapter.ball_started
		and chapter.ball_x == chapter.BALL_PEDESTAL and chapter.player.position.x < chapter.BALL_START,
		"повтор погони возвращает шар на постамент, фото остаётся у Гены")
	await walk(chapter.BALL_START + 2, "погоню от «Державы» можно начать заново")
	check(chapter.ball_started, "шар снова запускается")
	state.go_to_scene(SELECT, true)
	await wait_scene(SELECT)


func shot(name: String) -> void:
	var folder: String = OS.get_environment("CHAPTER5_FRAMES")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	if chapter.level_path == catalog.CHAPTER_FOUR and name != "00-white-nights":
		return
	if OS.get_environment("CHAPTER56_CAPTURE") == "1":
		RenderingServer.force_draw(false)
	else:
		await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	check(image.save_png(folder.path_join(name + ".png")) == OK, "снимок обычной камеры " + name)
