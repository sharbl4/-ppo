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
	await yard_contact()
	await yard_visual_schedule()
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
	check(chapter.photo == chapter.Photo.HELD, "получено фото билета Двойника и адрес шиномонтажа")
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
	var settings := root.get_node("Settings")
	settings.set_graphics_preset(settings.GraphicsPreset.PERFORMANCE)
	check(not settings.background_animations, "уличная сцена проверяется без фоновых анимаций")
	await walk(155, "Гена добежал до въезда на Суворова")
	check(chapter._scenery._performance_background(chapter.Place.KIROVSK) != null,
		"готовый фон Кировска выбран на «Производительности»")
	check(chapter.dog_elapsed[0] >= 0 and chapter.dog_elapsed[0] < chapter.DOG_WARNING
		and chapter._effects.playing, "собаки у ворот видны и предупреждают лаем")
	await shot("01-suvorova")
	var first_patrol: float = chapter.patrol_x[0]
	await wait_for(func() -> bool: return chapter.dog_elapsed[0] > chapter.DOG_WARNING + 0.4)
	await shot("02-suvorova-dogs")
	await wait_for(func() -> bool: return chapter.dog_elapsed[0] > chapter.DOG_WARNING + chapter.DOG_ATTACK + 0.6)
	check(chapter.patrol_x[0] != first_patrol, "патруль движется при выключенном фоне")
	await walk(437, "Гена переждал стаю и прошёл к первому патрулю")
	await shot("03-suvorova-patrol")
	await walk(885, "Гена добежал до островка у Суворова и Володарского")
	await shot("04-roundabout")
	await walk(1180, "Гена повернул на Володарского движением")
	check(chapter.yard_section == 1 and state.checkpoint.x == 1060, "после кольца камера и чекпоинт на Володарского")
	await shot("05-volodarskogo-first")
	await walk(1380, "Гена остановился у проезда на Володарского")
	await wait_for(func() -> bool: return chapter.dog_elapsed[1] > 1.36 and chapter.dog_elapsed[1] < 2.1)
	await shot("06-volodarskogo-combined")
	settings.set_graphics_preset(settings.GraphicsPreset.QUALITY)
	check(settings.background_animations and chapter._scenery._performance_background(chapter.Place.KIROVSK) == null,
		"режим «Качество» возвращает обычное рисование и фоновые анимации")
	await shot("06a-volodarskogo-quality")
	settings.set_graphics_preset(settings.GraphicsPreset.PERFORMANCE)
	await wait_for(func() -> bool: return chapter.dog_elapsed[1] > chapter.DOG_WARNING + chapter.DOG_ATTACK + 0.55)
	await walk(1704, "Гена прошёл участок с патрулём и собаками")
	await shot("07-volodarskogo-second")
	await walk(2048, "с Володарского через Димитрова Гена дошёл к Граничной")
	await shot("08-granichnaya")
	await walk(2480, "Гена прошёл путепровод у Карбышево-1")
	await shot("09-railway")
	await walk(2890, "Гена повернул с Сибирской на Профинтерна")
	check(chapter.yard_section == 4, "подход по Профинтерна сработал от движения")
	await shot("10-profinterna")
	await walk(3320, "Гена перешёл Кошевого и дошёл до площади администрации")
	check(chapter.yard_section == 5, "фасад Профинтерна, 15 открыт до погони за фото")
	await shot("11-administration")
	await walk(chapter.THEFT + 10, "парень забрал фотографию на выходе с площади")
	check(chapter.photo == chapter.Photo.STOLEN, "погоня началась")
	await shot("12-photo-chase")
	var old_instance: int = chapter.get_instance_id()
	state.restart_level()
	check(await wait_for(func() -> bool:
		return (is_instance_valid(current_scene) and current_scene.scene_file_path == catalog.CHAPTER_FIVE
			and current_scene.get_instance_id() != old_instance and not router.is_busy())), "рестарт восстановил пеший участок")
	chapter = current_scene
	check(chapter.photo == chapter.Photo.STOLEN and chapter.player.position.x < chapter.THEFT
		and chapter.yard_time < 0.25, "угрозы сброшены, кража осталась этапом сюжета")
	await walk(chapter.DROP, "Гена пробежал по проезду на площадку шиномонтажа")
	check(chapter.yard_section == 6 and await wait_for(func() -> bool: return chapter.photo == chapter.Photo.DROPPED),
		"фото лежит возле ворот")
	await shot("13-workshop")
	await use_action("Поднять фотографию", chapter._act)
	var lives: int = state.lives
	chapter.player.position.y = chapter.player.fall_limit_y + 30
	check(await wait_for(func() -> bool: return state.lives == lives - 1), "падение после подбора фото вернуло на чекпоинт")
	check(chapter.photo == chapter.Photo.RECOVERED and chapter.yard_time < 0.2
		and chapter.dog_elapsed[0] < 0 and chapter.dog_elapsed[1] < 0, "фото сохранено, собаки и патрули сброшены")
	await walk(chapter.MARAT, "Гена подошёл к Марату")
	await use_action("Показать фото Марату", chapter._act)
	await say(6)
	check(chapter.photo == chapter.Photo.RECOVERED and chapter.marat_spoken, "Марат назвал Дамира и указал путь к остановке")
	await walk(chapter.KIROVSK_STOP - 70, "Гена дошёл до остановки на Бетховена")
	await shot("14-stop")
	await board_bus(chapter.Place.ARENA, "СТАРЫЙ КИРОВСК → ХК «АВАНГАРД»", "15-bus")
	await walk(577, "после автобуса Гена вышел к арене с Лукашевича")
	await shot("16-arena-first")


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


