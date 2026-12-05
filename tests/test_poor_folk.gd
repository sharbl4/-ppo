extends SceneTree

const OBSTACLE_DRIVER = preload("res://tests/support/story_obstacle_driver.gd")

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
const LEVEL_SELECT: String = "res://ui/menus/level_select.tscn"
const TEACHER: String = "Экзаменатор"
var catalog: GDScript
var puzzle: GDScript
var exam_type: GDScript
var chapter_two_route: GDScript
var failures: int = 0
var state: Node
var router: Node
var progress: Node
var runtime: Node
var saves: Node
var chapter: Node
var touch_mode: bool = false


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var user_dir: RefCounted = USER_DIR_SCRIPT.new(self)
	catalog = load("res://core/levels.gd")
	puzzle = load("res://levels/story/campus_editor_puzzle.gd")
	exam_type = load("res://levels/story/campus_exam.gd")
	chapter_two_route = load("res://levels/story/neftyaniki_route.gd")
	state = root.get_node("GameState")
	router = root.get_node("UiRouter")
	progress = root.get_node("Progress")
	runtime = root.get_node("LevelEditorRuntime")
	saves = root.get_node("SaveStore")
	router.instant = true
	var index: int = catalog.find(catalog.CHAPTER_THREE)
	check(not catalog.is_unlocked(index) and not progress.editor_access, "новое сохранение: глава и редактор закрыты")
	state.change_level(catalog.CHAPTER_TWO)
	if not await wait_scene(catalog.CHAPTER_TWO):
		user_dir.cleanup()
		quit(1)
		return
	var previous: Node = current_scene
	if not OS.get_environment("CHAPTER3_FRAMES").is_empty():
		previous._set_place(previous.Place.LOBBY, chapter_two_route.GUARD_X)
		await frames(6)
		await shot("00-lobby-chapter-2")
	previous._set_place(previous.Place.FLOOR4, chapter_two_route.FINISH_X - 20)
	previous.player.show()
	previous.player.set_physics_process(true)
	previous.campus_pass = true
	state.add_bonus(&"glide", 30.0)
	await frames(4)
	key(KEY_D, true)
	var transitioned: bool = await wait_scene(catalog.CHAPTER_THREE)
	key(KEY_D, false)
	if not transitioned:
		user_dir.cleanup()
		quit(1)
		return
	chapter = current_scene
	check(catalog.is_unlocked(index) and chapter.campus_pass and state.has_bonus(&"glide"), "переход с главы 2 несёт пропуск и активный бонус")
	check(absf(chapter.player.position.x - chapter_two_route.FINISH_X) < 26 and chapter.player.facing == 1.0,
		"совпадают позиция и направление: %.1f, %.1f" % [chapter.player.position.x, chapter.player.facing])
	state.clear_bonuses()
	await shot("01-floor4")
	await route(false, true)
	check(progress.is_level_completed(catalog.CHAPTER_THREE), "засчитано на крыльце")
	saves.reload()
	check(progress.is_level_completed(catalog.CHAPTER_THREE) and not progress.editor_access, "основной сюжет сохраняется без побочного задания")
	state.go_to_scene(LEVEL_SELECT)
	if not await wait_scene(LEVEL_SELECT):
		user_dir.cleanup()
		quit(1)
		return
	var selection: Node = current_scene
	selection.get_node("%Carousel").select(index, false)
	var play: Control = selection.get_node("%PlayButton")
	check(not play.disabled, "карточка третьей главы доступна после загрузки сохранения")
	await click(play)
	if not await wait_scene(catalog.CHAPTER_THREE):
		user_dir.cleanup()
		quit(1)
		return
	chapter = current_scene
	check(chapter.place == chapter.Place.FLOOR4 and not chapter.exam_passed and not chapter.complete,
		"пройденная глава загружается с начала, отметка остаётся")
	touch_mode = true
	await route(true, false)
	saves.reload()
	check(progress.editor_access and progress.campus_editor_completed, "награда переживает перезагрузку сохранения")
	var legacy := FileAccess.open(saves.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version": 4, "hints_done": {"editor_tutorial": true}}))
	legacy.close()
	saves.reload()
	check(progress.editor_access and not progress.campus_editor_completed, "старый редактор доступен без ложного зачёта задания")
	await frames(45)
	user_dir.cleanup()
	print("Итого провалов: ", failures)
	quit(int(failures > 0))


func check(ok: bool, label: String) -> void:
	print("ок: " if ok else "ПРОВАЛ: ", label)
	failures += int(not ok)


func frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func wait_scene(path: String, old: Node = null) -> bool:
	for frame: int in 240:
		await physics_frame
		if is_instance_valid(current_scene) and (not is_instance_valid(old) or current_scene != old) \
				and (current_scene.scene_file_path == path or current_scene.get("level_path") == path) \
				and not router.is_busy():
			await frames(3)
			return true
	check(false, "загрузка " + path)
	return false


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap_point(point: Vector2, down: bool, index: int) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event, true)


