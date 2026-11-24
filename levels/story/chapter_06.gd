extends "res://levels/template/level.gd"

const OBSTACLES = preload("res://levels/story/story_obstacles.gd")
const PREVIOUS = preload("res://levels/story/chapter_05.gd")
const ART = preload("res://levels/story/gambler_art.gd")
const TALK = preload("res://levels/story/chapter_dialogue.gd")
const DUEL = preload("res://levels/story/hockey_duel.gd")
const AUDIO = preload("res://levels/story/chapter_audio.gd")
const THEME: Theme = preload("res://ui/theme/game_theme.tres")
const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const TICKET_ID := "double_petersburg_ticket"
const SELECT := "res://ui/menus/level_select.tscn"
const FLOOR := 296.0
const FEET := 12.2
# Keep the exact chapter-5 foyer and its viewpoint as the entrance.
const ARENA_FRONT := PREVIOUS.ARENA_FRONT
const ARENA_DOOR := PREVIOUS.ARENA_DOOR
const ARENA_ENTRANCE := PREVIOUS.ARENA_ENTRANCE
enum Place { FOYER, STANDS, ICE, EXIT, FLIGHT, METRO, PASSAGE, PLATFORM, TRAIN, BUS }

const ROUTE_OBSTACLES: Dictionary = {
	Place.FOYER: [OBSTACLES.Kind.MAINTENANCE, 326, 401],
	Place.STANDS: [OBSTACLES.Kind.MAINTENANCE, 153, 226, 324, 400, 478, 556, 637, 714],
	Place.EXIT: [OBSTACLES.Kind.SNOW, 965],
	Place.METRO: [OBSTACLES.Kind.SNOW, 279, 393, 538, 622, 748],
	Place.PASSAGE: [OBSTACLES.Kind.MAINTENANCE, 128, 197, 266, 335, 404, 460, 547, 619, 690, 761, 838],
	Place.PLATFORM: [OBSTACLES.Kind.MAINTENANCE, 124, 194, 263, 342, 402, 540, 590],
}

const WIDTHS: Array[int] = [640, 980, 640, 1320, 2200, 960, 960, 640, 640, 640]
const TITLES: Array[String] = ["G-Drive Арена · зрительский вход", "G-Drive Арена · разминка «Авангарда»",
	"Три шайбы", "G-Drive Арена · площадь", "Левый берег → Иртыш → библиотека Пушкина",
	"Красный Путь · вход у библиотеки Пушкина", "Подземный переход · улица Фрунзе",
	"Библиотека имени Пушкина", "", "Омск — Омск"]
const PLATFORM_BENCH := Vector2(168, 272)
const PLATFORM_MARK := Vector2(245, 155)
const PLATFORM_DOOR := 469.0
const BIRD_STEP := Vector2(438, 282)
const STAIR_START := 500.0
const STAIR_END := 800.0

var place: Place = Place.FOYER
var clock := 0.0
var complete := false
var captain_seen := false
var coach_spoken := false
var puck_flew := false
var puck_picked := false
var puck_flight := 0.0
var ticket_visible := false
var ticket_received := false
var bird_visible := false
var bird_offered := false
var returned := false
var bus_open := false
var train_open := false
var train_offset := 680.0
var flight_progress := 0.0
var ride_progress := 0.0
var score := 0
var duel: DUEL
var _geometry: Node2D
var _scenery: ART
var _actors: ART
var _layer: CanvasLayer
var _title: Label
var _hint: Label
var _status: Label
var _act: GameButton
var _bank: GameButton
var _retry: GameButton
var _drop: GameButton
var _buttons: HFlowContainer
var _dialogue: TALK
var _voice: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _busy := false
var _cue := ""
var _cue_time := 0.0
var _cache: Dictionary = {}
var _ticket_panel: PanelContainer
var _lane_pressed := false


