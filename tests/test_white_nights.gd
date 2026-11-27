extends SceneTree

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
const OBSTACLE_DRIVER = preload("res://tests/support/story_obstacle_driver.gd")
const SELECT: String = "res://ui/menus/level_select.tscn"

var catalog: GDScript
var chapter: Node
var state: Node
var router: Node
var progress: Node
var saves: Node
var sfx: Node
var cues: Array[StringName] = []
var touch: bool = false
var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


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
	var index: int = catalog.find(catalog.CHAPTER_FOUR)
	check(index >= 0 and catalog.is_ready(index) and not catalog.is_unlocked(index), "новая глава готова и закрыта до прохождения третьей")
	progress.mark_level_completed(catalog.CHAPTER_THREE)
	saves.save()
	saves.reload()
	check(catalog.is_unlocked(index), "сохранение главы 3 открывает главу 4")
	if await select_chapter(index):
		await route(false)
		saves.reload()
		check(progress.is_level_completed(catalog.CHAPTER_FOUR), "финиш главы переживает перезагрузку сохранения")
	touch = true
	if await select_chapter(index):
		check(chapter.place == chapter.Place.PORCH and not chapter.ticket_inside, "повтор с карточки начинается на крыльце")
		await route(true)
		if chapter.scene_file_path == catalog.CHAPTER_FIVE:
			await walk(chapter.HALL_DOOR, "сенсорное управление ведёт Гену к входу после стыка")
			await use_action("Войти в вокзал", chapter._act)
			check(chapter.place == chapter.Place.HALL, "касание открывает дверь вокзала")
	user_dir.cleanup()
	print("Итого провалов: ", failures)
	quit(int(failures > 0))


func check(ok: bool, description: String) -> void:
	print("ок: " if ok else "ПРОВАЛ: ", description)
	failures += int(not ok)


func frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func wait_for(condition: Callable, maximum: int = 420) -> bool:
	for i: int in maximum:
		if condition.call():
			return true
		await physics_frame
	return false


func wait_scene(path: String) -> bool:
	return await wait_for(func() -> bool:
		return is_instance_valid(current_scene) and current_scene.scene_file_path == path and not router.is_busy()
	)


func select_chapter(index: int) -> bool:
	state.go_to_scene(SELECT)
	if not await wait_scene(SELECT):
		check(false, "открывается выбор глав")
		return false
	current_scene.get_node("%Carousel").select(index, false)
	var play: Control = current_scene.get_node("%PlayButton")
	check(not play.disabled, "доступна карточка «Белые ночи»")
	await press(play, KEY_NONE)
	if not await wait_scene(catalog.CHAPTER_FOUR):
		check(false, "карточка открывает сцену главы")
		return false
	chapter = current_scene
	check(not state.has_bonus(&"glide"), "у Гены нет крыльев")
	return true


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func touch_event(point: Vector2, down: bool, index: int) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	return event


func motion(code: Key, down: bool) -> void:
	if not touch:
		key(code, down)
		return
	var stick: Control = chapter.get_node("TouchControls/LeftCorner")
	var offset: Vector2 = Vector2(-25 if code == KEY_A else 25, 0)
	var point: Vector2 = stick.get_global_transform_with_canvas() * (stick.size / 2.0 + offset)
	root.push_input(touch_event(point, down, 1), true)


func press(button: Control, code: Key) -> void:
	var point: Vector2 = button.get_global_rect().get_center()
	for down: bool in [true, false]:
		if touch:
			if is_instance_valid(chapter):
				var controls: Node = chapter.get_node_or_null("TouchControls")
				if controls != null and button == controls._primary:
					point = controls.get_node("RightCorner/ActionA").get_global_transform_with_canvas().origin
				elif controls != null and button in controls._secondary:
					point = controls.get_node("RightCorner/ActionB").get_global_transform_with_canvas().origin
			Input.parse_input_event(touch_event(root.get_final_transform() * point, down, 0))
			Input.flush_buffered_events()
		elif code != KEY_NONE:
			key(code, down)
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.global_position = point
			event.pressed = down
			root.push_input(event, true)
		await frames(1)
	await frames(3)


