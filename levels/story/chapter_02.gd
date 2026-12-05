extends "res://levels/template/level.gd"

const JVCR := preload("res://levels/story/jvcr_decals.gd")
const OBSTACLES = preload("res://levels/story/story_obstacles.gd")
const SIDE_ROUTE = preload("res://levels/story/story_side_route.gd")

const ART = preload("res://levels/story/neftyaniki_view.gd")
const TALK = preload("res://levels/story/chapter_dialogue.gd")
const CUES = preload("res://levels/story/story_cues.gd")
const HAZARDS = preload("res://levels/story/neftyaniki_hazards.gd")
const DOUBLE = preload("res://levels/story/double_encounter.gd")
const ROUTE = preload("res://levels/story/neftyaniki_route.gd")
const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const THEME: Theme = preload("res://ui/theme/game_theme.tres")
const FLOOR: float = 296.0

enum Place { BUS, REFINERY, NEFTE, MIRA, CAMPUS, COURT, LOBBY, TERMINAL, CROSSING, MIRA_GLIDE, MIRA_FLIGHT,
	APRIL, KHIMIK, KOROLEV, ZAOZERNAYA, TELECENTER, SIBADI, FOOD, MED, FLOOR2, FLOOR3, FLOOR4 }

const ROUTE_OBSTACLES: Dictionary = {
	Place.REFINERY: [OBSTACLES.Kind.SNOW, 160, 290, 500],
	Place.NEFTE: [OBSTACLES.Kind.STREET, 218, 323, 555, 1030],
	Place.APRIL: [OBSTACLES.Kind.SNOW, 250, 480, 680, 1510, 1985],
	Place.KHIMIK: [OBSTACLES.Kind.SNOW, 265, 466, 651],
	Place.KOROLEV: [OBSTACLES.Kind.STREET, 329, 652, 1212, 1790],
	Place.ZAOZERNAYA: [OBSTACLES.Kind.SNOW, 302, 619, 1269],
	Place.TELECENTER: [OBSTACLES.Kind.STREET, 244, 748],
	Place.MIRA: [OBSTACLES.Kind.STREET, 219, 325],
	Place.SIBADI: [OBSTACLES.Kind.SNOW, 165, 722],
	Place.FOOD: [OBSTACLES.Kind.STREET, 169, 678],
	Place.MED: [OBSTACLES.Kind.SNOW, 277, 564],
	Place.TERMINAL: [OBSTACLES.Kind.STREET, 333, 842],
}

const PARKOUR: Dictionary = {
	Place.NEFTE: [[366, SIDE_ROUTE.Style.CONTAINERS], [926, SIDE_ROUTE.Style.LOADING]],
	Place.APRIL: [[342, SIDE_ROUTE.Style.SERVICE], [1060, SIDE_ROUTE.Style.KIOSK],
		[1764, SIDE_ROUTE.Style.COURTYARD]],
	Place.KHIMIK: [[327, SIDE_ROUTE.Style.LOADING]],
	Place.KOROLEV: [[421, SIDE_ROUTE.Style.COURTYARD], [1250, SIDE_ROUTE.Style.LOADING]],
	Place.ZAOZERNAYA: [[360, SIDE_ROUTE.Style.SERVICE], [1110, SIDE_ROUTE.Style.KIOSK]],
	Place.TELECENTER: [[252, SIDE_ROUTE.Style.COURTYARD]],
	Place.SIBADI: [[0, SIDE_ROUTE.Style.PLANTERS]],
	Place.FOOD: [[0, SIDE_ROUTE.Style.DELIVERY]],
	Place.MED: [[410, SIDE_ROUTE.Style.COURTYARD]],
	Place.TERMINAL: [[382, SIDE_ROUTE.Style.LOADING]],
	Place.CAMPUS: [[247, SIDE_ROUTE.Style.SERVICE], [1225, SIDE_ROUTE.Style.KIOSK]],
}

const WALK_TOKENS: Dictionary = {
	Place.NEFTE: [Vector2(165, 17), Vector2(635, 17)],
	Place.APRIL: [Vector2(226, 17), Vector2(610, 17), Vector2(1405, 17), Vector2(2496, 17)],
	Place.KHIMIK: [Vector2(605, 17)],
	Place.KOROLEV: [Vector2(220, 17), Vector2(803, 17), Vector2(1662, 17), Vector2(1932, 17)],
	Place.ZAOZERNAYA: [Vector2(240, 17), Vector2(736, 17)],
	Place.CROSSING: [Vector2(315, 17), Vector2(918, 17)],
	Place.TELECENTER: [Vector2(687, 17)],
	Place.MIRA_GLIDE: [Vector2(228, 17), Vector2(972, 17)],
	Place.MIRA_FLIGHT: [Vector2(966, 17)],
	Place.MED: [Vector2(211, 17)],
	Place.TERMINAL: [Vector2(247, 17), Vector2(957, 17)],
	Place.CAMPUS: [Vector2(575, 17), Vector2(1262, 17)],
}

enum Ride { SEAT, HOLD, APPROACH, INSPECT, EVADE, REQUEST, PHANTOM, ARRIVED }
enum Bird { WAIT, THIEF, DISTRACTED, RETURNED }

const WIDTHS: Array[int] = [640, 920, 1200, 1360, 1550, 1130, 965, 1100, 1220, 1040, 1080,
	2760, 870, 2100, 1770, 950, 880, 810, 830, 910, 910, 740]
const TITLES: Array[String] = ["Автобус № 73 · до Стрельникова", "Омский НПЗ · проспект Губкина",
	"Площадь Лицкевича", "Проспект Мира", "ОмГТУ · главный вход", "ОмГТУ · двор главного корпуса",
	"ОмГТУ · вестибюль", "Проспект Мира, 9Б · ТК «Терминал»", "Заозёрная · боковой проезд",
	"Проспект Мира · у ограды", "Проспект Мира · боковой выезд", "Улица 22 Апреля",
	"ОМЦ «Химик»", "Проспект Академика Королёва", "Улица Заозёрная", "Развязка у Телецентра",
	"СибАДИ · проспект Мира, 5", "Проспект Мира, 7А", "Медицинская академия",
	"ОмГТУ · 2-й этаж", "ОмГТУ · 3-й этаж", "ОмГТУ · 4-й этаж"]