func click(button: Control) -> void:
	var point: Vector2 = button.get_global_rect().get_center()
	if touch_mode:
		for down: bool in [true, false]:
			device_touch(point, down)
			await frames(1)
		return
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
		await frames(1)


func device_touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = root.get_final_transform() * point
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func move_stick(level: Node, offset: Vector2, down: bool) -> void:
	var stick: Control = level.get_node("TouchControls/LeftCorner")
	var point: Vector2 = stick.get_global_transform_with_canvas() * (stick.size / 2.0 + offset)
	tap_point(point, down, 1)


func walk(level: Node, target: float, jump: bool = false, until_place: int = -1) -> void:
	var direction: Key = KEY_D if target > level.player.position.x else KEY_A
	var offset := Vector2(25 if direction == KEY_D else -25, -25 if jump else 0)
	if touch_mode:
		move_stick(level, offset, true)
	else:
		if jump:
			key(KEY_SPACE, true)
		key(direction, true)
	for frame: int in 360:
		await physics_frame
		if not is_instance_valid(level) or (until_place >= 0 and level.place == until_place):
			break
		if until_place < 0 and (level.player.position.x >= target if direction == KEY_D else level.player.position.x <= target):
			break
		if not jump and OBSTACLE_DRIVER.blocked(level.player):
			await jump_obstacle(level, offset)
	if is_instance_valid(level):
		if touch_mode:
			var stick: Control = level.get_node("TouchControls/LeftCorner")
			if jump:
				var drag := InputEventScreenDrag.new()
				drag.index = 1
				drag.position = stick.get_global_transform_with_canvas() * (stick.size / 2.0 + Vector2(0, -25))
				root.push_input(drag, true)
			else:
				move_stick(level, offset, false)
		else:
			key(direction, false)
		if jump:
			await frames(34)
			if touch_mode:
				move_stick(level, Vector2(0, -25), false)
			else:
				key(KEY_SPACE, false)
		await frames(3)
	if jump:
		print("  прыжок %s → %s, опора=%s" % [target, level.player.position, level.player.is_on_floor()])


func jump_obstacle(level: Node, offset: Vector2) -> void:
	if not touch_mode:
		key(KEY_SPACE, true)
		await frames(9)
		key(KEY_SPACE, false)
		return
	var stick: Control = level.get_node("TouchControls/LeftCorner")
	var center: Vector2 = stick.size / 2.0
	for y: float in [-25.0, 0.0]:
		var drag := InputEventScreenDrag.new()
		drag.index = 1
		drag.position = stick.get_global_transform_with_canvas() * (center + Vector2(offset.x, y))
		root.push_input(drag, true)
		await frames(9 if y < 0 else 1)


func act(expected: String) -> void:
	await frames(3)
	check(chapter._act.visible and expected in chapter._act.text, "действие «%s» · %s %s" % [expected, chapter._act.text, chapter.player.position])
	if touch_mode:
		var action: Node2D = chapter.get_node("TouchControls/RightCorner/ActionA")
		if action.is_visible_in_tree():
			var point: Vector2 = action.get_global_transform_with_canvas().origin
			tap_point(point, true, 2)
			await frames(1)
			tap_point(point, false, 2)
		else:
			await click(chapter._act)
	else:
		key(KEY_E, true)
		await frames(1)
		key(KEY_E, false)
	await frames(6)


