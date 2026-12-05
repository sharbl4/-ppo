extends "res://levels/template/level.gd"

const ROUTE_BACKGROUND := "res://assets/sprites/performance/chapter_06-05.png"
const OBSTACLES = preload("res://levels/story/story_obstacles.gd")
const SIDE_ROUTE = preload("res://levels/story/story_side_route.gd")
const PREVIOUS = preload("res://levels/story/chapter_05.gd")
const ART = preload("res://levels/story/gambler_art.gd")
const TALK = preload("res://levels/story/chapter_dialogue.gd")
const DUEL = preload("res://levels/story/hockey_duel.gd")
const CUES = preload("res://levels/story/story_cues.gd")
const THEME: Theme = preload("res://ui/theme/game_theme.tres")
const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
# The train photograph is framed to match the supplied «Омск — Омск» meme.
const OMSK_MEME: Texture2D = preload("res://assets/sprites/epilogue/omsk-omsk.jpg")
const INTERLUDE_HOLD := 5.0
const INTERLUDE_FADE := 0.55
const TICKET_ID := "double_petersburg_ticket"
const MENU := "res://ui/menus/main_menu.tscn"
const FLOOR := 296.0
const FEET := 12.2
# Keep the exact chapter-5 foyer and its viewpoint as the entrance.
const ARENA_FRONT := PREVIOUS.ARENA_FRONT
const ARENA_DOOR := PREVIOUS.ARENA_DOOR
const ARENA_ENTRANCE := PREVIOUS.ARENA_ENTRANCE
enum Place { FOYER, STANDS, ICE, EXIT, FLIGHT, METRO, PASSAGE, PLATFORM, TRAIN, BUS, HOME }

const ROUTE_OBSTACLES: Dictionary = {
	Place.EXIT: [OBSTACLES.Kind.SNOW, 965],
}

const WALK_TOKENS: Dictionary = {
	Place.STANDS: [Vector2(332, 17), Vector2(546, 17), Vector2(848, 17)],
	Place.EXIT: [Vector2(581, 17), Vector2(747, 17), Vector2(978, 37), Vector2(1184, 17)],
	Place.METRO: [Vector2(316, 17), Vector2(463, 17), Vector2(666, 17)],
	Place.PASSAGE: [Vector2(207, 17), Vector2(381, 30), Vector2(567, 17), Vector2(767, 17)],
	Place.PLATFORM: [Vector2(221, 17), Vector2(349, 17)],
}

const WIDTHS: Array[int] = [640, 980, 640, 1320, 2200, 960, 960, 640, 640, 640, 640]
const TITLES: Array[String] = ["G-Drive Арена · зрительский вход", "G-Drive Арена · разминка «Авангарда»",
	"Три шайбы", "G-Drive Арена · площадь", "Левый берег → Иртыш → библиотека Пушкина",
	"Красный Путь · вход у библиотеки Пушкина", "Подземный переход · улица Фрунзе",
	"Библиотека имени Пушкина", "", "Записки из Мёртвого дома", "Записки из живого дома"]
const FARE_TOKEN_X := [127.0, 257.0, 439.0]
const FARE_TARGET_X := [443.0, 495.0, 552.0]
const BUS_RAIL_X := 289.0
const BUS_BRAKE_RETRY := "Не удержался · −1 жизнь. Возьми жетон и держись за поручень"
const BUS_PICKUP_HINT := "Подбери жетон в салоне"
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
var score := 0:
	set(value):
		if score == value:
			return
		score = value
		if is_instance_valid(_scoreboard):
			_scoreboard.queue_redraw()
var duel: DUEL
var fare_paid := 0
var fare_started := false
var fare_token_held := false
var rail_held := false
var brake_age := -1.0
var door_age := -1.0
var _painted_bus_state: Array = []
var reflection_ride := false
var fare_pass_progress := -1.0
var fare_pass_origin := 0.0
var _geometry: Node2D
var _side_tokens: Dictionary = {}
var _scenery: ART
var _actors: ART
var _scoreboard: ART
var _painted_stands_puck := -1.0
var _warmup: ART
var _warmup_frame := -1
var _layer: CanvasLayer
var _title: Label
var _hint: Label
var _status: Label
var _act: GameButton
var _buttons: HFlowContainer
var _dialogue: TALK
var _voice: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _busy := false
var _cue := ""
var _cue_time := 0.0
var _ticket_panel: PanelContainer
var _lane_pressed := false