const RIDER_SHELTERS: Array[float] = [405.0, 480.0, 556.0]
const BUS_FIRST_RAIL: float = 310.0
const BUS_EXIT_BUTTON: float = 565.0
const CONTROLLER_STOP: float = 364.0
const CONTROLLER_OFFSCREEN: float = 660.0
const CONTROLLER_SPEED: float = 143.0
const BUS_SEAT: float = 300.0
const STAND_TIME: float = 0.35
const BUS_BRAKE_AT: float = 2.20
const BUS_STOP_AT: float = 3.25
const BUS_DOOR_TIME: float = 0.46
const BIRD_TIN: Vector2 = Vector2(701, 249)
const BIRD_DROP: float = 732.0
const BENCH: float = 581.0
const COURT_RETRY: float = 414.0
const COURT_DOOR: float = 1034.0
const MAIN_DOOR: float = 1084.0
const KIOSK: float = 622.0
const TERMINAL_CROSSING_LEFT := 694.0
const TERMINAL_CROSSING_RIGHT := 787.0
const TERMINAL_RED_SECONDS := 5.0
const TERMINAL_CYCLE_SECONDS := 11.0
const TERMINAL_FINE := 5
const TERMINAL_OFFICER_POST := Vector2(765, 272)
const FLIGHT_LANDING := 945.0
const DUEL_HINTS := [
	["Гена", "Чтобы вернуть пропуск, заманю Двойника на кофе, лёд и доску. Он повторяет мои движения через секунду и идёт чуть впереди."],
	["Гена", "Начну с кофе. Побегу вправо, а у жёлтой метки сразу поверну влево. На пятно должен наступить Двойник."],
]

var place: Place = Place.BUS
var ride: Ride = Ride.SEAT
var bird: Bird = Bird.WAIT
var stole_coin: bool = false
var bird_recoveries: int = 0
var bus_retries: int = 0
var held_rail: bool = false
var paid_fare: bool = false
var _ticket_shown: bool = false
var hidden_count: int = 0
var controller_x: float = CONTROLLER_OFFSCREEN
var controller_facing: float = -1.0
var controller_stride: float = 0.0
var controller_moving: bool = false
var left_reflection: bool = false
var snow: int = 0
var clock: float = 0.0
var scene_age: float = 0.0
var ride_age: float = 0.0
var bird_age: float = 0.0
var scene_bump: float = 0.0
var bus_braking: bool = false
var bus_window_offset: float = 0.0
var bus_approach_offset: float = 0.0
var bus_door: float = 0.0
var shot: Dictionary = {}
var _coin_held: bool = false
var _belyash_talk: bool = false
var _duel_started: bool = false
var _duel_intro_seen: bool = false
var campus_pass: bool = false
var _checkpoint_place: Place = Place.NEFTE
var _checkpoint_x: float = 90.0
var double: DOUBLE
var goal: String = "":
	set(value):
		if goal == value:
			return
		goal = value
		if is_instance_valid(_goal):
			_goal.text = goal
			_hud.reset_story_hint()
var _button_labels: Dictionary[GameButton, String] = {}
var _throw_count := -1
var complete: bool = false
var door_open: float = 0.0
var terminal_red := true
var terminal_officer := TERMINAL_OFFICER_POST
var _terminal_previous_x := 0.0

var _solids: Node2D
var _side_tokens: Dictionary = {}
var _hazards: HAZARDS
var _view: Node2D
var _street_ambience: Node2D
var _snowball_art: Node2D
var _snowball_drawn := false
var _ambience_age := 0.0
var _ambience_view := Rect2()
var _layer: CanvasLayer
var _dialogue: TALK
var _title: Label
var _goal: Label
var _buttons: HFlowContainer
var _act: GameButton
var _alt: GameButton
var _throw: GameButton
var _curtain: ColorRect
var _voice: AudioStreamPlayer
var _busy: bool = false
var _traveling: bool = false
var _score_checkpoint: int
var _normal_speed: float
var _title_motion: Tween


func _ready() -> void:
	ground.clear()
	ground.set_cell(Vector2i(0, 19), 0, Vector2i(1, 1))
	ground.hide()
	ground.collision_enabled = false
	super()
	$Background/Far.hide()
	$Background/Near.hide()
	$Background/Sky/GroundBackdrop.hide()
	_hud.set_timer_allowed(false)
	_normal_speed = player.speed
	_score_checkpoint = GameState.score
	_solids = Node2D.new()
	add_child(_solids)
	_hazards = HAZARDS.new()
	_hazards.hero = player
	add_child(_hazards)
	double = DOUBLE.new()
	double.hero = player
	double.changed.connect(_on_double_changed)
	_view = ART.new()
	_view.chapter = self
	_view.z_index = -2
	add_child(_view)
	_street_ambience = ART.new()
	_street_ambience.chapter = self
	_street_ambience.street_layer = ART.StreetLayer.AMBIENCE
	_street_ambience.z_index = _view.z_index
	add_child(_street_ambience)
	_snowball_art = ART.new()
	_snowball_art.chapter = self
	_snowball_art.street_layer = ART.StreetLayer.SNOWBALL
	_snowball_art.z_index = _view.z_index
	add_child(_snowball_art)
	Settings.graphics_changed.connect(_refresh_ambience)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	_voice.volume_db = -8
	add_child(_voice)
	_build_ui()
	_hud.bind_story_hint(player, _story_hint_target)
	GameState.life_lost.connect(_life_lost)
	var checkpoint := GameState.take_chapter_handoff(Levels.CHAPTER_TWO)
	if checkpoint.has("checkpoint_place"):
		campus_pass = checkpoint.get("campus_pass", false)
		_duel_started = checkpoint.get("duel_started", false)
		_duel_intro_seen = checkpoint.get("duel_intro_seen", false)
		_restore_checkpoint(checkpoint["checkpoint_place"], checkpoint["checkpoint_x"])
	else:
		_set_place(Place.BUS, BUS_SEAT)