func talk(decline: bool = false) -> void:
	for line_index: int in 12:
		await frames(6)
		if not is_instance_valid(chapter) or chapter._dialogue == null:
			break
		if chapter._foreground.cctv and chapter._dialogue._index == 0:
			await shot("07b-cctv")
		if decline and chapter._dialogue._dismiss.visible:
			await shot("02b-editor-dialog")
		var speaker: String = chapter._dialogue._speaker.text
		if speaker in [TEACHER, "Антон", "Август"]:
			var kind: String = {TEACHER: "kazakov", "Антон": "anton", "Август": "august"}[speaker]
			var portrait: TextureRect = chapter._dialogue._portrait
			check(portrait.visible and portrait.texture != null and portrait.texture.resource_path.get_file() == kind + ".svg",
				"портрет соответствует реплике: " + speaker)
			if chapter._dialogue._line.text in ["Зачётку сюда. Начнём с производной.", "Пройди до двери.", "Вот. А у меня дома был."]:
				await shot("cast-" + kind)
		if decline and chapter._dialogue._dismiss.visible:
			await click(chapter._dialogue._dismiss)
		elif touch_mode:
			await click(chapter._dialogue._next)
		else:
			key(KEY_ENTER, true)
			await frames(1)
			key(KEY_ENTER, false)
	await frames(12)


func await_beat(beat: int) -> void:
	for frame: int in 600:
		if chapter.exam.beat() == beat:
			return
		await physics_frame


func exam(lose_first: bool) -> void:
	await walk(chapter, chapter.EXAM_DOOR)
	await act("аудиторию")
	await talk()
	await act("аудиторию")
	check(chapter._dialogue != null and chapter._dialogue._speaker.text == TEACHER, "пересдачу начинает Экзаменатор")
	await talk()
	if lose_first:
		await walk(chapter, 478)
		for frame: int in 1350:
			if chapter.exam_retries > 0:
				break
			if chapter.player.position.x < 440 and not chapter._busy:
				await walk(chapter, 475)
			await physics_frame
		check(chapter.exam_retries == 1 and chapter.exam.phase == exam_type.Phase.DERIVATIVE and state.lives == 3,
			"поражение восстанавливает фазу и жизни: %s / %s" % [chapter.exam_retries, state.lives])
		await talk()
	await walk(chapter, 300)
	await_beat(2)
	check(state.lives == 3, "укрытие за партой не тратит жизни")
	await walk(chapter, 525)
	await_beat(2)
	await shot("03-derivative")
	await act("Стереть")
	await talk()
	check(chapter.exam.phase == exam_type.Phase.LIMIT, "предел после производной")
	await walk(chapter, 160)
	await walk(chapter, 225, true)
	await frames(13)
	await walk(chapter, 330, true)
	await frames(13)
	await walk(chapter, 440, true)
	await frames(13)
	await walk(chapter, 525, true)
	await frames(20)
	if chapter.exam.beat() not in [2, 5]:
		await_beat(2)
	await shot("04-limit")
	await act("пределы")
	await talk()
	check(chapter.exam.phase == exam_type.Phase.DISCONTINUITY, "разрыв после предела")
	await walk(chapter, 136)
	await walk(chapter, 207, true)
	await frames(12)
	await walk(chapter, 307, true)
	await frames(12)
	await shot("05-gap")
	await walk(chapter, 415, true)
	await frames(12)
	await walk(chapter, 525, true)
	await frames(23)
	await act("точку")
	await talk()
	check(chapter.exam_passed and not state.has_bonus(&"glide"), "пересдача пройдена без крыльев")
	await act("коридор")


func lab(do_playtest: bool) -> void:
	await walk(chapter, chapter.LAB_DOOR)
	await act("Г‑415Г")
	await walk(chapter, chapter.LAB_PC)
	await shot("02-lab")
	if not do_playtest:
		await act("монитору")
		chapter._dialogue.close()
		await frames(7)
		check(chapter._dialogue == null and chapter.player.is_physics_processing() and not runtime.campus_active,
			"досрочное закрытие диалога не блокирует управление")
		await act("монитору")
		await talk(true)
		check(chapter._dialogue == null and not chapter._lab_seen and not runtime.campus_active,
			"«Не сейчас» оставляет Гену в классе, к диалогу можно вернуться")
	await act("монитору")
	await talk()
	if not await wait_scene(puzzle.EDITOR):
		return
	var screen: Node = current_scene
	check(runtime.campus_active and not runtime.start_playtest(false, Vector2.ZERO), "плейтест не доступен до ремонта")
	var playtest: Control = screen.get_node("%Header/Slot/CampusPlaytest")
	var back_to_class: Control = screen.get_node("%Header").back_button
	var visible: Rect2 = screen.get_viewport_rect()
	check(visible.encloses(playtest.get_global_rect()) and visible.encloses(back_to_class.get_global_rect()),
			"Плейтест и В класс видны на экране")
	var canvas: Control = screen.get_node("%Canvas")
	await shot("08-editor")
	if do_playtest:
		for cell: Vector2i in puzzle.MISSING:
			var point: Vector2 = canvas.get_global_transform_with_canvas() * canvas.world_to_screen((Vector2(cell) + Vector2.ONE * 0.5) * 16.0)
			device_touch(point, true)
			await frames(1)
			device_touch(point, false)
			await frames(1)
		check(puzzle.repaired(runtime.session.data), "реальные события касания закрашивают клетки")
		await click(playtest)
		if not await wait_scene(puzzle.PATH):
			return
		var test_level: Node = current_scene.get_node("Level") if current_scene.has_node("Level") else current_scene.get_child(0)
		await shot("09-playtest")
		await walk(test_level, 325)
	else:
		await click(back_to_class)
	if not await wait_scene(catalog.CHAPTER_THREE):
		return
	chapter = current_scene
	await talk()
	check(chapter.place == chapter.Place.LAB and chapter.exam_passed == do_playtest and not runtime.campus_active,
		"выход из редактора возвращает в класс и сохраняет зачёт: %s" % do_playtest)
	if do_playtest:
		await act("монитору")
		await talk()
		if not await wait_scene(puzzle.EDITOR):
			return
		check(not puzzle.repaired(runtime.session.data), "после зачёта редактор снова открывает упражнение")
		await click(current_scene.get_node("%Header").back_button)
		if not await wait_scene(catalog.CHAPTER_THREE):
			return
		chapter = current_scene
	await walk(chapter, 65)
	await act("коридор")


