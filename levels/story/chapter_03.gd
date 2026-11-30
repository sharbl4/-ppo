extends "res://levels/template/level.gd"

const OBSTACLES = preload("res://levels/story/story_obstacles.gd")
const ART = preload("res://levels/story/campus_interior.gd")
const SIDE_ROUTE = preload("res://levels/story/story_side_route.gd")
const EXAM = preload("res://levels/story/campus_exam.gd")
const PUZZLE = preload("res://levels/story/campus_editor_puzzle.gd")
const ROUTE = preload("res://levels/story/neftyaniki_route.gd")
const TALK = preload("res://levels/story/chapter_dialogue.gd")
const CAST = preload("res://levels/story/campus_cast.gd")
const AUDIO = preload("res://levels/story/chapter_audio.gd")
const EXAM_CUES: Dictionary[StringName, AudioStreamWAV] = {
	&"chalk": preload("res://assets/sounds/sfx/performance/chalk.wav"),
	&"tangent": preload("res://assets/sounds/sfx/performance/tangent.wav"),
	&"left": preload("res://assets/sounds/sfx/performance/left.wav"),
	&"right": preload("res://assets/sounds/sfx/performance/right.wav"),
	&"tin": preload("res://assets/sounds/sfx/performance/tin.wav"),
}
const THEME: Theme = preload("res://ui/theme/game_theme.tres")
const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")

enum Place { FLOOR4, EXAM_ROOM, LAB, FLOOR3, FLOOR2, LOBBY, VESTIBULE, PORCH }

const ROUTE_OBSTACLES: Dictionary = {
	Place.FLOOR4: [OBSTACLES.Kind.MAINTENANCE, 106, 195, 290, 388, 552, 637, 807, 891],
	Place.FLOOR3: [OBSTACLES.Kind.MAINTENANCE, 77, 164, 250, 348, 445, 542, 651, 752],
	Place.FLOOR2: [OBSTACLES.Kind.MAINTENANCE, 91, 173, 268, 352, 444, 545, 660, 745],
	Place.LOBBY: [OBSTACLES.Kind.MAINTENANCE, 484, 581, 683, 765],
	Place.VESTIBULE: [OBSTACLES.Kind.MAINTENANCE, 199, 278, 362, 451],
	Place.PORCH: [OBSTACLES.Kind.SNOW, 450, 524],
}

const WALK_TOKENS: Dictionary = {
	Place.FLOOR4: [Vector2(237, 17), Vector2(603, 17), Vector2(826, 37)],
	Place.FLOOR3: [Vector2(138, 17), Vector2(461, 39), Vector2(810, 17)],
	Place.FLOOR2: [Vector2(224, 17), Vector2(366, 34), Vector2(810, 17)],
	Place.LOBBY: [Vector2(121, 17), Vector2(397, 17), Vector2(848, 17)],
	Place.VESTIBULE: [Vector2(153, 17), Vector2(376, 39)],
	Place.PORCH: [Vector2(232, 17), Vector2(343, 17)],
}

const WIDTHS: Array[int] = [1110, 640, 690, 910, 910, 965, 640, 720]
const TITLES: Array[String] = ["ОмГТУ · 4-й этаж", "Пересдача по матану", "Г‑415Г · компьютерный класс",
	"Лестница · 3-й этаж", "Лестница · 2-й этаж", "ОмГТУ · вестибюль", "Главный вход · тамбур", "Проспект Мира, 11"]
const FLOOR: float = 296.0
const FEET: float = 12.2
const STAIRS_DOOR: float = 478.0
const EXAM_DOOR: float = 730.0
const LAB_DOOR: float = 978.0
const LAB_PC: float = 489.0
const GUARD_X: float = ROUTE.GUARD_X
const GATES: Array[float] = ROUTE.GATES
const SIDE_GATE: float = ROUTE.SIDE_GATE
const GATE_CYCLE: float = 7.8
const CCTV_TIME: String = ROUTE.CCTV_TIME
const PORCH_FINISH: float = 412.0