func _exit_tree() -> void:
	_return_bird_coin()
	super()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_title = _label(20)
	_goal = _label(11)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buttons = HFlowContainer.new()
	_buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.add_theme_constant_override(&"h_separation", 5)
	_layer.add_child(_buttons)
	_act = _button("Act", KEY_E, interact)
	_alt = _button("Alt", KEY_Q, alternate)
	_throw = _button("Throw", KEY_F, throw_snowball)
	_curtain = ColorRect.new()
	_curtain.color = Color("222d38")
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.hide()
	_layer.add_child(_curtain)
	$TouchControls.bind_story_actions(_buttons, _act, [_throw, _alt])
	SafeArea.watch(_layer, _fit)


func _label(points: int) -> Label:
	var label: Label = Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", points)
	label.add_theme_color_override(&"font_color", UiTokens.WHITE)
	label.add_theme_color_override(&"font_outline_color", UiTokens.INK)
	label.add_theme_constant_override(&"outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(label)
	return label


func _button(id: String, key: Key, callback: Callable) -> GameButton:
	var button: GameButton = GameButton.new()
	button.name = id
	button.theme = THEME
	button.variant = GameButton.Variant.SECONDARY
	button.size_preset = GameButton.Size.SMALL
	button.focus_mode = Control.FOCUS_NONE
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	button.shortcut = Shortcut.new()
	button.shortcut.events = [event]
	button.pressed.connect(callback)
	_buttons.add_child(button)
	return button


func _fit() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	for label: Label in [_title, _goal]:
		label.offset_left = insets.x + 10
		label.offset_right = -insets.z - 10
	_title.offset_top = insets.y + 43
	_goal.offset_top = insets.y + 67


func _checkpoint(x: float = -1.0) -> void:
	_score_checkpoint = GameState.score
	_checkpoint_place = place
	_checkpoint_x = player.position.x if x < 0.0 else x
	GameState.set_checkpoint(to_global(Vector2(_checkpoint_x, _floor_at(_checkpoint_x) - 12.2)))


func _set_place(next: Place, spawn: float, carry_walk: bool = false) -> void:
	place = next
	_hud.reset_story_hint()
	scene_age = 0.0
	shot.clear()
	for child: Node in _solids.get_children():
		_solids.remove_child(child)
		child.queue_free()
	var width: float = WIDTHS[place]
	var cutouts: Array[Vector2] = _hazards.configure(StringName(Place.keys()[place]))
	if place in [Place.LOBBY, Place.FLOOR2, Place.FLOOR3]:
		_stair_collision(width)
	else:
		var start: float = 0.0
		for gap: Vector2 in cutouts:
			_solid(Rect2(start, FLOOR, gap.x - start, 160))
			start = gap.y
		_solid(Rect2(start, FLOOR, width - start, 160))
	if place == Place.MIRA_FLIGHT:
		_solid(HAZARDS.LAUNCH)
	for route: Array in PARKOUR.get(place, []):
		var trail: SIDE_ROUTE = SIDE_ROUTE.new()
		trail.position.x = route[0]
		trail.style = route[1]
		trail.section = place
		trail.collected = _side_tokens
		_solids.add_child(trail)
	OBSTACLES.add_to(_solids, ROUTE_OBSTACLES.get(place, []), _floor_at)
	SIDE_ROUTE.add_walk_tokens(_solids, WALK_TOKENS.get(place, []), _side_tokens, place, _floor_at)
	_solid(Rect2(-32, -100, 32, 540))
	_solid(Rect2(width, -100, 32, 540))
	# Keep the camera inside the painted sidewalk at the start and end of the street.
	camera.frame_world(Rect2i(0, -30, int(width), 405 if place == Place.BUS else 440))
	$TouchControls.set_movement_visible(place != Place.BUS)
	player.fall_limit_y = 368
	player.speed = _normal_speed
	_move(spawn, not carry_walk)
	if place == Place.TERMINAL:
		terminal_red = true
		terminal_officer = TERMINAL_OFFICER_POST
		_terminal_previous_x = spawn
	_update_music()
	door_open = 0.0
	if place == Place.COURT and not campus_pass:
		double.reset()
		snow = 3
	_hud.set_boss_meter("", 0, 3)
	_title.text = TITLES[place]
	_title.modulate.a = 1
	if _title_motion != null:
		_title_motion.kill()
	_title_motion = create_tween()
	_title_motion.tween_interval(3.0)
	_title_motion.tween_property(_title, ^"modulate:a", 0.0, 0.3)
	if place == Place.FLOOR4:
		UiRouter.prepare_stage(self, Levels.CHAPTER_THREE, "PackedScene")
	else:
		UiRouter.clear_stage()
	JVCR.place_on(_view, Levels.CHAPTER_TWO, StringName(Place.keys()[place]))
	_view.refresh_background()
	_refresh_ambience()
	_snowball_art.queue_redraw()
	match place:
		Place.BUS:
			ride = Ride.SEAT
			ride_age = 0.0
			controller_x = CONTROLLER_OFFSCREEN
			controller_facing = -1.0
			controller_stride = 0.0
			controller_moving = false
			bus_braking = false
			held_rail = false
			bus_window_offset = 0.0
			bus_approach_offset = 0.0
			bus_door = 0.0
			player.facing = -1.0
			player.hide()
			player.set_physics_process(false)
			goal = "Глава 2 · Двойник"
		Place.REFINERY: goal = "У остановки что-то шуршит"
		Place.COURT:
			goal = "Покажи пропуск у двери" if campus_pass else ROUTE.DESTINATIONS[&"COURT"]
		_: goal = ROUTE.DESTINATIONS[_place_key()]
	_update_buttons()


func _update_music() -> void:
	if place == Place.BUS:
		Sfx.music.zone(self, &"bus73", player, Vector2(486, 250), 520.0)
		return
	var leg := ROUTE.LEGS.find(_place_key())
	var track: StringName = &""
	if place == Place.REFINERY or (leg >= 0 and leg < ROUTE.LEGS.find(&"COURT")):
		track = &"neftyaniki"
	elif place == Place.COURT:
		track = &"double"
	Sfx.music.zone(self, track)


func _place_key() -> StringName:
	return StringName(Place.keys()[place])


func _stair_collision(width: float) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_mask = 0
	var ramp: CollisionPolygon2D = CollisionPolygon2D.new()
	ramp.polygon = PackedVector2Array([Vector2(0, FLOOR), Vector2(ROUTE.STAIRS.x, FLOOR),
		Vector2(ROUTE.STAIRS.y, ROUTE.LANDING_Y), Vector2(width, ROUTE.LANDING_Y),
		Vector2(width, 455), Vector2(0, 455)])
	body.add_child(ramp)
	_solids.add_child(body)


func _solid(rect: Rect2, step: bool = false) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.position = rect.get_center()
	body.collision_mask = 0
	var collider: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = rect.size
	collider.shape = shape
	collider.one_way_collision = step
	body.add_child(collider)
	_solids.add_child(body)


func _floor_at(x: float) -> float:
	if place in [Place.LOBBY, Place.FLOOR2, Place.FLOOR3]:
		var progress: float = clampf(inverse_lerp(ROUTE.STAIRS.x, ROUTE.STAIRS.y, x), 0.0, 1.0)
		return lerpf(FLOOR, ROUTE.LANDING_Y, progress)
	return FLOOR


func _move(x: float, reset_input: bool = true) -> void:
	if reset_input:
		_release()
	player.position = Vector2(x, _floor_at(x) - 12.2)
	player.velocity = Vector2.ZERO
	player.knockback_timer = 0
	camera.snap_to_player()


func _release() -> void:
	for action: StringName in GameState.MOVE_ACTIONS:
		Input.action_release(action)


func _travel(next: Place, spawn: float, carry_walk: bool = false) -> void:
	_traveling = true
	_hud.reset_story_hint()
	if not carry_walk:
		_release()
	player.set_physics_process(false)
	_curtain.show()
	_curtain.modulate.a = 0.0
	var fade: Tween = create_tween()
	fade.tween_property(_curtain, ^"modulate:a", 1.0, 0.35 if next == Place.REFINERY else 0.16)
	fade.tween_callback(_set_place.bind(next, spawn, carry_walk))
	fade.tween_property(_curtain, ^"modulate:a", 0.0, 0.42 if next == Place.REFINERY else 0.24)
	await fade.finished
	_curtain.hide()
	player.set_physics_process(true)
	_traveling = false
	match next:
		Place.REFINERY: _start_bird()
		_: _checkpoint()
	if next == Place.LOBBY and campus_pass:
		await _say([["Вахтёр", "Геннадий? Вы уже заходили. Вот, отметка в журнале."],
			["Гена", "Это был не я. Проверьте пропуск."],
			["Вахтёр", "Фотография ваша. Проходите. Аудитории на четвёртом, лестница справа."],
			["Гена · сообщение маме", "Я в Политехе. После пар сам позвоню."]])


func _say(lines: Array) -> void:
	_busy = true
	_hud.reset_story_hint()
	_buttons.hide()
	_release()
	player.set_physics_process(false)
	$TouchControls.hide()
	UiRouter._probe_transition("double_dialogue_ui_start", scene_file_path)
	_dialogue = TALK.new()
	UiRouter._probe_transition("double_dialogue_ui_built", scene_file_path)
	_dialogue.play(_layer, lines)
	UiRouter._probe_transition("double_dialogue_shown", scene_file_path)
	await _dialogue.finished
	_dialogue = null
	_busy = false
	player.set_physics_process(true)
	$TouchControls.show()
	_update_buttons()
	_buttons.show()


func _sound(kind: StringName) -> void:
	_voice.stream = CUES.chapter(kind)
	_voice.play()


func _process(delta: float) -> void:
	if UiRouter.is_busy():
		return
	if _view.needs_live_redraw():
		_view.queue_redraw()
	var airborne := not shot.is_empty()
	if airborne or _snowball_drawn:
		_snowball_art.queue_redraw()
	_snowball_drawn = airborne
	if not _street_ambience.visible:
		return
	var view := _street_camera_view()
	_ambience_age += delta / maxf(Engine.time_scale, 0.001)
	var interval := 1.0 / 24.0 if Settings.decorative_effects == 1 else 0.0
	if _ambience_age >= interval or not _ambience_view.encloses(view.grow(12.0)):
		_refresh_ambience()


func _street_camera_view() -> Rect2:
	var extent := get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - extent * 0.5, extent)