func move_until(code: Key, condition: Callable, description: String, max_frames: int = 410) -> bool:
	motion(code, true)
	var reached: bool = false
	for frame: int in max_frames:
		if condition.call():
			reached = true
			break
		if OBSTACLE_DRIVER.blocked(chapter.player):
			obstacle_jump(code, true)
			await frames(9)
			obstacle_jump(code, false)
		await physics_frame
	motion(code, false)
	await frames(2)
	check(reached, description)
	return reached


func obstacle_jump(code: Key, held: bool) -> void:
	if not touch:
		key(KEY_SPACE, held)
		return
	var stick: Control = chapter.get_node("TouchControls/LeftCorner")
	var offset := Vector2(-25 if code == KEY_A else 25, -25 if held else 0)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = stick.get_global_transform_with_canvas() * (stick.size / 2.0 + offset)
	root.push_input(drag, true)


func walk(x: float, description: String) -> bool:
	var right: bool = chapter.player.position.x < x
	return await move_until(KEY_D if right else KEY_A, func() -> bool:
		var position_x: float = chapter.player.position.x
		return position_x >= x if right else position_x <= x
	, description)


func move_into(place: int, description: String, code: Key = KEY_D) -> bool:
	return await move_until(code, func() -> bool: return chapter.place == place, description)


func say(count: int) -> void:
	for i: int in count:
		var present: bool = await wait_for(func() -> bool: return chapter._dialogue != null, 210)
		check(present, "доступна реплика %d" % (i + 1))
		if not present:
			return
		await frames(4)
		await press(chapter._dialogue._next, KEY_ENTER)


func use_action(text: String, button: Control, code: Key = KEY_E) -> bool:
	var active: bool = await wait_for(func() -> bool: return button.visible and text in button.text, 500)
	check(active, "доступно действие «%s»" % text)
	if active:
		await press(button, code)
	return active