signal action_changed
signal objective_changed

var _ui_action := ""
var _ui_state: Array = []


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
	_scoreboard = ART.new()
	_scoreboard.chapter = self
	_scoreboard.score_overlay = true
	_scoreboard.z_index = 1
	add_child(_scoreboard)
	_actors = ART.new()
	_actors.chapter = self
	_actors.actors = true
	_actors.z_index = 1
	add_child(_actors)
	_warmup = ART.new()
	_warmup.chapter = self
	_warmup.actors = true
	_warmup.warmup_overlay = true
	add_child(_warmup)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	_voice.volume_db = -14
	add_child(_voice)
	_voice.finished.connect(Sfx.music.duck.bind(&"metro_announcement", 0.0))
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = &"SFX"
	_ambient.volume_db = -25
	add_child(_ambient)
	duel = DUEL.new()
	duel.goal_scored.connect(_goal)
	duel.failed.connect(_failure)
	duel.sound.connect(_sound)
	_build_ui()
	action_changed.connect(_refresh_ui)
	objective_changed.connect(_refresh_ui)
	var payload := GameState.take_chapter_handoff(Levels.CHAPTER_SIX)
	if payload.has("fare_paid"):
		ticket_received = true
		fare_paid = clampi(int(payload["fare_paid"]), 0, 3)
		fare_started = true
		_set_place(Place.HOME if payload.get("at_home", false) else Place.BUS, 73)
		return
	if payload.get("arena_exit", false):
		ticket_received = true
		coach_spoken = true
		captain_seen = true
		puck_flew = true
		puck_picked = true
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
		_refresh_ui()
		return
	var entrance: Vector2 = payload.get("position", Vector2(320, FLOOR - FEET))
	_set_place(Place.FOYER, entrance.x, float(payload.get("facing", 1.0)))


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
	$TouchControls.bind_story_actions(_buttons, _act)
	SafeArea.watch(self, _fit_labels)
	if OS.has_feature("aurora") and DisplayServer.get_name() != "headless":
		_cache_bus_hint_glyphs()