func _refresh_ambience() -> void:
	_street_ambience.visible = place != Place.BUS and not _view._is_omgtu_interior(place) \
		and Settings.background_animations and Settings.decorative_effects > 0
	_ambience_age = 0.0
	_ambience_view = _street_camera_view().grow(72.0)
	_street_ambience.visual_time = clock
	_street_ambience.queue_redraw()


func _physics_process(delta: float) -> void:
	clock += delta
	if _busy or _traveling or UiRouter.is_busy():
		_buttons.hide()
		return
	_buttons.show()
	scene_age += delta
	match place:
		Place.BUS: _ride_tick(delta)
		Place.REFINERY: bird_age += delta
		Place.TERMINAL:
			if _terminal_crossing():
				return
		Place.APRIL:
			_safe_checkpoint(1155.0)
			_safe_checkpoint(1440.0)
			_safe_checkpoint(1950.0)
		Place.KOROLEV: _safe_checkpoint(871.0)
		Place.ZAOZERNAYA:
			_safe_checkpoint(770.0)
			_safe_checkpoint(1190.0)
		Place.CROSSING:
			if _checkpoint_x < 280.0 and player.position.x >= 280.0 and player.is_on_floor():
				_checkpoint(280.0)
			elif _checkpoint_x < 985.0 and player.position.x >= 985.0 and player.is_on_floor():
				_checkpoint(985.0)
				goal = "К развязке по тротуару"
		Place.MIRA_GLIDE:
			if (_checkpoint_place == place and _checkpoint_x < 374.0
					and player.position.x >= 374.0 and player.is_on_floor()):
				_checkpoint(374.0)
			_flight_checkpoints(605.0, "Дальше по Мира")
		Place.MIRA_FLIGHT:
			_flight_checkpoints(380.0, "Продолжай к кампусу")
		Place.COURT:
			double.step(delta / Engine.time_scale)
			if double.phase == DOUBLE.Phase.DEMO and double.demo_ready:
				goal = "У лавочки нажми «Начать испытание»"
			if double.hero_missed():
				_retry_duel(_duel_failure_reason())
				return
			_update_duel_goal()
		Place.FLOOR4:
			if player.position.x >= ROUTE.FINISH_X and player.is_on_floor():
				_finish()
	if _walks_to_next() and player.is_on_floor() and player.position.x >= WIDTHS[place] - 45:
		_continue_route(true)
		return
	_advance_shot(delta)
	_update_buttons()