func yard_contact() -> void:
	state.go_to_scene(catalog.CHAPTER_FIVE)
	if not await wait_scene(catalog.CHAPTER_FIVE):
		check(false, "повторный запуск для проверки контакта")
		return
	chapter = current_scene
	chapter.photo = chapter.Photo.HELD
	chapter._set_place(chapter.Place.KIROVSK, 235)
	var lives: int = state.lives
	await frames(20)
	check(chapter.dog_elapsed[0] < chapter.DOG_WARNING and state.lives == lives,
		"предупреждение собаки не наносит урона")
	check(await wait_for(func() -> bool: return state.lives == lives - 1, 165),
		"контакт со стаей во время рывка снимает жизнь")
	chapter.player.position.y = chapter.player.fall_limit_y + 24
	check(await wait_for(func() -> bool: return chapter.dog_elapsed[0] < 0.06, 75),
		"после падения стая снова начинает с предупреждения")
	check(chapter.photo == chapter.Photo.HELD, "фото до кражи осталось у Гены")

	var previous: int = chapter.get_instance_id()
	state.restart_level()
	check(await wait_for(func() -> bool:
		return (is_instance_valid(current_scene) and current_scene.get_instance_id() != previous
			and current_scene.scene_file_path == catalog.CHAPTER_FIVE and not router.is_busy())),
		"чекпоинт перезагрузился для проверки патруля")
	chapter = current_scene
	await walk(540, "Гена вошёл в зону первого патруля")
	lives = state.lives
	check(await wait_for(func() -> bool: return chapter.patrol_chase[0] > 0.0, 180),
		"патруль переходит от наблюдения к погоне")
	check(await wait_for(func() -> bool: return state.lives < lives, 180),
		"контакт во время погони снимает жизнь")
	state.go_to_scene(SELECT, true)
	await wait_scene(SELECT)


func yard_visual_schedule() -> void:
	state.go_to_scene(catalog.CHAPTER_FIVE)
	if not await wait_scene(catalog.CHAPTER_FIVE):
		check(false, "повторный запуск для проверки слоя Кировска")
		return
	chapter = current_scene
	var settings := root.get_node("Settings")
	var original: int = settings.graphics_preset
	settings.set_graphics_preset(settings.GraphicsPreset.PERFORMANCE)
	chapter._set_place(chapter.Place.KIROVSK, 800)
	check(not chapter._yard_decor.visible, "минимальный пресет выключает фоновые эффекты Кировска")
	settings.set_background_animations(true)
	settings.set_decorative_effects(1)
	check(chapter._yard_decor.visible, "смена настроек немедленно включает слой снега")
	await frames(12)
	var before: float = chapter._yard_decor.yard_snow_time
	paused = true
	await frames(12)
	check(chapter._yard_decor.yard_snow_time == before, "снег не анимируется на паузе")
	paused = false
	var player: Node2D = chapter.player
	player.position.x = 2190
	chapter.camera.snap_to_player()
	await frames(2)
	var view: Rect2 = chapter._yard_decor.yard_view
	check(view.has_point(chapter.camera.get_screen_center_position()), "слой перестраивается после скачка камеры")
	player.position.x = 800
	chapter.camera.snap_to_player()
	await frames(2)
	view = chapter._yard_decor.yard_view
	check(view.has_point(chapter.camera.get_screen_center_position()), "слой перестраивается при обратном скачке камеры")
	settings.set_graphics_preset(original)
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