func route(with_loops: bool) -> void:
	if not await move_into(chapter.Place.RIDE, "с крыльца начинается поездка", KEY_A):
		return
	check(await wait_for(func() -> bool: return chapter.place == chapter.Place.EAST and not chapter._busy),
		"поездка заканчивается на Любинском")
	await walk(chapter.BENCH - 67, "Гена подошёл к неподвижной Любочке")
	if not with_loops: await shot("01a-lyuba-still")
	await move_until(KEY_D, func() -> bool: return chapter._busy, "встреча у скамьи началась")
	check(await wait_for(func() -> bool: return chapter.phone_up), "Гена поднял телефон после движения статуи")
	check(is_equal_approx(chapter.lyuba_walk, 1.0), "Любочка замерла у следов")
	if not with_loops: await shot("01b-lyuba-phone")
	await say(4)
	check(chapter.ticket_closeup and not chapter.phone_up, "показан потёртый сгиб билета")
	if not with_loops: await shot("01c-ticket")
	await say(1)
	check(chapter.ticket_inside, "билет убран во внутренний карман")
	if not with_loops:
		await frames(16)
		await walk(469, "прошли вдоль скамьи к боковому проезду")
		await shot("01d-lyuba-road")
		await walk(808, "подошли к восточному навесу перехода")
		await shot("01d-east-crossing")
	await move_into(chapter.Place.CROSSING, "вход в переход с восточной стороны")
	if not with_loops:
		await walk(115, "дошли до музыкантов вдоль стены")
		await shot("01e-underpass")
	await move_into(chapter.Place.WEST, "выход на западный тротуар")
	if not with_loops: await shot("02a-west-crossing")
	await walk(chapter.MANHOLE - 39, "Степаныч появился из люка")
	await say(1)
	if not with_loops:
		await frames(22)
		await shot("02-stepanych")
	await move_into(chapter.Place.ASCENT, "от ОмГМУ сразу вышли к подножию лестницы")
	check(chapter.crowd_x() < 0, "гид входит с левого края участка")
	await walk(105, "подошли к нижней ступени")
	var base_y: float = chapter.player.position.y
	await walk(208, "поднялись по лестнице пешком")
	if not with_loops:
		await shot("02b-ascent-stairs")
	await walk(399, "вышли на площадь над лестницей")
	check(chapter.player.is_on_floor() and chapter.player.position.y < base_y - 60,
		"подъём изменил высоту игрока без прыжка")
	if not with_loops:
		await walk(619, "дошли до открытой площади со сценой")
		await shot("03a-square-stage")
		check(await wait_for(func() -> bool: return chapter.crowd_x() >= 635 and chapter.crowd_x() < 665, 540),
			"группа пешком дошла до площади")
		await shot("03a-tourists")
	await walk(chapter.PROMOTER - (80 if with_loops else 32), "дошли до промоутера")
	if with_loops:
		for expected: int in range(1, 4):
			if not await use_action("Взять листовку", chapter._flyer_button, KEY_F):
				return
			var before: int = expected - 1
			await move_until(KEY_D, func() -> bool: return chapter.leaflet_loops > before, "петля %d вернула на площадь" % expected)
			check(absf(chapter.player.position.x - chapter.LOOP_START) < 4 and not chapter.flyer,
				"после склейки тот же вход и листовку можно отклонить")
			if expected == 1: await say(1)
			if expected == 2:
				check(chapter._dialogue._line.text == "Вам уже давали?", "третья встреча меняет реплику")
				await say(1)
				await frames(22)
				await shot("03b-stage-loop")
			if expected < 3:
				await walk(chapter.PROMOTER - 80, "снова подошли к промоутеру")
		await walk(chapter.MITTEN, "рукавица лежит у сцены")
		await use_action("Поднять рукавицу", chapter._act)
		await move_into(chapter.Place.WEST, "спустились к ОмГМУ", KEY_A)
		await walk(chapter.MANHOLE + 15, "вернулись к люку")
		await use_action("Вернуть рукавицу", chapter._act)
		await say(2)
		check(chapter.mitten_returned and not chapter.mitten_held, "возврат рукавицы дал подсказку")
		await move_into(chapter.Place.ASCENT, "вернулись на подъём после возврата рукавицы")
		await walk(chapter.PROMOTER - 32, "нашли группу")
	if not await move_until(KEY_D, func() -> bool: return chapter.crowd_passed,
			"Гена входит в движущуюся группу без кнопки", 850):
		return
	check(chapter.crowd_passed and (chapter.leaflet_loops == 3 if with_loops else chapter.leaflet_loops == 0),
		"маршрут через группу %s" % ("после петли" if with_loops else "с первой попытки, без рукавицы"))
	await walk(chapter.PROMOTER + 68, "прошли мимо промоутера")
	await walk(1207, "по тому же тротуару поднялись выше площади")
	if not with_loops: await shot("03c-upper-lenina")
	await move_into(chapter.Place.THEATRE, "подъём вывел прямо к драмтеатру")
	if not with_loops:
		await walk(370, "подошли к фасаду драмтеатра")
		await shot("04a-theatre")
		await walk(800, "прошли изгиб улицы Ленина")
		await shot("04c-lenina-bend")
	await move_into(chapter.Place.TARA, "поворот на Тарскую")
	await walk(354, "дальний вид арки от фонтана")
	if not with_loops: await shot("04b-tara-approach")
	await move_into(chapter.Place.GATE, "чекпоинт перед площадкой")
	check(absf(state.checkpoint.x - chapter.LAMP) < 1.0, "чекпоинт у повторяющегося фонаря")
	check("фонаря" in chapter._goal_line.text and chapter._gate_line.text == "ЗАКРЫТО",
		"у фонаря есть инструкция дождаться сигнала")
	if not with_loops: await shot("05a-gate-wait")
	if with_loops:
		await move_until(KEY_D, func() -> bool: return chapter.gate_retries > 0, "ранний рывок вернул к фонарю")
		check(absf(chapter.player.position.x - chapter.LAMP) < 8, "возврат без потери жизни")
	await wait_open()
	check("ОТКРЫТО" in chapter._gate_line.text and "вправо" in chapter._goal_line.text,
		"зелёный отсчёт подсказывает идти к наледи")
	if not with_loops: await shot("05a-gate-go")
	await walk(chapter.ICE - 1, "в паузу дошли до наледи")
	check(chapter.ice_seen and not chapter._act.visible, "первый подход открывает наледь и ждёт следующей паузы")
	check("Вернись к фонарю" in chapter._goal_line.text, "подсказка объясняет возврат к фонарю")
	if not with_loops: await shot("05a-gate-open")
	check(await wait_for(func() -> bool: return chapter.gate_state() == chapter.Gate.WARNING, 300), "видно предупреждение перед закрытием")
	if not with_loops: await shot("05b-gate-signal")
	var expected_retries: int = 2 if with_loops else 1
	check(await wait_for(func() -> bool: return chapter.gate_retries >= expected_retries, 220), "закрытие возвращает игрока к фонарю")
	check(chapter.snow_sweep > 0 and chapter.prints.is_empty(), "при возврате снег заметает следы")
	await wait_open()
	await walk(chapter.ICE - 6, "повторный подход к наледи")
	check("Нажми" in chapter._goal_line.text and chapter._act.visible, "после возврата видно действие у льда")
	if not with_loops: await shot("05c-gate-action")
	await use_action("Сбить наледь", chapter._act)
	check(chapter.gate_opened, "наледь сбита штатной кнопкой")
	await say(3)
	check(chapter.gate_aperture() >= 0.95, "Часовой вручную открыл ворота")
	await walk(759, "игрок прошёл под аркой")
	await move_until(KEY_D, func() -> bool: return chapter._busy, "после арки Гена достал телефон")
	check(await wait_for(func() -> bool: return chapter._dialogue != null), "Гена набрал сообщение маме")
	if not with_loops: await shot("06-draft")
	await say(1)
	check(chapter.draft_saved and chapter.draft_text == "Я уезжаю", "сообщение осталось черновиком")
	check(await wait_for(func() -> bool: return chapter.place == chapter.Place.STATION), "вторая поездка закончилась на площади")
	if not with_loops: await shot("07a-station")
	await station_handoff()