func _terminal_crossing() -> bool:
	var red := fposmod(scene_age, TERMINAL_CYCLE_SECONDS) < TERMINAL_RED_SECONDS
	if red != terminal_red:
		terminal_red = red
		_view.queue_redraw()
	var current_x := player.position.x
	var entered := (_terminal_previous_x < TERMINAL_CROSSING_LEFT and current_x >= TERMINAL_CROSSING_LEFT
		or _terminal_previous_x > TERMINAL_CROSSING_RIGHT and current_x <= TERMINAL_CROSSING_RIGHT)
	_terminal_previous_x = current_x
	if entered and terminal_red:
		_terminal_citation()
		return true
	return false


func _terminal_citation() -> void:
	_busy = true
	_buttons.hide()
	_release()
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)
	var officer_x := player.position.x + 18.0 if player.position.x < 740.0 else player.position.x - 18.0
	var approach := create_tween()
	approach.tween_method(_move_terminal_officer, TERMINAL_OFFICER_POST, Vector2(officer_x, FLOOR), 0.35)
	await approach.finished
	var from_wallet := mini(TERMINAL_FINE, Progress.wallet_tokens)
	var from_route := mini(TERMINAL_FINE - from_wallet, GameState.level_tokens)
	if from_wallet > 0:
		Progress.wallet_tokens -= from_wallet
		SaveStore.save()
	if from_route > 0:
		GameState.set_level_tokens(GameState.level_tokens - from_route)
	var paid := from_wallet + from_route
	var notice := "Штраф — %d монет." % TERMINAL_FINE
	if paid < TERMINAL_FINE:
		notice += " Списаны оставшиеся монеты: %d." % paid
	await _say([["Инспектор ДПС", "Стойте. Вы вышли на переход на красный. " + notice]])
	_move_terminal_officer(TERMINAL_OFFICER_POST)


func _move_terminal_officer(at: Vector2) -> void:
	terminal_officer = at.round()
	_view.queue_redraw()


func _flight_checkpoints(takeoff: float, next_goal: String) -> void:
	_hazards.refresh_wings_at_start()
	if not player.is_on_floor() or place != _checkpoint_place:
		return
	if _checkpoint_x < takeoff and player.position.x >= takeoff:
		_checkpoint(takeoff)
	elif _checkpoint_x < FLIGHT_LANDING and player.position.x >= FLIGHT_LANDING:
		_checkpoint(FLIGHT_LANDING)
		_hazards.finish_flight()
		goal = next_goal


func _safe_checkpoint(x: float) -> void:
	if _checkpoint_place == place and _checkpoint_x < x and player.position.x >= x and player.is_on_floor():
		_checkpoint(x)


func _walks_to_next() -> bool:
	return place not in [Place.BUS, Place.REFINERY, Place.COURT, Place.CAMPUS, Place.FLOOR4]


func _continue_route(carry_walk: bool = false) -> void:
	var key: StringName = ROUTE.after(_place_key())
	if key != &"":
		var next: Place = Place[key]
		_travel(next, 90.0, carry_walk)


func _near(x: float, radius: float = 38) -> bool:
	return absf(player.position.x - x) <= radius


func _story_hint_target() -> Vector2:
	if _busy or _traveling or complete or UiRouter.is_busy():
		return Vector2.INF
	var x := INF
	match place:
		Place.BUS:
			match ride:
				Ride.SEAT: x = BUS_SEAT
				Ride.HOLD: x = BUS_FIRST_RAIL
				Ride.INSPECT: x = CONTROLLER_STOP
				Ride.EVADE: x = shelter_x()
				Ride.REQUEST, Ride.ARRIVED: x = BUS_EXIT_BUTTON
		Place.REFINERY:
			match bird:
				Bird.THIEF: x = 586.0 if snow == 0 else 620.0
				Bird.DISTRACTED: x = BIRD_DROP
				Bird.RETURNED: x = 861.0
		Place.CROSSING:
			x = HAZARDS.BRIDGE.x - 20.0 if player.position.x < HAZARDS.BRIDGE.x else 985.0
		Place.MIRA_GLIDE, Place.MIRA_FLIGHT:
			if _checkpoint_x >= FLIGHT_LANDING:
				x = WIDTHS[place] - 40.0
			elif place == Place.MIRA_GLIDE and player.position.x < HAZARDS.FIRST_HOLE.x:
				x = HAZARDS.FIRST_HOLE.x - 20.0
			elif _hazards.wings != null:
				if not GameState.has_bonus(&"glide"):
					return _hazards.wings.global_position
				x = HAZARDS.FIRST_FLIGHT.x - 14.0 if place == Place.MIRA_GLIDE else HAZARDS.LAUNCH.end.x - 14.0
		Place.CAMPUS:
			x = MAIN_DOOR
		Place.COURT:
			if campus_pass:
				x = COURT_DOOR
			else:
				match double.phase:
					DOUBLE.Phase.WAIT: x = COURT_RETRY if _duel_started else BENCH
					DOUBLE.Phase.DEMO: x = BENCH if double.demo_ready else 640.0
					DOUBLE.Phase.COFFEE: x = DOUBLE.COFFEE_MARK
					DOUBLE.Phase.ICE:
						x = DOUBLE.ICE_MARK if double.ice_released else (446.0 if snow == 0 and shot.is_empty() else 646.0)
					DOUBLE.Phase.BOARD: x = DOUBLE.BOARD_MARK
					DOUBLE.Phase.WON: x = double.pass_x
		Place.FLOOR4:
			x = ROUTE.FINISH_X
	if not is_finite(x):
		return Vector2.INF
	return to_global(Vector2(x, _floor_at(x) - 38.0))


func _refresh(button: GameButton, label: String, key: String) -> void:
	if _button_labels.get(button, "") == label and _button_labels.has(button):
		return
	_button_labels[button] = label
	button.visible = not label.is_empty()
	button.text = label + (" · " + key if not OS.has_feature("mobile") else "")