var place: Place = Place.FLOOR4
var exam = EXAM.new()
var exam_passed: bool = false
var campus_pass: bool = true
var complete: bool = false
var goal: String
var clock: float = 0.0
var gate_age: float = 0.0
var gates_cleared: int = 0
var manual_check: bool = false
var side_open: bool = false
var guard_retries: int = 0
var exam_retries: int = 0
var _gate_signal: int = -1
var _guard_checkpoint: bool = false
var _queue_seen: bool = false
var _lab_seen: bool = false
var _draft: LevelData
var _busy: bool = false
var _switching: bool = false
var _foot: Vector2
var _geometry: Node2D
var _side_tokens: Dictionary = {}
var _panels: Array[AnimatableBody2D] = []
var _background: ART
var _foreground: ART
var _layer: CanvasLayer
var _title: Label
var _goal_line: Label
var _buttons: HFlowContainer
var _act: GameButton
var _phone: Sheet
var _dialogue: TALK
var _voice: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _sounds: Dictionary = {}


var _hud_state: Array = []


func _ready() -> void:
	ground.clear()
	ground.set_cell(Vector2i(0, 19), 0, Vector2i(1, 1))
	ground.hide()
	ground.collision_enabled = false
	super()
	$Background/Far.hide()
	$Background/Near.hide()
	ground_backdrop.hide()
	_hud.set_timer_allowed(false)
	_geometry = Node2D.new()
	add_child(_geometry)
	_background = ART.new()
	_background.chapter = self
	_background.z_index = -2
	add_child(_background)
	get_viewport().size_changed.connect(_background.queue_redraw)
	_foreground = ART.new()
	_foreground.chapter = self
	_foreground.dynamic = true
	_foreground.z_index = 1
	add_child(_foreground)
	_voice = _audio_player(-9)
	_ambient = _audio_player(-23)
	_build_ui()
	GameState.life_lost.connect(_life_lost)
	var payload: Dictionary = GameState.take_chapter_handoff(Levels.CHAPTER_THREE)
	campus_pass = payload.get("pass", true)
	exam_passed = payload.get("exam_passed", false)
	_queue_seen = payload.get("queue_seen", false)
	_lab_seen = payload.get("lab_seen", false)
	_draft = payload.get("draft")
	_side_tokens = payload.get("collected_tokens", {})
	var position_in_room: Vector2 = payload.get("position", Vector2(ROUTE.FINISH_X, FLOOR - FEET))
	_set_place(payload.get("place", Place.FLOOR4), position_in_room.x)
	player.position = position_in_room
	player.facing = payload.get("facing", 1.0)
	player.body.scale.x = player.facing
	GameState.set_checkpoint(player.global_position)
	GameState.level_time = payload.get("elapsed", 0.0)
	if payload.has("lives"):
		GameState.lives = payload["lives"]
		GameState.lives_changed.emit(GameState.lives)
		GameState.level_start_score = payload["start_score"]
		GameState.score = payload["score"]
		GameState.score_changed.emit(GameState.score)
		GameState.set_level_tokens(payload["tokens"])
	var bonuses: Dictionary = payload.get("bonuses", {})
	for bonus: StringName in bonuses:
		GameState.add_bonus(bonus, bonuses[bonus])
	if payload.get("editor_reward", false):
		_show_reward.call_deferred()


func _show_reward() -> void:
	await _say([["Антон", "Дошёл. Уровень запускается."],
		["Август", "А теперь свои делай. Редактор в «Моих уровнях»."]])


func _audio_player(volume: float) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.bus = &"SFX"
	node.volume_db = volume
	add_child(node)
	return node


func _clip(kind: StringName) -> AudioStreamWAV:
	var prepared := EXAM_CUES.get(kind) as AudioStreamWAV
	if prepared != null:
		return prepared
	if not _sounds.has(kind):
		_sounds[kind] = AUDIO.clip(kind)
	return _sounds[kind]