func _ready() -> void:
	ground.set_cell(Vector2i(0, 19), 0, Vector2i(1, 1))
	ground.collision_enabled = false
	ground.hide()
	super()
	$Background.hide()
	_hud.set_timer_allowed(false)
	_geometry = Node2D.new()
	add_child(_geometry)
	_scenery = ART.new()
	_scenery.chapter = self
	_scenery.z_index = -2
	add_child(_scenery)
	_actors = ART.new()
	_actors.chapter = self
	_actors.actors = true
	_actors.z_index = 1
	add_child(_actors)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	_voice.volume_db = -14
	add_child(_voice)
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = &"SFX"
	_ambient.volume_db = -25
	add_child(_ambient)
	duel = DUEL.new()
	duel.goal_scored.connect(_goal)
	duel.failed.connect(_failure)
	duel.sound.connect(_sound)
	_build_ui()
	var payload := GameState.take_chapter_handoff(Levels.CHAPTER_SIX)
	if payload.get("arena_exit", false):
		ticket_received = true
		_set_place(Place.STANDS, 860, -1)
		return
	if payload.has("ice_phase"):
		score = int(payload["ice_score"])
		_set_place(Place.ICE, 175)
		duel.reset(int(payload["ice_phase"]), bool(payload["ice_training"]))
		coach_spoken = true
		captain_seen = true
		puck_flew = true
		puck_picked = true
		return
	var entrance: Vector2 = payload.get("position", Vector2(320, FLOOR - FEET))
	_set_place(Place.FOYER, entrance.x, float(payload.get("facing", 1.0)))
	get_viewport().size_changed.connect(_redraw)


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_title = _label(16)
	_hint = _label(11)
	_status = _label(10)
	_status.add_theme_color_override(&"font_color", Color("ffdfa0"))
	_buttons = HFlowContainer.new()
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_layer.add_child(_buttons)
	_act = _button("", KEY_E, interact)
	_bank = _button("Прицел", KEY_Q, duel.change_aim)
	_retry = _button("Повтор", KEY_R, func() -> void: duel.retry("Повтор текущей шайбы"))
	_drop = _button("Отпустить", KEY_X, duel.release)
	$TouchControls.bind_story_actions(_buttons, _act, [_bank, _retry, _drop])
	SafeArea.watch(self, _fit_labels)


func _button(caption: String, code: Key, callback: Callable) -> GameButton:
	var button := GameButton.new()
	button.theme = THEME
	button.text = caption
	button.variant = GameButton.Variant.SECONDARY
	button.size_preset = GameButton.Size.SMALL
	button.focus_mode = Control.FOCUS_NONE
	var key := InputEventKey.new()
	key.physical_keycode = code
	button.shortcut = Shortcut.new()
	button.shortcut.events = [key]
	button.pressed.connect(callback)
	_buttons.add_child(button)
	return button


func _label(size: int) -> Label:
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_outline_color", Color("25313e"))
	label.add_theme_constant_override(&"outline_size", 5)
	_layer.add_child(label)
	return label


func _fit_labels() -> void:
	var inset := SafeArea.viewport_insets(get_viewport())
	var labels: Array[Label] = [_title, _hint, _status]
	for i: int in labels.size():
		labels[i].offset_left = inset.x + 20
		labels[i].offset_right = -inset.z - 20
		labels[i].offset_top = inset.y + [40, 62, 90][i]
		labels[i].offset_bottom = labels[i].offset_top + (27 if i == 1 else 22)


func floor_y(x: float) -> float:
	if place == Place.STANDS:
		return 174 + clampf((x - 200) / 490, 0, 1) * 122
	if place == Place.METRO:
		return FLOOR + clampf((x - STAIR_START) / (STAIR_END - STAIR_START), 0, 1) * 126
	return FLOOR