func _update_buttons() -> void:
	_refresh(_act, _action(), "E")
	_refresh(_alt, _alternative(), "Q")
	var throwing: bool = (place == Place.REFINERY and bird == Bird.THIEF) or (
		place == Place.COURT and double.phase == DOUBLE.Phase.ICE and not double.ice_released)
	var count := snow if throwing else -1
	if count != _throw_count or not _button_labels.has(_throw):
		_throw_count = count
		_refresh(_throw, "Снежок %d" % snow if throwing else "", "F")
	var disabled := snow == 0 or not shot.is_empty()
	if _throw.disabled != disabled:
		_throw.disabled = disabled


func _action() -> String:
	match place:
		Place.BUS:
			match ride:
				Ride.SEAT: return "Встать"
				Ride.HOLD:
					if ride_age >= STAND_TIME and _near(BUS_FIRST_RAIL, 34): return "Держаться"
				Ride.INSPECT:
					if _near(CONTROLLER_STOP, 44):
						if not _ticket_shown: return "Показать билет"
						return "Отдать жетон" if Progress.wallet_tokens > 0 else "Спрятаться"
				Ride.EVADE:
					if _near(shelter_x(), 23): return "Укрыться"
				Ride.REQUEST:
					if _near(BUS_EXIT_BUTTON, 40): return "Кнопка выхода"
				Ride.ARRIVED:
					if _near(BUS_EXIT_BUTTON, 46): return "Выйти"
		Place.REFINERY:
			if bird == Bird.THIEF and _near(586, 35): return "Набрать снега"
			if bird == Bird.DISTRACTED and _near(BIRD_DROP, 30): return "Подобрать добычу"
			if bird == Bird.RETURNED and _near(861): return "К площади Лицкевича"
		Place.CAMPUS:
			if _near(KIOSK, 37) and not _belyash_talk: return "У беляшной"
			if _near(MAIN_DOOR, 36): return "Во двор главного корпуса"
		Place.COURT:
			if _near(COURT_DOOR, 36):
				return "Показать пропуск" if campus_pass else "Проверить дверь"
			if campus_pass:
				return ""
			if double.phase == DOUBLE.Phase.WAIT:
				if _duel_started and (_near(COURT_RETRY, 36) or _near(BENCH)):
					return "Повторить попытку"
				if _near(BENCH): return "Поговорить"
			if double.phase == DOUBLE.Phase.DEMO and double.demo_ready and _near(BENCH, 105): return "Начать испытание"
			if double.phase == DOUBLE.Phase.ICE and not double.ice_released and _near(446): return "Набрать снега"
			if double.phase == DOUBLE.Phase.WON and not campus_pass and _near(double.pass_x, 32):
				return "Поднять пропуск"
	return ""


func _alternative() -> String:
	if place == Place.BUS and ride == Ride.INSPECT and _ticket_shown and _near(CONTROLLER_STOP, 44) and Progress.wallet_tokens > 0:
		return "Спрятаться"
	return ""


func interact() -> void:
	if _busy or _traveling or _action().is_empty():
		return
	match place:
		Place.BUS: _bus_action()
		Place.REFINERY:
			match bird:
				Bird.THIEF: _refill()
				Bird.DISTRACTED: _recover_bird_loot()
				Bird.RETURNED: _travel(Place.NEFTE, 90)
		Place.CAMPUS:
			if _near(KIOSK, 37):
				_belyash_talk = true
				_say([["Студентка", "За беляшами? Я за вами. Успеем до пары."],
					["Гена", "Я пока даже корпус ищу."],
					["Студентка", "Главный вход дальше по тротуару. Внутри справа лестница."]])
			else:
				_continue_route()
		Place.COURT:
			if _near(COURT_DOOR, 36):
				if campus_pass:
					_enter_building()
				else:
					_say([["Гена", "Дверь закрыта. Нужен мой пропуск."]])
				return
			match double.phase:
				DOUBLE.Phase.WAIT:
					if _duel_started: _start_duel()
					else: _meet_double()
				DOUBLE.Phase.DEMO: _start_duel()
				DOUBLE.Phase.ICE: _refill()
				DOUBLE.Phase.WON: _take_campus_pass()


func _enter_building() -> void:
	_traveling = true
	_release()
	player.set_physics_process(false)
	_sound(&"doors")
	var doors: Tween = create_tween()
	doors.tween_property(self, ^"door_open", 1.0, 0.32)
	await doors.finished
	_travel(Place.LOBBY, 110)


func alternate() -> void:
	if _busy or _traveling or _alternative().is_empty():
		return
	_begin_evasion()


func _bus_action() -> void:
	match ride:
		Ride.SEAT:
			_ride_phase(Ride.HOLD, "Подойди к поручню и держись")
		Ride.HOLD:
			held_rail = true
			_sound(&"brake")
			_ride_phase(Ride.APPROACH, "Контролёр идёт по салону")
		Ride.INSPECT:
			if not _ticket_shown:
				_ticket_shown = true
				await _say([["Гена", "У меня билет. Вот."],
					["Контролёр", "Это до Петербурга. А вы пока до задней площадки доехали."]])
				goal = "Жетон или укрытие среди пассажиров"
				return
			if Progress.wallet_tokens > 0:
				Progress.wallet_tokens -= 1
				SaveStore.save()
				paid_fare = true
				_finish_inspection()
			else:
				_begin_evasion()
		Ride.EVADE:
			hidden_count += 1
			ride_age = 0.0
			if hidden_count >= RIDER_SHELTERS.size():
				_finish_inspection()
			else:
				_sound(&"doors")
				goal = "Пассажиры пересели · найди следующую группу"
		Ride.REQUEST:
			_ride_phase(Ride.PHANTOM, "Двери закрыты")
			_sound(&"doors")
		Ride.ARRIVED: _travel(Place.REFINERY, 472)


func _ride_phase(next: Ride, objective: String) -> void:
	ride = next
	ride_age = 0
	bus_braking = false
	goal = objective


func shelter_x() -> float:
	return RIDER_SHELTERS[clampi(hidden_count, 0, RIDER_SHELTERS.size() - 1)]


func _begin_evasion() -> void:
	hidden_count = 0
	_ride_phase(Ride.EVADE, "Укройся за подсвеченными пассажирами")