func _cache_bus_hint_glyphs() -> void:
	# Bake these glyphs during scene load. The first drawing of the retry
	# message otherwise creates the glyph textures in the frame that loses a life.
	var canvas := RenderingServer.canvas_item_create()
	var captions := {_status: BUS_BRAKE_RETRY, _hint: "Оплата 1/3 · " + BUS_PICKUP_HINT}
	for label: Label in captions:
		var font_size := label.get_theme_font_size(&"font_size")
		var outline := label.get_theme_constant(&"outline_size")
		var caption: String = captions[label]
		FONT.draw_string_outline(canvas, Vector2.ZERO, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline)
		FONT.draw_string(canvas, Vector2.ZERO, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	RenderingServer.free_rid(canvas)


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
	UiRouter._probe_transition("ch6_place_start", scene_file_path)
	var prepared: Texture2D
	var route_entry := place == Place.FLIGHT and next == Place.METRO
	if route_entry:
		prepared = UiRouter.take_stage(self, ROUTE_BACKGROUND) as Texture2D
	elif next != Place.FLIGHT:
		UiRouter.clear_stage()
	_scenery.route_background = prepared
	_scenery.route_background_path = ROUTE_BACKGROUND if route_entry \
		and OS.get_environment("OMSK_ROUTE_PREFETCH") != "off" else ""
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
	SIDE_ROUTE.add_walk_tokens(_geometry, WALK_TOKENS.get(place, []), _side_tokens, place, floor_y)
	player.position = Vector2(spawn, floor_y(spawn) - FEET)
	player.velocity = Vector2.ZERO
	player.knockback_timer = 0
	player.facing = facing
	player.body.scale.x = facing
	player.fall_limit_y = 640
	player.footstep_sound = &"snow_step" if place in [Place.EXIT, Place.METRO] else &"step"
	player.start_position = player.position
	GameState.set_checkpoint(player.position)
	player.visible = place not in [Place.FLIGHT, Place.TRAIN]
	player.z_index = _actors.z_index + 1 if place == Place.HOME else 0
	player.set_physics_process(not _busy and place != Place.ICE and not complete)
	camera.frame_world(Rect2i(0, 0, width, 490 if place == Place.METRO else 360))
	UiRouter._probe_transition("ch6_geometry_end", scene_file_path)
	camera.snap_to_player()
	UiRouter._probe_transition("ch6_camera_end", scene_file_path)
	_update_music()
	_ambient.stop()
	if place in [Place.FOYER, Place.STANDS, Place.ICE]:
		_ambient.stream = preload("res://assets/sounds/sfx/arena_chant.wav")
		if not _ambient.finished.is_connected(_ambient.play):
			_ambient.finished.connect(_ambient.play)
		_ambient.play()
	_scenery.refresh_background()
	_scoreboard.queue_redraw()
	_painted_stands_puck = -1.0
	_actors.queue_redraw()
	_warmup_frame = -1
	_warmup.queue_redraw()
	_refresh_ui()
	UiRouter._probe_transition("ch6_place_end", scene_file_path)


func _update_music() -> void:
	match place:
		Place.FOYER, Place.STANDS, Place.ICE:
			var speaker_x := 320.0 if place == Place.FOYER else float(WIDTHS[place]) / 2.0
			Sfx.music.zone(self, &"arena_warmup", player, Vector2(speaker_x, FLOOR - 45), 1500.0)
			Sfx.music.prepare(&"goal")
		Place.FLIGHT, Place.METRO, Place.PASSAGE:
			Sfx.music.zone(self, &"")
		Place.PLATFORM:
			Sfx.music.cancel_cue()
			Sfx.music.zone(self, &"metro_platform")
		Place.BUS:
			Sfx.music.zone(self, &"final_bus")
		Place.HOME:
			Sfx.music.zone(self, &"finale")
		_:
			Sfx.music.cancel_cue()
			Sfx.music.zone(self, &"")
			if place == Place.EXIT:
				Sfx.music.prepare(&"flight")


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
	if place == Place.TRAIN and Settings.background_animations:
		_scenery.queue_redraw()
	if place in [Place.ICE, Place.FLIGHT, Place.PLATFORM, Place.HOME] \
			or (Settings.background_animations and place in [Place.EXIT, Place.METRO]):
		_actors.queue_redraw()
	if place == Place.STANDS:
		var shown_puck := puck_flight if puck_flew and not puck_picked else -1.0
		if shown_puck != _painted_stands_puck:
			_painted_stands_puck = shown_puck
			_actors.queue_redraw()
	if place == Place.BUS:
		var hand := Vector2.ZERO
		if fare_paid == 0 and rail_held and absf(player.position.x - 289.0) < 42.0:
			hand = player.position if Settings.background_animations else player.position.round()
		var door_panel := roundi(30.0 - 24.0 * clampf(1.0 - door_age / 4.0, 0.0, 1.0)) if door_age >= 0 else -1
		var reflection_sway := sin(clock * 4.0) * 2.0 if reflection_ride else 0.0
		if not Settings.background_animations:
			reflection_sway = roundf(reflection_sway)
		var state := [fare_started, fare_paid, fare_token_held, fare_pass_progress,
			door_panel, reflection_ride, reflection_sway, hand]
		if state != _painted_bus_state:
			_painted_bus_state = state
			_actors.queue_redraw()
	if place == Place.STANDS or (place == Place.ICE and Settings.background_animations):
		var rate: float = [15.0, 24.0, 60.0][Settings.decorative_effects]
		var frame := int(clock * rate) if Settings.background_animations else roundi(clampf(player.position.x, 565.0, 727.0) / 12.0)
		if frame != _warmup_frame:
			_warmup_frame = frame
			_warmup.queue_redraw()


func restart_checkpoint() -> Dictionary:
	if place == Place.BUS or place == Place.HOME:
		return {"fare_paid": fare_paid, "at_home": place == Place.HOME}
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
				var lane_down: bool = Input.is_action_pressed(&"jump")
				var direction := _skate_direction()
				duel.step(delta, direction.x, lane_down and not _lane_pressed, direction.y)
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
				elif returned and bus_open and absf(player.position.x - 210) < 18:
					_board_bus()
			Place.PASSAGE:
				if player.position.x > 900:
					_enter_platform()
			Place.PLATFORM:
				train_offset = move_toward(train_offset, 0, 230 * delta)
				train_open = is_zero_approx(train_offset)
			Place.BUS:
				_tick_bus(delta)
	_update_return_crossing()
	_update_ui_state()


func _process(_delta: float) -> void:
	if not UiRouter.is_busy():
		_redraw()


func _skate_direction() -> Vector2:
	var direction := Input.get_vector("move_left", "move_right", "ui_up", "ui_down")
	direction.y = clampf(direction.y + $TouchControls.stick.vertical_axis(), -1.0, 1.0)
	return direction


func _action() -> String:
	var x := player.position.x
	match place:
		Place.FOYER: return "На трибуну" if not ticket_received and x > 485 else ""
		Place.STANDS:
			if ticket_received: return ""
			if puck_flew and puck_flight >= 1 and not puck_picked and absf(x - 805) < 48: return "Подобрать шайбу"
			if puck_picked and absf(x - 860) < 62: return "Спросить про билет"
		Place.ICE:
			if duel.practice and duel.trial_slid and duel.trial_braked and duel.trial_picked and duel.trial_shot: return "Начать поединок"
			return "Бросок"
		Place.EXIT:
			if bird_offered and absf(x - 902) < 70: return "Лететь с Птицей"
		Place.PLATFORM:
			if returned and x < 91: return "Подняться на улицу"
			if not returned and train_open and absf(x - PLATFORM_DOOR) < 45: return "Сесть в поезд"
		Place.BUS:
			if not fare_started: return ""
			if fare_paid == 3:
				return "Подойти к Двойнику" if absf(x - 375) < 47 else ""
			if not fare_token_held: return ""
			if fare_paid == 0 and brake_age >= 0 and not rail_held and absf(x - BUS_RAIL_X) < 45:
				return "Взяться за поручень"
			if absf(x - FARE_TARGET_X[fare_paid]) < 40 and (fare_paid > 0 or rail_held):
				return ["Оплатить проезд", "Передать жетон", "Отдать последний жетон"][fare_paid]
		Place.HOME:
			if absf(x - 476) < 44 and not complete: return "Открыть дверь"
	return ""


func interact() -> void:
	if _busy or UiRouter.is_busy() or complete:
		return
	var action := _action()
	match action:
		"На трибуну": _set_place(Place.STANDS, 105)
		"Подобрать шайбу":
			puck_picked = true
		"Спросить про билет": _challenge()
		"Начать поединок": duel.reset(1)
		"Бросок":
			duel.look_towards(_skate_direction())
			duel.shoot()
		"Лететь с Птицей": _fly()
		"Сесть в поезд": _ride()
		"Подняться на улицу": _return_surface()
		"Взяться за поручень": rail_held = true
		"Оплатить проезд", "Передать жетон", "Отдать последний жетон": _pay_fare()
		"Подойти к Двойнику": _meet_double_final()
		"Открыть дверь": _end_campaign()
	_update_ui_state()


func _freeze(active: bool) -> void:
	_busy = active
	for action: StringName in GameState.MOVE_ACTIONS + [&"ui_up", &"ui_down"]:
		Input.action_release(action)
	player.velocity = Vector2.ZERO
	player.set_physics_process(not active and not complete and place != Place.ICE)
	$TouchControls.visible = not active and not complete
	_buttons.visible = not active
	_refresh_ui()


func _say(lines: Array, caption: String = "Готово") -> void:
	_freeze(true)
	_dialogue = TALK.new()
	_dialogue.play(_layer, lines, {}, caption)
	await _dialogue.closed
	_dialogue = null
	_freeze(false)


func _sound(kind: StringName) -> void:
	Sfx.music.duck(&"metro_announcement", 0.0)
	var cue := kind
	if kind in [&"shot", &"board"]:
		cue = &"tin"
	elif kind == &"pickup":
		cue = &"reader"
	_voice.stream = CUES.chapter(cue)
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
	if place != Place.STANDS or ticket_received or _busy:
		return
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
	Sfx.music.cue(&"goal")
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
	_actors.queue_redraw()
	_sound(&"doors")
	await _say([
		["Омская Птица", "Ты же на вокзал? Давай подброшу до метро. Самый быстрый транспорт в городе."],
		["Гена", "У нас же одна станция."], ["Омская Птица", "Ну. Останавливаться негде."],
	], "Подойти к Птице")


func _fly() -> void:
	UiRouter._probe_transition("flight_start", scene_file_path)
	_freeze(true)
	_set_place(Place.FLIGHT, 180)
	if OS.get_environment("OMSK_ROUTE_PREFETCH") != "off":
		# Start the next background after the flight has presented its first frames.
		get_tree().create_timer(0.25, false).timeout.connect(_prepare_metro_background)
	flight_progress = 0
	var tween := create_tween()
	tween.tween_callback(func() -> void:
		UiRouter._probe_transition("flight_audio_start", scene_file_path)
		Sfx.music.cue(&"flight")
		UiRouter._probe_transition("flight_audio_end", scene_file_path))
	tween.tween_property(self, "flight_progress", 1.0, 7.5).set_trans(Tween.TRANS_SINE)
	# Camera follows the carried hero, not a newly granted wing bonus.
	tween.parallel().tween_property(player, "position:x", 2000.0, 7.5).set_trans(Tween.TRANS_SINE)
	await tween.finished
	_set_place(Place.METRO, 365)
	_freeze(false)


func _prepare_metro_background() -> void:
	if place == Place.FLIGHT:
		UiRouter.prepare_stage(self, ROUTE_BACKGROUND)


func _enter_platform() -> void:
	_set_place(Place.PLATFORM, 85)
	train_offset = 680
	train_open = false


func _ride() -> void:
	_freeze(true)
	train_open = false
	var departure_delay := 0.5
	Sfx.music.zone(self, &"", null, Vector2.ZERO, 0.9 * departure_delay / Engine.time_scale)
	_sound(&"doors")
	await get_tree().create_timer(departure_delay, false).timeout
	_set_place(Place.TRAIN, 320)
	ride_progress = 0
	_ambient.stream = CUES.chapter(&"porch")
	_ambient.play()
	var tween := create_tween()
	tween.tween_property(self, "ride_progress", 0.25, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "ride_progress", 0.8, 3.0)
	tween.tween_property(self, "ride_progress", 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	UiRouter._probe_transition("train_arrival_start", scene_file_path)
	_sound(&"brake")
	returned = true
	_set_place(Place.PLATFORM, PLATFORM_DOOR, -1)
	camera.snap_to_player()
	train_offset = 0
	train_open = true
	_cue = "Конечная. Просьба освободить вагоны"
	_cue_time = 8
	# The identical platform, bench, sign and chipped tile are visible before any dialogue.
	_freeze(false)
	UiRouter._probe_transition("train_arrival_end", scene_file_path)
	_announcement()


func _announcement() -> void:
	var path := "res://assets/sounds/sfx/metro_terminal.wav"
	if ResourceLoader.exists(path):
		UiRouter._probe_transition("train_announcement_load_start", scene_file_path)
		_voice.stream = load(path)
		UiRouter._probe_transition("train_announcement_load_end", scene_file_path)
		Sfx.music.duck(&"metro_announcement", -8.0)
		_voice.play()
		UiRouter._probe_transition("train_announcement_play_end", scene_file_path)


func _return_surface() -> void:
	_set_place(Place.METRO, 478, -1)
	await _say([["Гена", "Я на той же станции вышел."], ["Омская Птица", "Зато быстро."]], "К выходу")
	bus_open = true
	_sound(&"doors")
	_actors.queue_redraw()


func _board_bus() -> void:
	_freeze(true)
	_sound(&"doors")
	await get_tree().create_timer(0.45, false).timeout
	_set_place(Place.BUS, 73)
	await _intro_final()


func _intro_final() -> void:
	_freeze(true)
	await get_tree().create_timer(0.5, false).timeout
	fare_started = true
	await _say([
		["Гена", "До вокзала едете? Вот мой билет."],
		["Галина Петровна", "Это до Петербурга. А вы пока до задней площадки доехали."],
	], "Найти жетон")


func _tick_bus(delta: float) -> void:
	if not fare_started or fare_paid >= 3:
		return
	if not fare_token_held and absf(player.position.x - FARE_TOKEN_X[fare_paid]) < 19 and player.position.y > FLOOR - 34:
		fare_token_held = true
		_sound(&"pickup")
	if fare_paid == 2 and player.position.x > 490 and door_age < 0:
		door_age = 0.0
		_sound(&"bell")
	if door_age >= 0:
		door_age += delta
		if door_age > 4.0:
			_retry_fare("Автобус пошёл на новый круг. Возьми последний жетон снова")
	if fare_paid != 0 or not fare_token_held or rail_held:
		return
	if brake_age < 0 and absf(player.position.x - BUS_RAIL_X) < 45:
		brake_age = 0.0
		_sound(&"brake")
	if brake_age >= 0:
		brake_age += delta
		if brake_age > 2.8:
			_retry_fare(BUS_BRAKE_RETRY)
			GameState.lose_life()


func _retry_fare(message: String) -> void:
	brake_age = -1.0
	door_age = -1.0
	fare_token_held = false
	player.position = Vector2(73 if fare_paid == 0 else 392, FLOOR - FEET)
	player.velocity = Vector2.ZERO
	camera.snap_to_player()
	_cue = message
	_cue_time = 3.0


func _pay_fare() -> void:
	fare_token_held = false
	door_age = -1.0
	if fare_paid == 1:
		_freeze(true)
		fare_pass_origin = player.position.x
		fare_pass_progress = 0.0
		var handoff := create_tween()
		handoff.tween_property(self, "fare_pass_progress", 1.0, 0.8)
		await handoff.finished
		fare_pass_progress = -1.0
		_sound(&"pickup")
	fare_paid += 1
	_sound(&"tin")
	match fare_paid:
		1:
			await _say([["Витёк", "Давай сюда. Я проход освобожу."],
				["Баба Валя", "Кидай жетон, я у передней двери поймаю."]], "За вторым жетоном")
		2:
			await _say([["Гена", "Опять на круг?"],
				["Часовой", "Держу створку. Последний жетон — и выходи."]], "К двери")
		3:
			_cue = "Вокзал. Двери открыты"
			_cue_time = 8.0


func _meet_double_final() -> void:
	await _say([["Гена", "Зашил лямку…"], ["Телефон", "Черновик · Я уезжаю"],
		["Мама", "Алло?"], ["Гена", "Да, ключи взял. Ты дома?"]], "Сесть рядом")
	_freeze(true)
	player.hide()
	reflection_ride = true
	await get_tree().create_timer(2.2, false).timeout
	await _show_omsk_interlude()
	_freeze(false)


func _show_omsk_interlude() -> void:
	var shade := ColorRect.new()
	shade.name = "OmskInterlude"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color("151923")
	shade.modulate.a = 0.0
	_layer.add_child(shade)
	var caption := Label.new()
	caption.name = "Caption"
	shade.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_left = 30
	caption.offset_right = -30
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_override(&"font", FONT)
	caption.add_theme_font_size_override(&"font_size", 25)
	caption.text = "Гена так и не смог\nпокинуть Омск."
	var bird := TextureRect.new()
	bird.name = "Bird"
	shade.add_child(bird)
	bird.anchor_left = 0.25
	bird.anchor_right = 0.75
	bird.anchor_top = 0.12
	bird.anchor_bottom = 0.45
	bird.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bird.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bird.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bird.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bird_frame := AtlasTexture.new()
	bird_frame.atlas = ART.BIRD_POSES
	bird_frame.region = Rect2(448, 0, 224, 120)
	bird.texture = bird_frame
	bird.modulate.a = 0.0
	bird.hide()
	var meme := TextureRect.new()
	meme.name = "Meme"
	shade.add_child(meme)
	meme.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	meme.offset_top = 16
	meme.offset_bottom = -16
	meme.offset_left = 20
	meme.offset_right = -20
	meme.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	meme.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	meme.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crop := AtlasTexture.new()
	crop.atlas = OMSK_MEME
	crop.region = Rect2(0, 160, 640, 360)
	meme.texture = crop
	meme.modulate.a = 0.0
	meme.hide()
	var cards := create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE)
	cards.tween_property(shade, ^"modulate:a", 1.0, INTERLUDE_FADE)
	cards.tween_interval(INTERLUDE_HOLD)
	cards.tween_property(caption, ^"modulate:a", 0.0, INTERLUDE_FADE)
	cards.tween_callback(caption.set_text.bind("Не пытайтесь покинуть Омск."))
	cards.parallel().tween_callback(bird.show)
	cards.tween_property(caption, ^"modulate:a", 1.0, INTERLUDE_FADE)
	cards.parallel().tween_property(bird, ^"modulate:a", 1.0, INTERLUDE_FADE)
	cards.tween_interval(INTERLUDE_HOLD)
	cards.tween_property(caption, ^"modulate:a", 0.0, INTERLUDE_FADE)
	cards.parallel().tween_property(bird, ^"modulate:a", 0.0, INTERLUDE_FADE)
	cards.tween_callback(caption.hide)
	cards.parallel().tween_callback(bird.hide)
	cards.parallel().tween_callback(meme.show)
	cards.tween_property(meme, ^"modulate:a", 1.0, INTERLUDE_FADE)
	cards.tween_interval(INTERLUDE_HOLD)
	await cards.finished
	reflection_ride = false
	_set_place(Place.HOME, 86)
	await create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE) \
			.tween_property(shade, ^"modulate:a", 0.0, INTERLUDE_FADE).finished
	shade.queue_free()