func _sound(kind: StringName) -> void:
	_voice.stream = _clip(kind)
	_voice.play()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_title = _label(18, 43)
	_goal_line = _label(11, 66)
	_buttons = HFlowContainer.new()
	_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_layer.add_child(_buttons)
	_act = _button("Действие", KEY_E, interact)
	var phone: GameButton = _button("Телефон", KEY_Q, _open_phone)
	$TouchControls.bind_story_actions(_buttons, _act, [phone])
	SafeArea.watch(self, _fit_labels)


func _fit_labels() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	for label: Label in [_title, _goal_line]:
		var top: float = 43.0 if label == _title else 66.0
		label.offset_left = insets.x + 8
		label.offset_right = -insets.z - 8
		label.offset_top = top + insets.y
		label.offset_bottom = top + 22 + insets.y


func _label(size: int, top: float) -> Label:
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.offset_bottom = top + 22
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_constant_override(&"outline_size", 4)
	label.add_theme_color_override(&"font_outline_color", Color("233039"))
	_layer.add_child(label)
	return label


func _button(caption: String, key: Key, callback: Callable) -> GameButton:
	var button := GameButton.new()
	button.text = caption
	button.theme = THEME
	button.variant = GameButton.Variant.SECONDARY
	button.size_preset = GameButton.Size.SMALL
	button.focus_mode = Control.FOCUS_NONE
	var event := InputEventKey.new()
	event.physical_keycode = key
	button.shortcut = Shortcut.new()
	button.shortcut.events = [event]
	button.pressed.connect(callback)
	_buttons.add_child(button)
	return button


func _set_place(next: Place, spawn: float) -> void:
	place = next
	if place == Place.PORCH:
		UiRouter.prepare_stage(self, Levels.CHAPTER_FOUR, "PackedScene")
	else:
		UiRouter.clear_stage()
	clock = 0.0
	var width: int = WIDTHS[place]
	_build_geometry(width)
	camera.frame_world(Rect2i(0, -30, width, 405))
	player.fall_limit_y = 367
	player.footstep_pitch = 0.76 if _has_stairs() else (0.90 if place == Place.PORCH else 1.0)
	_move(Vector2(spawn, floor_at(spawn) - FEET))
	Sfx.music.zone(self, &"")
	if place == Place.FLOOR4:
		Sfx.music.speaker(&"university", player, Vector2(725, 247), 300.0)
	else:
		Sfx.music.remove_speaker(&"university", true)
	GameState.set_checkpoint(player.global_position)
	var ambience: StringName = &"fan" if place == Place.LAB else (&"porch" if place == Place.PORCH else &"hum")
	_ambient.stream = _clip(ambience)
	_ambient.play()
	_title.text = TITLES[place]
	_background.animate_porch = place == Place.PORCH
	_background.queue_redraw()
	_foreground.queue_redraw()
	_refresh_hud()


func _build_geometry(width: int) -> void:
	for node: Node in _geometry.get_children():
		_geometry.remove_child(node)
		node.queue_free()
	_panels.clear()
	_solid(Rect2(-27, -120, 27, 600))
	_solid(Rect2(width, -120, 27, 600))
	if _has_stairs():
		var ramp := CollisionPolygon2D.new()
		ramp.polygon = PackedVector2Array([Vector2(0, FLOOR), Vector2(ROUTE.STAIRS.x, FLOOR),
			Vector2(ROUTE.STAIRS.y, ROUTE.LANDING_Y), Vector2(width, ROUTE.LANDING_Y),
			Vector2(width, 480), Vector2(0, 480)])
		var body := StaticBody2D.new()
		body.collision_mask = 0
		body.add_child(ramp)
		_geometry.add_child(body)
	else:
		_solid(Rect2(0, FLOOR, width, 150))
	OBSTACLES.add_to(_geometry, ROUTE_OBSTACLES.get(place, []), floor_at)
	SIDE_ROUTE.add_walk_tokens(_geometry, WALK_TOKENS.get(place, []), _side_tokens, place, floor_at)
	if place == Place.EXAM_ROOM:
		_refresh_panels()
	elif place == Place.LAB:
		var trail: SIDE_ROUTE = SIDE_ROUTE.new()
		trail.style = SIDE_ROUTE.Style.LAB
		trail.section = place
		trail.collected = _side_tokens
		_geometry.add_child(trail)