func _finish_inspection() -> void:
	_ride_phase(Ride.REQUEST, "Технический университет · нажми кнопку выхода")
	await _say([["Гена", "У Галины Петровны так легко бы не отделался."]])


func _ride_tick(delta: float) -> void:
	ride_age += delta
	if ride < Ride.PHANTOM:
		bus_window_offset += delta * 24.0
	scene_bump = move_toward(scene_bump, 0.0, delta * 18)
	controller_moving = false
	match ride:
		Ride.HOLD:
			if ride_age >= STAND_TIME and not player.visible:
				player.show()
				player.set_physics_process(true)
				$TouchControls.set_movement_visible(true)
			if not bus_braking and ride_age >= 0.9 and ride_age < 2.7:
				bus_braking = true
				UiRouter._probe_transition("bus_braking", scene_file_path)
				_sound(&"bell")
				goal = "Торможение! Держись за поручень"
			if bus_braking and ride_age > 2.7:
				bus_braking = false
				scene_bump = 5.0
				player.velocity.x = 108.0
				player.knockback_timer = 0.14
				_sound(&"brake")
				goal = "Не удержался · −1 жизнь"
				GameState.lose_life()
		Ride.APPROACH:
			_walk_controller(CONTROLLER_STOP, CONTROLLER_SPEED, delta)
			if controller_x == CONTROLLER_STOP:
				_ride_phase(Ride.INSPECT, "Покажи билет контролёру" if not _ticket_shown else "Жетон или укрытие среди пассажиров")
		Ride.EVADE:
			_walk_controller(player.position.x, 49.0, delta)
			if ride_age > 5.8 or (ride_age > 2.4 and absf(controller_x - player.position.x) < 16):
				bus_retries += 1
				_move(334)
				_ride_phase(Ride.APPROACH, "Попробуй снова · укрывайся при смене пассажиров")
				_say([["Контролёр", "Молодой человек, вы куда?"]])
		Ride.REQUEST:
			_walk_controller(CONTROLLER_OFFSCREEN, CONTROLLER_SPEED, delta)
		Ride.PHANTOM:
			_walk_controller(CONTROLLER_OFFSCREEN, CONTROLLER_SPEED, delta)
			var progress: float = smoothstep(BUS_BRAKE_AT, BUS_STOP_AT, ride_age)
			bus_window_offset += delta * lerpf(42.0, 0.0, progress)
			bus_approach_offset = 105.0 * (1.0 - progress)
			if ride_age >= BUS_BRAKE_AT and not bus_braking:
				bus_braking = true
				_sound(&"brake")
			if ride_age >= BUS_STOP_AT:
				if bus_door == 0.0:
					_sound(&"doors")
				bus_door = smoothstep(BUS_STOP_AT, BUS_STOP_AT + BUS_DOOR_TIME, ride_age)
			if ride_age >= 1.05:
				left_reflection = true
			if bus_door >= 1.0:
				_ride_phase(Ride.ARRIVED, "Омский НПЗ · выход")
				_sound(&"bell")
				_say([["Гена", "А Политех мы проехали?"], ["Водитель", "Проехали. Вы же там вышли."]])


func _walk_controller(target: float, speed: float, delta: float) -> void:
	var next: float = move_toward(controller_x, target, speed * delta)
	var step: float = next - controller_x
	if step != 0.0:
		controller_facing = signf(step)
		controller_stride += absf(step)
		controller_moving = true
	controller_x = next


func bus_display() -> String:
	match ride:
		Ride.REQUEST: return "Технический университет"
		Ride.PHANTOM:
			if ride_age < 0.75: return "Технический университет"
			if ride_age < 1.85: return "КДЦ «Кристалл»"
			return "Следующая остановка|Омский нефтеперерабатывающий завод"
		Ride.ARRIVED: return "Омский нефтеперерабатывающий завод"
	return "73  →  Стрельникова"


func _start_bird() -> void:
	if bird != Bird.WAIT:
		return
	_coin_held = Progress.hold_token()
	stole_coin = _coin_held
	bird = Bird.THIEF
	bird_age = 0
	snow = 3
	_sound(&"magpie")
	goal = "Сбоку от навеса жестянка · отвлеки сороку снежком"
	_say([["Гена", "Мой жетон!" if stole_coin else "Эй! Это уголок моего билета."]])


func _refill() -> void:
	snow = 3
	Sfx.play(&"ui_tick")


func throw_snowball() -> void:
	if _busy or _traveling or not _throw.visible or snow < 1 or not shot.is_empty():
		return
	var start: Vector2 = player.position + Vector2(player.facing * 8, -11)
	var mark: Vector2 = BIRD_TIN if place == Place.REFINERY else double.ICE_TARGET
	var hit: bool = absf(mark.x - start.x) <= 140 and (mark.x - start.x) * player.facing >= -8
	shot = {"age": 0.0, "start": start, "end": mark if hit else start + Vector2(player.facing * 137, 17), "hit": hit}
	snow -= 1
	Sfx.play(&"jump")


func snowball_position() -> Vector2:
	var t: float = clampf(float(shot.age) / 0.42, 0.0, 1.0)
	return (shot.start as Vector2).lerp(shot.end, t) - Vector2(0, 24 * sin(PI * t))


func _advance_shot(delta: float) -> void:
	if shot.is_empty():
		return
	shot.age += delta
	if shot.age < 0.42:
		return
	var hit: bool = shot.hit
	shot.clear()
	if not hit:
		if place == Place.COURT:
			_update_duel_goal()
		return
	if place == Place.REFINERY and bird == Bird.THIEF:
		bird = Bird.DISTRACTED
		bird_age = 0.0
		_sound(&"tin")
		goal = "Подбери добычу у навеса"
	elif place == Place.COURT:
		double.release_ice()
		_sound(&"tin")
		_update_duel_goal()


func _recover_bird_loot() -> void:
	if bird != Bird.DISTRACTED:
		return
	bird = Bird.RETURNED
	bird_recoveries += 1
	_return_bird_coin()
	Sfx.play(&"token")
	await _say([["Гена", "Жетон снова у меня." if stole_coin else "Приложу уголок к билету. Всё на месте."],
		["Телефон", "Пешком: Нефтезаводская → проспект Мира → ОмГТУ."]])
	goal = "Телефон · пешком через Нефтезаводскую и Мира"