func station_handoff() -> void:
	var previous_instant: bool = router.instant
	router.instant = false
	await say(1)
	check(await wait_for(func() -> bool: return chapter.reach_progress >= 0.8, 90),
		"Гена тянется за билетом на площади")
	var position_before: Vector2 = chapter.player.position
	var camera_before: Vector2 = chapter.camera.get_screen_center_position()
	var facing_before: float = chapter.player.facing
	var clock_before: float = chapter.clock
	var ambience: AudioStream = chapter._ambient.stream
	await shot("00-white-nights")
	var covered := false
	for i: int in 120:
		covered = covered or router.get_curtain().visible
		if is_instance_valid(current_scene) and current_scene.scene_file_path == catalog.CHAPTER_FIVE and not router.is_busy():
			break
		await physics_frame
	router.instant = previous_instant
	var arrived: bool = is_instance_valid(current_scene) and current_scene.scene_file_path == catalog.CHAPTER_FIVE
	check(arrived and covered and not paused, "глава 5 началась автоматически через стандартную шторку")
	if not arrived:
		return
	chapter = current_scene
	check(chapter.place == chapter.Place.STATION and chapter.player.position.distance_to(position_before) < 1
		and chapter.camera.get_screen_center_position().distance_to(camera_before) < 1
		and chapter.player.facing == facing_before and chapter.reaching_ticket and chapter.reach_progress == 1,
		"стык сохраняет положение, ракурс и жест Гены")
	check(chapter.clock >= clock_before and chapter._ambient.stream == ambience and chapter._ambient.playing,
		"снег, прохожие и звук площади продолжаются")
	check(chapter._hud.animate_entrance, "HUD появляется стандартной анимацией при смене главы")
	check(state.chapter_handoff.is_empty() and chapter.player.is_physics_processing()
		and chapter.get_node("TouchControls").visible, "управление доступно сразу после перехода")
	check(cues.has(&"snow_step") and cues.has(&"station_announcement"), "запущены локальные звуки снега и объявления")
	await shot("01-station")


func wait_open() -> void:
	check(await wait_for(func() -> bool:
		return chapter.gate_state() == chapter.Gate.OPEN and chapter.gate_age < 1.8
	, 480), "по сигналу найдена пауза")


func shot(name: String) -> void:
	var folder: String = OS.get_environment("CHAPTER4_FRAMES")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	check(image.save_png(folder.path_join(name + ".png")) == OK, "снимок обычной камеры " + name)