func _solid(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	_place_body(body, rect, false)


func _place_body(body: PhysicsBody2D, rect: Rect2, one_way: bool) -> void:
	body.position = rect.position
	body.collision_mask = 0
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collider.position = rect.size * 0.5
	collider.shape = shape
	collider.one_way_collision = one_way
	body.add_child(collider)
	_geometry.add_child(body)


func _refresh_panels() -> void:
	for panel: AnimatableBody2D in _panels:
		_geometry.remove_child(panel)
		panel.queue_free()
	_panels.clear()
	for rect: Rect2 in exam.platforms():
		var panel := AnimatableBody2D.new()
		panel.sync_to_physics = false
		_place_body(panel, rect, true)
		_panels.append(panel)


func _has_stairs() -> bool:
	return place in [Place.FLOOR3, Place.FLOOR2, Place.LOBBY]


func floor_at(x: float) -> float:
	if not _has_stairs():
		return FLOOR
	return lerpf(FLOOR, ROUTE.LANDING_Y, clampf(inverse_lerp(ROUTE.STAIRS.x, ROUTE.STAIRS.y, x), 0, 1))


func _move(target: Vector2) -> void:
	player.position = target
	player.velocity = Vector2.ZERO
	player.knockback_timer = 0.0
	_foot = player.position + Vector2(0, FEET)
	camera.snap_to_player()


func _travel(next: Place, spawn: float, turn: float = 0.0) -> void:
	_switching = true
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	if turn != 0.0:
		player.facing = turn
		player.body.scale.x = turn
	_set_place(next, spawn)
	_switching = false


func _process(_delta: float) -> void:
	if not UiRouter.is_busy() and place in [Place.EXAM_ROOM, Place.LAB, Place.LOBBY]:
		_foreground.queue_redraw()


func _physics_process(delta: float) -> void:
	if _busy or _switching or UiRouter.is_busy():
		return
	clock += delta
	_foot = player.position + Vector2(0, FEET)
	if place == Place.EXAM_ROOM and not exam_passed:
		var cue: StringName = exam.step(delta, _foot)
		if cue != &"":
			_sound(cue)
		var panels: Array[Rect2] = exam.platforms()
		for index: int in _panels.size():
			_panels[index].position = panels[index].position
		if exam.hits(_foot):
			player.hit_by_enemy(exam.target if exam.phase == EXAM.Phase.DERIVATIVE else exam.wave().get_center().x)
	elif place in [Place.FLOOR3, Place.FLOOR2] and _foot.x < 34 and player.is_on_floor():
		_travel(Place.FLOOR2 if place == Place.FLOOR3 else Place.LOBBY, 848, -1.0)
	elif place == Place.LOBBY:
		_tick_gate(delta)
	elif place == Place.PORCH and not complete and _foot.x < PORCH_FINISH and player.is_on_floor():
		_finish()
	if place == Place.FLOOR4 and not _queue_seen and _near(EXAM_DOOR - 42, 78) and not _voice.playing:
		_sound(&"murmur")
	_sync_hud()


func gate_state(index: int) -> int:
	if index < gates_cleared or side_open:
		return 2
	if not manual_check:
		return 0
	var time: float = fposmod(gate_age - index * 1.8, GATE_CYCLE)
	return 2 if time >= 1.30 and time < 2.64 else (1 if time >= 0.76 and time < 1.30 else 0)


func _tick_gate(delta: float) -> void:
	if not _guard_checkpoint and player.position.x < 458:
		_guard_checkpoint = true
		GameState.set_checkpoint(Vector2(GUARD_X + 7, FLOOR - FEET))
		Sfx.play(&"checkpoint")
	if not manual_check and _foot.x < GUARD_X - 29:
		_move(Vector2(GUARD_X - 29, FLOOR - FEET))
		return
	if gates_cleared >= GATES.size() and not side_open and _foot.x < SIDE_GATE:
		_move(Vector2(SIDE_GATE, FLOOR - FEET))
	if not manual_check or gates_cleared >= GATES.size():
		return
	gate_age += delta
	var signal_state: int = gate_state(gates_cleared)
	if signal_state != _gate_signal:
		_gate_signal = signal_state
		if signal_state != 0:
			_sound(&"reader" if signal_state == 2 else &"chalk")
	if _foot.x < GATES[gates_cleared] - 3.0:
		if signal_state == 2:
			gates_cleared += 1
		else:
			guard_retries += 1
			_reset_gate()
			_move(Vector2(GUARD_X + 7, FLOOR - FEET))
			_say([["Охранник", "Стоп. Сначала дождитесь стрелки. Начнём от стойки."]])


func _reset_gate() -> void:
	gate_age = 0.0
	gates_cleared = 0
	_gate_signal = -1
	side_open = false


func _near(x: float, radius: float = 35.0) -> bool:
	return absf(_foot.x - x) < radius


func _action() -> String:
	match place:
		Place.FLOOR4:
			if _near(EXAM_DOOR) and not exam_passed: return "В аудиторию"
			if _near(LAB_DOOR): return "Г‑415Г"
			if _near(STAIRS_DOOR, 54): return "На лестницу"
		Place.EXAM_ROOM:
			if exam_passed and _near(EXAM.BOARD_X, 70): return "В коридор"
			if _near(65, 49): return "В коридор"
			if exam.can_interact(_foot):
				return ["Стереть", "Свести пределы", "Вставить точку"][exam.phase]
		Place.LAB:
			if _near(60, 48): return "В коридор"
			if _near(LAB_PC, 48): return "К монитору"
		Place.LOBBY:
			if not manual_check and _near(GUARD_X, 50): return "Показать пропуск"
			if gates_cleared == GATES.size() and not side_open and _near(SIDE_GATE, 38): return "Боковая калитка"
			if side_open and _near(81, 48): return "В тамбур"
		Place.VESTIBULE:
			if _near(133, 48): return "Открыть двери"
		Place.PORCH:
			if complete and ResourceLoader.exists(Levels.CHAPTER_FOUR): return "К вокзалу"
	return ""


func _sync_hud() -> void:
	var action := _action()
	var gate := gate_state(gates_cleared) if place == Place.LOBBY and gates_cleared < GATES.size() else -1
	var state := [place, action, exam_passed, exam.phase, exam.has_piece, manual_check,
		gates_cleared, side_open, gate, complete]
	if state != _hud_state:
		_refresh_hud()


func _refresh_hud() -> void:
	var action := _action()
	var gate := gate_state(gates_cleared) if place == Place.LOBBY and gates_cleared < GATES.size() else -1
	_hud_state = [place, action, exam_passed, exam.phase, exam.has_piece, manual_check,
		gates_cleared, side_open, gate, complete]
	match place:
		Place.FLOOR4:
			goal = "Выйти из Политеха" if exam_passed else "Найти аудиторию пересдачи"
		Place.LAB: goal = "Г‑415Г · у включённого монитора ждут Август и Антон"
		Place.EXAM_ROOM:
			match exam.phase:
				EXAM.Phase.DERIVATIVE: goal = "Производная · парта укроет от касательной"
				EXAM.Phase.LIMIT: goal = "Предел · поднимись по секциям, дождись паузы"
				EXAM.Phase.DISCONTINUITY:
					goal = "Разрыв · перепрыгни дыру и верни точку" if exam.has_piece else "Разрыв · подними выпавший кусок на левой секции"
				_: goal = "Зачтено · выход в коридор"
			_hud.set_boss_meter("Терпение", int(EXAM.Phase.PASSED) - int(exam.phase), 3)
		Place.FLOOR3, Place.FLOOR2: goal = "Выйти из Политеха · вниз по лестнице ←"
		Place.LOBBY:
			goal = "Выйти из Политеха · к стойке охраны ←"
			if manual_check and gates_cleared < GATES.size():
				goal = "Створка %d из %d · %s" % [gates_cleared + 1, GATES.size(),
					["стой ■", "готовься ••", "проходи ←"][gate_state(gates_cleared)]]
			elif side_open: goal = "Выйти через главные двери ←"
			elif manual_check: goal = "К боковой калитке ←"
		Place.VESTIBULE: goal = "Выйти через главные двери ←"
		Place.PORCH:
			goal = "До вокзала через Любинский проспект · маршрут в телефоне" if complete else "С крыльца к проспекту Мира ←"
	if place != Place.EXAM_ROOM:
		_hud.set_boss_meter("", 0, 3)
	_goal_line.text = goal
	if _act.text != action:
		_act.text = action
	_act.visible = not action.is_empty()


func interact() -> void:
	var action := _action()
	if _busy or _switching or UiRouter.is_busy() or action.is_empty():
		return
	match place:
		Place.FLOOR4:
			if action == "В аудиторию":
				GameState.set_checkpoint(Vector2(EXAM_DOOR - 31, FLOOR - FEET))
				if not _queue_seen:
					_queue_seen = true
					Sfx.play(&"checkpoint")
					await _say([["Гена", "Кто последний?"], ["Студент", "Ты. Мы завтра придём."],
						["Гена", "А завтра примут?"], ["Студент", "Мы со вчера так ходим."],
						["Из аудитории", "Следующий."]])
					return
				exam.reset()
				_sound(&"doors")
				await _travel(Place.EXAM_ROOM, 94, 1.0)
				await _say([[CAST.TEACHER, "Зачётку сюда. Начнём с производной."],
					["Гена", "Кажется, линия на доске только что шевельнулась."]])
			elif action == "Г‑415Г":
				_sound(&"doors")
				_travel(Place.LAB, 115, 1.0)
			elif exam_passed:
				_travel(Place.FLOOR3, 848, -1.0)
			else:
				_say([["Гена", "Сначала пересдача. А то завтра мы так же будем стоять."]])
		Place.EXAM_ROOM:
			if exam_passed or _near(65, 49):
				_travel(Place.FLOOR4, EXAM_DOOR - 30, -1.0)
			else:
				_advance_exam()
		Place.LAB:
			if _near(60, 48):
				_travel(Place.FLOOR4, LAB_DOOR - 28, -1.0)
			else:
				_visit_computer()
		Place.LOBBY:
			if not manual_check:
				_talk_to_guard()
			elif not side_open:
				side_open = true
				_sound(&"reader")
				_say([["Охранник", "Если ещё себя встретите, скажите, пусть второй раз карточку не прикладывает. У меня потом отчёт не сходится."]])
			else:
				_sound(&"doors")
				_travel(Place.VESTIBULE, 549, -1.0)
		Place.VESTIBULE:
			_sound(&"doors")
			_travel(Place.PORCH, 605, -1.0)
		Place.PORCH: GameState.change_level(Levels.CHAPTER_FOUR)


func _advance_exam() -> void:
	exam.advance()
	_refresh_panels()
	if exam.phase == EXAM.Phase.PASSED:
		exam_passed = true
		Sfx.play(&"ui_success")
		_say([[CAST.TEACHER, "Зачтено. Вот ваша зачётка."], [CAST.TEACHER, "Вот. Можете же."]])
		return
	_move(Vector2(96, FLOOR - FEET))
	var hint: String = "Слева и справа — один ответ. Дождитесь паузы между волнами." \
			if exam.phase == EXAM.Phase.LIMIT else "Предел есть, а точку забыли. Поставьте f(2) = 2."
	_say([[CAST.TEACHER, hint]])


func _life_lost() -> void:
	if place != Place.EXAM_ROOM or exam_passed or GameState.lives > 0:
		return
	GameState.reset_lives()
	_retry_exam.call_deferred()


func _retry_exam() -> void:
	exam_retries += 1
	exam.reset()
	_refresh_panels()
	_move(Vector2(96, FLOOR - FEET))
	GameState.set_checkpoint(player.global_position)
	_say([[CAST.TEACHER, "С чистой доски. За партой можно переждать первый залп."]])


func _talk_to_guard() -> void:
	_foot = player.position + Vector2(0, FEET)
	await _say([["Охранник", "По этому пропуску вы уже вышли."], ["Гена", "Когда?"],
		["Охранник", "Сейчас покажу."]])
	_foreground.cctv = true
	_foreground.queue_redraw()
	await _say([["Запись · " + CCTV_TIME, "Двойник проходит через двери. На лямке его рюкзака — светлые стежки."],
		["Гена", "Лямка зашита. И часы у вас показывают то же время."],
		["Охранник", "Включаю ручную проверку. Ждите стрелку у каждой створки."]])
	_foreground.cctv = false
	manual_check = true
	_reset_gate()
	_sound(&"reader")


func _visit_computer() -> void:
	if Progress.campus_editor_completed:
		if not await _say([["Август", "Пол на месте. Хочешь попробовать ещё раз?"]],
				"В редактор", "Не сейчас"):
			return
		_draft = null
	elif not _lab_seen:
		if not await _say([["Антон", "Пройди до двери."], ["Гена", "Тут пола нет."],
				["Август", "Вот. А у меня дома был."],
				["Антон", "В редакторе заполни семь выделенных клеток, а потом нажми «Плейтест»."]],
				"В редактор", "Не сейчас"):
			return
		_lab_seen = true
	GameState.chapter_handoff = {"path": Levels.CHAPTER_THREE, "place": Place.LAB,
		"position": player.position, "facing": player.facing, "pass": campus_pass, "exam_passed": exam_passed,
		"queue_seen": _queue_seen, "lab_seen": _lab_seen, "elapsed": GameState.level_time,
		"bonuses": GameState.bonuses.duplicate(), "lives": GameState.lives,
		"start_score": GameState.level_start_score, "score": GameState.score, "tokens": GameState.level_tokens,
		"collected_tokens": _side_tokens}
	_switching = true
	LevelEditorRuntime.open_campus(_draft if _draft != null else PUZZLE.draft())


func _freeze(active: bool) -> void:
	_busy = active
	for action: StringName in GameState.MOVE_ACTIONS:
		Input.action_release(action)
	player.velocity = Vector2.ZERO
	player.set_physics_process(not active)
	$TouchControls.visible = not active
	_buttons.visible = not active
	if not active:
		_sync_hud()


func _say(lines: Array, final_caption: String = "Готово", dismiss_caption: String = "") -> bool:
	_freeze(true)
	_dialogue = TALK.new()
	_dialogue.play(_layer, lines, CAST.PORTRAITS, final_caption, dismiss_caption)
	await _dialogue.closed
	var completed: bool = _dialogue.completed
	_dialogue = null
	_freeze(false)
	return completed


func _open_phone() -> void:
	if _busy or _switching or UiRouter.is_busy():
		return
	_freeze(true)
	_phone = Sheet.new()
	_phone.title = "Телефон · билет и маршрут"
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Электронный билет · Омск → Санкт-Петербург\nОтправление вечером. Билет на месте.\n"
	if complete:
		note.text += "\nПешком · схема маршрута\n●  Сейчас: ОмГТУ, проспект Мира\n│\n◆  Через Любинский проспект\n│\n■  Финиш: железнодорожный вокзал"
	else:
		note.text += "\nЦель: %s" % goal
	if exam_passed:
		note.text += "\nЗачётка: матан — зачтено."
	_phone.body.add_child(note)
	_phone.closed.connect(_close_phone)
	_phone.open(_layer)


func _close_phone() -> void:
	_phone = null
	_freeze(false)


func _finish() -> void:
	complete = true
	GameState.finish_level(level_path)
	GameState.enter_untimed_play()
	Sfx.play(&"finish")
	await _say([["Телефон", "Маршрут готов: до вокзала через Любинский проспект."],
		["Гена", "Ещё успею. Пошли."]])
	if ResourceLoader.exists(Levels.CHAPTER_FOUR):
		GameState.change_level(Levels.CHAPTER_FOUR)