func _return_bird_coin() -> void:
	if _coin_held:
		_coin_held = false
		Progress.return_held_token()


func _meet_double() -> void:
	_duel_intro_seen = true
	await _say([["Двойник", "Ты долго. Я уже отметился за тебя на вахте."],
		["Гена", "Это мой пропуск. Ты кто?"],
		["Двойник", "Тот, кто однажды тоже собрался на поезд. Давай билет сюда. Я и без него знаю, чем вечер кончится."],
		["Гена", "У тебя на рюкзаке мой шов. И в автобусе в окне был ты."],
		["Двойник", "Ключи взял? Маме я скажу, что после пар домой. Как всегда."],
		["Гена", "Билет останется у меня. И маме я позвоню сам. Верни пропуск."]] + DUEL_HINTS)
	double.demonstrate()
	goal = "Пройдись и подпрыгни · дождись, пока Двойник повторит"
	_update_buttons()


func _start_duel() -> void:
	_duel_started = true
	double.begin()
	_move(444)
	snow = 3
	_on_double_changed()


func _on_double_changed() -> void:
	_update_duel_goal()
	if double.phase == DOUBLE.Phase.WON:
		goal = "Двойник выронил пропуск · нажми «Поднять пропуск» рядом с ним"
		Sfx.play(&"ui_success")
	if double.phase >= DOUBLE.Phase.COFFEE:
		_hud.set_boss_meter("Двойник", maxi(0, int(DOUBLE.Phase.WON) - int(double.phase)), 3)
	_update_buttons()


func _update_duel_goal() -> void:
	match double.phase:
		DOUBLE.Phase.COFFEE:
			if player.position.x >= DOUBLE.COFFEE_MARK - 19.0:
				goal = "У метки сразу поверни влево. Двойник сам наступит на кофе"
			else:
				goal = "Беги вправо до жёлтой метки перед пятном кофе"
		DOUBLE.Phase.ICE:
			if double.ice_released:
				goal = "Остановись у жёлтой метки передо льдом и дождись Двойника"
			elif not shot.is_empty():
				goal = "Дождись, пока снежок долетит до наледи"
			elif snow == 0:
				goal = "Вернись влево к сугробу и нажми «Набрать снега»"
			elif player.position.x < 590.0:
				goal = "Подойди справа от лавочки поближе к висящей наледи"
			elif player.position.x > DOUBLE.ICE_TARGET.x:
				goal = "Вернись влево за наледь и повернись к ней лицом"
			else:
				goal = "Повернись вправо к наледи и нажми «Снежок %d»" % snow
		DOUBLE.Phase.BOARD:
			var jump := "↑ на стике"
			if not OS.has_feature("mobile"):
				jump = "Пробел"
			elif Settings.separate_jump_button:
				jump = "кнопку ↑"
			goal = "Беги вправо и нажми %s. Отпусти движение у метки перед доской" % jump


func _duel_failure_reason() -> String:
	match double.phase:
		DOUBLE.Phase.COFFEE: return "Ты забежал на пятно кофе. Поверни влево у жёлтой метки."
		DOUBLE.Phase.ICE: return "Ты наступил на лёд. Остановись у жёлтой метки и подожди."
		_: return "Ты приземлился слишком далеко. Отпусти стик у метки перед доской."


func _take_campus_pass() -> void:
	campus_pass = true
	_checkpoint(double.pass_x)
	goal = "Покажи пропуск у двери"
	await _say([["Гена", "Мой пропуск. А билет всё ещё в кармане."],
		["Гена", "До поезда ещё есть время. Сначала зайду на пары."]])


func _life_lost() -> void:
	if GameState.lives == 0 and place >= Place.NEFTE and not complete:
		GameState.reset_lives()
		_retry_walk.call_deferred()


func _retry_walk() -> void:
	GameState.score = _score_checkpoint
	GameState.score_changed.emit(GameState.score)
	_restore_checkpoint(_checkpoint_place, _checkpoint_x)


func restart_checkpoint() -> Dictionary:
	if place != _checkpoint_place:
		return {}
	if not campus_pass and place not in [Place.MIRA_GLIDE, Place.MIRA_FLIGHT, Place.COURT]:
		return {}
	return {"checkpoint_place": place, "checkpoint_x": _checkpoint_x, "campus_pass": campus_pass,
		"duel_started": _duel_started, "duel_intro_seen": _duel_intro_seen}


func _restore_checkpoint(at_place: Place, x: float) -> void:
	_set_place(at_place, x)
	_checkpoint(x)
	if at_place == Place.COURT and not campus_pass:
		if _duel_started:
			_retry_duel.call_deferred()
		elif _duel_intro_seen:
			_meet_double.call_deferred()
	elif at_place in [Place.MIRA_GLIDE, Place.MIRA_FLIGHT] and x >= FLIGHT_LANDING:
		_hazards.finish_flight()
		goal = "Продолжай по маршруту"
	_hud.reset_story_hint(true)


func _retry_duel(reason: String = "") -> void:
	UiRouter._probe_transition("double_retry_prepare_start", scene_file_path)
	double.reset()
	_move(COURT_RETRY)
	snow = 3
	shot.clear()
	_hud.set_boss_meter("", 0, 3)
	goal = "Попробуй ещё раз · верни свой пропуск"
	_sound(&"brake")
	var lines: Array = DUEL_HINTS if reason.is_empty() else [
		["Гена", reason + " У сугроба нажми «Повторить попытку»."],
	]
	await _say(lines)
	goal = "Нажми «Повторить попытку» и добеги до метки перед кофе"
	_hud.reset_story_hint(true)


func _finish() -> void:
	if complete:
		return
	complete = true
	var active_bonuses: Dictionary = GameState.bonuses.duplicate()
	GameState.finish_level(level_path)
	goal = "Глава «Двойник» пройдена"
	if ResourceLoader.exists(Levels.CHAPTER_THREE):
		GameState.chapter_handoff = {"path": Levels.CHAPTER_THREE, "position": player.position,
			"facing": player.facing, "bonuses": active_bonuses, "pass": campus_pass}
		GameState.change_level(Levels.CHAPTER_THREE)
	else:
		GameState.enter_untimed_play()