func _end_campaign() -> void:
	await _say([["Гена", "Два горячих беляша. Билет всё ещё в кармане."],
		["Мама", "Открывай сам, у тебя же ключи."]], "Повернуть ключ")
	complete = true
	_freeze(true)
	_sound(&"doors")
	SaveStore.data["story_checkpoint"] = {"chapter": 6, "scene": "home", "completed": true}
	GameState.finish_level(level_path)
	GameState.enter_untimed_play()
	await _say([["Выбраться из Омска", "Август Теске · бэкенд и редактор уровней\nАнтон Неделько · левел-дизайн и фронтенд\nSHERTWG · ОмГТУ, ФИТ-261"]], "В главное меню")
	Sfx.music.zone(self, &"")
	await get_tree().create_timer(Sfx.music.FADE_TIME, false, false, true).timeout
	GameState.go_to_scene(MENU)


func _update_return_crossing() -> void:
	# These backward crossings remain explicit movement, with no automatic exit after the ticket.
	if not _busy and ticket_received:
		if place == Place.STANDS and player.position.x < 140:
			_set_place(Place.FOYER, 510, -1)
		elif place == Place.FOYER and player.position.x < 285:
			_set_place(Place.EXIT, ARENA_DOOR, -1)



func _objective_state() -> Array:
	return [place, ticket_received, puck_flew, duel.practice, duel.phase, duel.trial_slid,
		duel.trial_braked, duel.trial_picked, duel.trial_shot, returned, reflection_ride,
		fare_paid, brake_age >= 0, rail_held, fare_started, fare_token_held,
		_cue if _cue_time > 0.0 else "", _busy]