func _set_place(next: Place, spawn: float, facing: float = 1.0) -> void:
	place = next
	clock = 0
	for child: Node in _geometry.get_children():
		_geometry.remove_child(child)
		child.queue_free()
	var width: int = WIDTHS[place]
	if place in [Place.STANDS, Place.METRO]:
		var polygon := PackedVector2Array()
		for x: int in range(0, width + 1, 10):
			polygon.append(Vector2(x, floor_y(x)))
		polygon.append(Vector2(width, 650))
		polygon.append(Vector2(0, 650))
		var body := StaticBody2D.new()
		var shape := CollisionPolygon2D.new()
		shape.polygon = polygon
		body.add_child(shape)
		_geometry.add_child(body)
	else:
		_solid(Rect2(0, FLOOR, width, 180))
	_solid(Rect2(-24, -100, 24, 750))
	_solid(Rect2(width, -100, 24, 750))
	OBSTACLES.add_to(_geometry, ROUTE_OBSTACLES.get(place, []), floor_y)
	player.position = Vector2(spawn, floor_y(spawn) - FEET)
	player.velocity = Vector2.ZERO
	player.knockback_timer = 0
	player.facing = facing
	player.body.scale.x = facing
	player.fall_limit_y = 640
	player.footstep_sound = &"snow_step" if place in [Place.EXIT, Place.METRO] else &"step"
	player.start_position = player.position
	GameState.set_checkpoint(player.position)
	player.visible = place not in [Place.FLIGHT, Place.TRAIN, Place.BUS]
	player.set_physics_process(not _busy and place != Place.ICE and not complete)
	camera.frame_world(Rect2i(0, 0, width, 490 if place == Place.METRO else 360))
	camera.snap_to_player()
	_ambient.stop()
	if place in [Place.FOYER, Place.STANDS, Place.ICE]:
		_ambient.stream = preload("res://assets/sounds/sfx/arena_chant.wav")
		if not _ambient.finished.is_connected(_ambient.play):
			_ambient.finished.connect(_ambient.play)
		_ambient.play()
	_redraw()