func route(with_lab: bool, lose_first: bool) -> void:
	check(chapter._buttons.get_child_count() == 1, "в HUD главы осталось только сюжетное действие")
	key(KEY_Q, true)
	await frames(2)
	key(KEY_Q, false)
	check(not chapter._busy and chapter.player.is_physics_processing(),
		"прежняя клавиша телефона не останавливает игру")
	if with_lab:
		router.instant = false
		await lab(false)
	await exam(lose_first)
	if with_lab:
		await lab(true)
	await walk(chapter, chapter.STAIRS_DOOR)
	await act("лестницу")
	await walk(chapter, 535)
	await shot("06-stairs")
	await walk(chapter, 29, false, chapter.Place.FLOOR2)
	check(chapter.place == chapter.Place.FLOOR2, "спуск на второй этаж")
	await walk(chapter, 29, false, chapter.Place.LOBBY)
	await walk(chapter, chapter.GUARD_X)
	await shot("07-lobby")
	await act("пропуск")
	await talk()
	check(chapter.manual_check and not chapter.complete, "ручная проверка после записи")
	if lose_first:
		await walk(chapter, 335)
		await talk()
		check(chapter.guard_retries == 1 and chapter.gates_cleared == 0, "турникет начинает цикл заново у стойки")
	for index: int in chapter.GATES.size():
		await walk(chapter, chapter.GATES[index] + 21.0)
		for frame: int in 700:
			if chapter.gate_state(index) == 2:
				break
			await physics_frame
		await walk(chapter, chapter.GATES[index] - 12.0)
		check(chapter.gates_cleared == index + 1, "пройдена створка %d" % (index + 1))
	await walk(chapter, chapter.SIDE_GATE)
	await act("калитка")
	await talk()
	await walk(chapter, 81)
	await act("тамбур")
	await walk(chapter, 133)
	check(not chapter.complete, "внутри тамбура ещё не финиш")
	await act("двери")
	await walk(chapter, chapter.PORCH_FINISH - 15)
	await shot("10-porch")
	check(chapter.complete and chapter.place == chapter.Place.PORCH, "финиш только снаружи")
	await talk()
	if await wait_scene(catalog.CHAPTER_FOUR):
		var following: Node = current_scene
		check(following.place == following.Place.PORCH and following.player.facing == -1.0,
			"обычное продолжение «Белых ночей» начинается на крыльце")


func shot(name: String) -> void:
	var path: String = OS.get_environment("CHAPTER3_FRAMES")
	if path.is_empty() or DisplayServer.get_name() == "headless":
		return
	var rendered: Array[bool] = [false]
	var on_render: Callable = func() -> void: rendered[0] = true
	RenderingServer.frame_post_draw.connect(on_render, CONNECT_ONE_SHOT)
	for frame: int in 60:
		await process_frame
		if rendered[0]:
			var pixels: Image = root.get_texture().get_image()
			pixels.save_png(path.path_join(name + ".png"))
			return
	if RenderingServer.frame_post_draw.is_connected(on_render):
		RenderingServer.frame_post_draw.disconnect(on_render)
	push_warning("Нет нового кадра для снимка: " + name)