func _update_ui_state() -> void:
	if _action() != _ui_action:
		action_changed.emit()
	elif _objective_state() != _ui_state:
		objective_changed.emit()


func _refresh_ui() -> void:
	_ui_action = _action()
	_ui_state = _objective_state()
	_title.text = TITLES[place]
	var hint := ""
	match place:
		Place.FOYER: hint = "← Выйти на площадь" if ticket_received else "Глава 6 · Игрок  /  К проходу на трибуну →"
		Place.STANDS: hint = "← Через трибуну к выходу" if ticket_received else ("Шайба у борта →" if puck_flew else "Спустись по проходу к борту →")
		Place.ICE:
			if duel.practice:
				hint = "Разминка · разгонись, затормози, подбери шайбу движением и брось"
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
		Place.BUS:
			if reflection_ride: hint = ""
			elif fare_paid == 3: hint = "Открытые двери · вокзал. Двойник у окна"
			elif brake_age >= 0 and fare_paid == 0 and not rail_held: hint = "Торможение! Держись за поручень"
			elif fare_started:
				hint = "Оплата %d/3 · %s" % [fare_paid + 1,
					["К поручню, затем к кондуктору →", "Витёк освободил проход →", "Часовой держит дверь →"][fare_paid]
					if fare_token_held else BUS_PICKUP_HINT]
		Place.HOME: hint = "Чкаловск · следующее утро · к своей двери →"
	_hint.text = hint
	_status.text = _cue if _cue_time > 0 else ("Билет Двойника · Санкт-Петербург · 07 / 36" if ticket_received else "")
	if place == Place.ICE and duel.practice:
		_status.text = "Разгон %s · торможение %s · подбор %s · бросок %s" % ["+" if duel.trial_slid else "…",
			"+" if duel.trial_braked else "…",
			"+" if duel.trial_picked else "…", "+" if duel.trial_shot else "…"]
	_act.text = _ui_action
	_act.visible = not _busy and not _act.text.is_empty()