func _solid(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.position = rect.get_center()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collider.shape = shape
	body.add_child(collider)
	_geometry.add_child(body)


func _redraw() -> void:
	_scenery.queue_redraw()
	_actors.queue_redraw()


func restart_checkpoint() -> Dictionary:
	if ticket_received and place in [Place.ICE, Place.STANDS, Place.FOYER, Place.EXIT]:
		return {"arena_exit": true}
	if place != Place.ICE:
		return {}
	return {"ice_phase": clampi(score + 1, 1, 3), "ice_score": score, "ice_training": duel.practice}


func _physics_process(delta: float) -> void:
	if UiRouter.is_busy():
		return
	clock += delta
	_cue_time = maxf(0, _cue_time - delta)
	if not _busy and not complete:
		match place:
			Place.STANDS:
				if player.position.x > 655 and not coach_spoken:
					coach_spoken = true
					_coach_dialogue()
				if player.position.x > 727 and not captain_seen:
					captain_seen = true
					_cue = "№ 44. Под зажимом планшетки — тот самый сгиб."
					_cue_time = 5.0
				if not ticket_received and player.position.x > 750 and not puck_flew:
					puck_flew = true
					puck_flight = 0
				if puck_flew:
					puck_flight = minf(1, puck_flight + delta * 1.4)
			Place.ICE:
				var lane_down: bool = Input.is_action_pressed(&"jump") or Input.is_action_pressed(&"touch_jump")
				var axis_x: float = Input.get_axis("move_left", "move_right")
				var axis_y: float = Input.get_axis("ui_up", "ui_down")
				duel.step(delta, axis_x, lane_down and not _lane_pressed, axis_y)
				_lane_pressed = lane_down
				player.position = duel.skater - Vector2(0, FEET)
				player.velocity = Vector2(duel.speed, duel.speed_y)
				player.facing = duel.skater_facing
				player.body.scale.x = duel.skater_facing
				player._animate(delta, 0)
			Place.EXIT:
				if not bird_offered and player.position.x < ARENA_DOOR - 70:
					_bird_offer()
			Place.METRO:
				if not returned and player.position.x > STAIR_END + 10:
					_set_place(Place.PASSAGE, 78)
			Place.PASSAGE:
				if player.position.x > 900:
					_enter_platform()
			Place.PLATFORM:
				train_offset = move_toward(train_offset, 0, 230 * delta)
				train_open = is_zero_approx(train_offset)
	_redraw()
	_refresh_ui()


func _action() -> String:
	var x := player.position.x
	match place:
		Place.FOYER: return "На трибуну" if x > 485 else ""
		Place.STANDS:
			if puck_flew and puck_flight >= 1 and not puck_picked and absf(x - 805) < 48: return "Подобрать шайбу"
			if puck_picked and absf(x - 860) < 62: return "Спросить про билет"
		Place.ICE:
			if duel.practice and duel.trial_slid and duel.trial_braked and duel.trial_picked and duel.trial_shot: return "Начать поединок"
			if duel.can_pick(): return "Подобрать шайбу"
			if duel.held: return "Бросок"
		Place.EXIT:
			if bird_offered and absf(x - 902) < 70: return "Лететь с Птицей"
		Place.METRO:
			if returned and bus_open and absf(x - 210) < 46: return "Сесть в автобус"
		Place.PLATFORM:
			if returned and x < 91: return "Подняться на улицу"
			if not returned and train_open and absf(x - PLATFORM_DOOR) < 45: return "Сесть в поезд"
		Place.BUS: return "К выбору глав"
	return ""


func interact() -> void:
	if _busy:
		return
	var action := _action()
	match action:
		"На трибуну": _set_place(Place.STANDS, 105)
		"Подобрать шайбу":
			if place == Place.ICE: duel.pick()
			else: puck_picked = true
		"Спросить про билет": _challenge()
		"Начать поединок": duel.reset(1)
		"Бросок": duel.shoot()
		"Лететь с Птицей": _fly()
		"Сесть в поезд": _ride()
		"Подняться на улицу": _return_surface()
		"Сесть в автобус": _board_bus()
		"К выбору глав": GameState.go_to_scene(SELECT)


func _freeze(active: bool) -> void:
	_busy = active
	for action: StringName in GameState.MOVE_ACTIONS + [&"ui_up", &"ui_down"]:
		Input.action_release(action)
	player.velocity = Vector2.ZERO
	player.set_physics_process(not active and not complete and place != Place.ICE)
	$TouchControls.visible = not active and not complete
	_buttons.visible = not active


func _say(lines: Array, caption: String = "Готово") -> void:
	_freeze(true)
	_dialogue = TALK.new()
	_dialogue.play(_layer, lines, {}, caption)
	await _dialogue.closed
	_dialogue = null
	_freeze(false)


func _sound(kind: StringName) -> void:
	var cue := kind
	if kind in [&"shot", &"board"]:
		cue = &"tin"
	elif kind == &"pickup":
		cue = &"reader"
	if not _cache.has(cue):
		_cache[cue] = AUDIO.clip(cue)
	_voice.stream = _cache[cue]
	_voice.play()


func _coach_dialogue() -> void:
	_sound(&"whistle")
	await _say([
		["Ги Буше", "Quick passes! Keep moving!\nБыстрые передачи! Не стойте на месте!"],
		["Гена", "Извините, а где Дамир Шарипзянов?"],
		["Ги Буше", "Sorry, I don’t speak Russian.\nИзвините, я не говорю по-русски."],
		["Ги Буше", "Next group! To the net!\nСледующее звено! К воротам!"],
	], "Найти № 44")
	_sound(&"whistle")


func _challenge() -> void:
	_sound(&"whistle")
	await _say([
		["Гена", "Дамир, шайба ваша. А билет на планшетке можно посмотреть?"],
		["Дамир", "На удачу взял. Выходи на лёд. Три забьёшь — забирай."],
		["Гена", "У меня поезд."], ["Дамир", "Тогда я первый бросаю."],
	], "На лёд")
	_set_place(Place.ICE, 175)
	duel.reset(1, true)


func _failure(reason: String) -> void:
	for action: StringName in GameState.MOVE_ACTIONS + [&"ui_up", &"ui_down"]:
		Input.action_release(action)
	_lane_pressed = false
	$TouchControls.stick.reset()
	_cue = reason
	_cue_time = 4


func _goal(phase: int) -> void:
	if duel.practice:
		duel.active = true
		duel.owner = "loose"
		duel.puck = Vector2(225, 278)
		duel.puck_velocity = Vector2.ZERO
		_cue = "Получилось. Теперь можно начать поединок"
		_cue_time = 6
		return
	score = phase
	_sound(&"pickup")
	if phase < 3:
		_cue = "Гол! Следующая шайба"
		_cue_time = 2.5
		_freeze(true)
		await get_tree().create_timer(1.0, false).timeout
		duel.reset(phase + 1)
		_freeze(false)
	else:
		_award_ticket()


func _award_ticket() -> void:
	if ticket_received:
		return
	score = 0
	ticket_received = true
	ticket_visible = true
	Progress.grant_story_item(TICKET_ID, {"destination": "Санкт-Петербург", "carriage": "07", "seat": "36", "fold": "double"})
	_ticket_closeup()
	await _say([["Дамир", "Три. Я считал."], ["Гена", "Санкт-Петербург. Вагон 07, место 36. И сгиб тот же."]], "Убрать билет")
	ticket_visible = false
	_ticket_panel.queue_free()
	_set_place(Place.STANDS, 860, -1)
	# Returning through the stands and foyer is player controlled.
	_cue = "Билет во внутреннем кармане · назад к зрительскому входу ←"
	_cue_time = 9


func _ticket_closeup() -> void:
	_ticket_panel = PanelContainer.new()
	_ticket_panel.set_anchors_preset(Control.PRESET_CENTER)
	_ticket_panel.offset_left = -190
	_ticket_panel.offset_right = 190
	_ticket_panel.offset_top = -71
	_ticket_panel.offset_bottom = 5
	var style := StyleBoxFlat.new()
	style.bg_color = Color("e9dfc1")
	style.border_color = Color("9a8b76")
	style.set_border_width_all(2)
	style.content_margin_left = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_ticket_panel.add_theme_stylebox_override(&"panel", style)
	_layer.add_child(_ticket_panel)
	var label := Label.new()
	label.text = "Санкт-Петербург\nВАГОН 07    МЕСТО 36"
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", 17)
	label.add_theme_color_override(&"font_color", Color("393a3b"))
	_ticket_panel.add_child(label)
	var fold := ColorRect.new()
	fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fold.color = Color(0.37, 0.29, 0.20, 0.22)
	fold.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	fold.anchor_left = 0.55
	fold.anchor_right = 0.55
	fold.offset_left = -1
	fold.offset_right = 1
	fold.offset_top = -36
	fold.offset_bottom = 32
	label.add_child(fold)


func _bird_offer() -> void:
	bird_offered = true
	bird_visible = true
	_sound(&"doors")
	await _say([
		["Омская Птица", "Ты же на вокзал? Давай подброшу до метро. Самый быстрый транспорт в городе."],
		["Гена", "У нас же одна станция."], ["Омская Птица", "Ну. Останавливаться негде."],
	], "Подойти к Птице")


func _fly() -> void:
	_freeze(true)
	_set_place(Place.FLIGHT, 180)
	flight_progress = 0
	var tween := create_tween()
	tween.tween_property(self, "flight_progress", 1.0, 7.5).set_trans(Tween.TRANS_SINE)
	# Camera follows the carried hero, not a newly granted wing bonus.
	tween.parallel().tween_property(player, "position:x", 2000.0, 7.5).set_trans(Tween.TRANS_SINE)
	await tween.finished
	_set_place(Place.METRO, 365)
	_freeze(false)


func _enter_platform() -> void:
	_set_place(Place.PLATFORM, 85)
	train_offset = 680
	train_open = false


func _ride() -> void:
	_freeze(true)
	train_open = false
	_sound(&"doors")
	await get_tree().create_timer(0.5, false).timeout
	_set_place(Place.TRAIN, 320)
	ride_progress = 0
	_ambient.stream = AUDIO.clip(&"porch")
	_ambient.play()
	var tween := create_tween()
	tween.tween_property(self, "ride_progress", 0.25, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "ride_progress", 0.8, 3.0)
	tween.tween_property(self, "ride_progress", 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	_sound(&"brake")
	returned = true
	_set_place(Place.PLATFORM, PLATFORM_DOOR, -1)
	train_offset = 0
	train_open = true
	_cue = "Конечная. Просьба освободить вагоны"
	_cue_time = 8
	# The identical platform, bench, sign and chipped tile are visible before any dialogue.
	_freeze(false)
	_announcement()


func _announcement() -> void:
	var path := "res://assets/sounds/sfx/metro_terminal.wav"
	if ResourceLoader.exists(path):
		_voice.stream = load(path)
		_voice.play()


func _return_surface() -> void:
	_set_place(Place.METRO, 478, -1)
	await _say([["Гена", "Я на той же станции вышел."], ["Омская Птица", "Зато быстро."]], "К выходу")
	bus_open = true
	_sound(&"doors")
	await _say([["Галина Петровна", "Молодой человек, вы едете?"]], "Подойти к автобусу")


func _board_bus() -> void:
	if complete:
		return
	complete = true
	GameState.finish_level(level_path)
	GameState.enter_untimed_play()
	SaveStore.data["story_checkpoint"] = {"chapter": 6, "scene": "omsk_omsk_bus", "boarded": true}
	SaveStore.save()
	var following := Levels.next_main(level_path)
	if not following.is_empty():
		GameState.chapter_handoff = {"path": following, "boarded": true, "bus": "Омск — Омск"}
		GameState.change_level(following)
	else:
		_set_place(Place.BUS, 320)
		_freeze(false)


func _refresh_ui() -> void:
	# These backward crossings remain explicit movement, with no automatic exit after the ticket.
	if not _busy and ticket_received:
		if place == Place.STANDS and player.position.x < 140:
			_set_place(Place.FOYER, 510, -1)
		elif place == Place.FOYER and player.position.x < 285:
			_set_place(Place.EXIT, ARENA_DOOR, -1)
	_title.text = TITLES[place]
	var hint := ""
	match place:
		Place.FOYER: hint = "← Выйти на площадь" if ticket_received else "Глава 6 · Игрок  /  К проходу на трибуну →"
		Place.STANDS: hint = "← Через трибуну к выходу" if ticket_received else ("Шайба у борта →" if puck_flew else "Спустись по проходу к борту →")
		Place.ICE:
			if duel.practice:
				hint = "Разминка · разгон, торможение, подбор и бросок · Q — прицел"
			else:
				hint = ["", "1 / 3 · Уйди с линии броска Дамира и забей в открытые ворота",
					"2 / 3 · Ворота и Дамир двигаются — выбери открытый угол",
					"3 / 3 · Дамир закрыл прямой путь — пусти шайбу в борт и обойди его"][duel.phase]
		Place.EXIT: hint = "← Самый быстрый транспорт города"
		Place.FLIGHT: hint = "Птица несёт Гену на крыльях через Иртыш"
		Place.METRO: hint = "← К автобусу «Омск — Омск»" if returned else "К лестнице под арочным навесом →"
		Place.PASSAGE: hint = "Через переход к платформе →"
		Place.PLATFORM: hint = "← К выходу" if returned else "Лавочка · сколотая плитка · поезд у платформы →"
		Place.TRAIN: hint = ""
		Place.BUS: hint = "Глава 6 пройдена · посадка сохранена"
	_hint.text = hint
	_status.text = _cue if _cue_time > 0 else ("Билет Двойника · Санкт-Петербург · 07 / 36" if ticket_received else "")
	if place == Place.ICE and duel.practice:
		_status.text = "Разгон %s · торможение %s · подбор %s · бросок %s" % ["+" if duel.trial_slid else "…",
			"+" if duel.trial_braked else "…",
			"+" if duel.trial_picked else "…", "+" if duel.trial_shot else "…"]
	_act.text = _action()
	_act.visible = not _busy and not _act.text.is_empty()
	_bank.visible = not _busy and place == Place.ICE and duel.held
	_drop.visible = _bank.visible
	_retry.visible = not _busy and place == Place.ICE
