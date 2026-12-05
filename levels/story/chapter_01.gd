extends "res://levels/template/level.gd"

const JVCR := preload("res://levels/story/jvcr_decals.gd")
const TEXT = preload("res://levels/story/chapter_text.gd")
const TALK = preload("res://levels/story/chapter_dialogue.gd")
const CUES = preload("res://levels/story/story_cues.gd")
const ART = preload("res://levels/story/chkalovsk_view.gd")
const PURSUER = preload("res://levels/story/chkalovsk_pursuer.gd")
const COURSE: GDScript = preload("res://levels/story/chkalovsk_course.gd")
const RUSSO: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const FLOOR_Y: float = 296.0
const ROAD_CLEARANCE: float = 8.0
const ROCKET_TOP: float = -10.0
const COURTYARD_CAR_ORIGIN: Vector2 = Vector2(304, FLOOR_Y)
const COURTYARD_CAR_HULL: PackedVector2Array = [
	Vector2(0, -6), Vector2(0, -20), Vector2(17, -26), Vector2(27, -38),
	Vector2(55, -38), Vector2(67, -29), Vector2(84, -24), Vector2(84, -6),
]
const BUS_DOOR: float = 700.0
const MAX_SNOW: int = 3
const TOKEN_SCENE: PackedScene = preload("res://objects/pickups/token.tscn")
const STOP_NAME: String = "Кинотеатр Космос"
const WALL_ENTRANCE: int = 690
const ALLEY_ENTRANCE: int = 171
const BRANCH_EXIT: int = 77
const WALL_FAR_EXIT: int = 1450

enum Place { ROOM, COURT, KOSMOS, GARAGES, CAFE, PRIVATE, VALYA, STOP, BUS, LETOV, DEAD_END, PASSAGE }
enum Battle { LOGS, AXE, PIES, WON }

const SIDE_TOKENS: Dictionary = {
	Place.LETOV: {"wall_near": Vector2(258, 280), "wall_center": Vector2(724, 274), "wall_end": Vector2(1330, 280)},
	Place.DEAD_END: {"alley_near": Vector2(243, 280), "alley_drift": Vector2(464, 266), "alley_end": Vector2(583, 280)},
}
const WIDTHS: Dictionary = {Place.ROOM: 640, Place.COURT: 1010, Place.KOSMOS: 920,
	Place.GARAGES: 1320, Place.CAFE: 640, Place.PRIVATE: 1000, Place.VALYA: 900,
	Place.STOP: 900, Place.BUS: 640, Place.LETOV: 1512, Place.DEAD_END: 640, Place.PASSAGE: COURSE.WIDTH}
const LABELS: Dictionary = {Place.ROOM: "Белые ночи", Place.COURT: "Улица Петра Осминина",
	Place.KOSMOS: "Космический проспект", Place.GARAGES: "Гаражные ряды",
	Place.CAFE: "В любое время", Place.PRIVATE: "За синим забором", Place.VALYA: "Двор бабы Вали",
	Place.STOP: STOP_NAME, Place.BUS: "Автобус № 73",
	Place.LETOV: "1-я Индустриальная · стена Летова", Place.DEAD_END: "Гаражный тупик", Place.PASSAGE: "Проходные дворы"}

const COURSE_DESTINATIONS: Array[int] = [Place.KOSMOS, Place.GARAGES, Place.PRIVATE, Place.VALYA, Place.STOP]
const COURSE_ARRIVALS: Array[float] = [87.0, 95.0, 86.0, 97.0, 88.0]
var course_id: int = 0
var course_tokens: int = 0
var _course_collected: Dictionary = {}
var _course: Node2D

var place: Place = Place.ROOM
var battle: Battle = Battle.LOGS
var keys_taken: bool = false
var backpack: bool = false
var ticket_seen: bool = false
var morning_done: bool = false
var pigeon_arrived: bool = false
var chase: bool = false
var _chase_countdown: Label
var _countdown_left := 0.0
var chase_retries: int = 0
var vityok: PURSUER
var coffee_token: bool = false
var snow: int = 0
var bucket_hit: bool = false
var tin_hit: bool = false
var ice_hit: bool = false
var boss_ice_hit: bool = false
var returned_logs: int = 0
var carrying_log: bool = false
var pie_eaten: bool = false
var reward_given: bool = false
var reflection_delay: float = 0.0
var hero_turned: bool = false
var reflection_turned: bool = false
var keys_jingled: bool = false
var cassette_seen: bool = false
var syringes_seen: bool = false

var _clock: float = 0.0
var _chapter_time: float = 0.0
var _shot: Dictionary = {}
var _logs: Array[float] = []
var _log_time: float = 0.0
var _slow: float = 0.0
var _safe: float = 0.0
var _transition: bool = false
var _busy: bool = false
var _finishing: bool = false
var _obstacles: Node2D
var _pickups: Node2D
var _collected_side_tokens: Dictionary = {}
var _street_decor: ART
var _street_decor_age := 0.0
var _art: Node2D
var _label: Label
var _heading: Label
var _heading_info: Label
var _heading_tween: Tween
var _goal_tween: Tween
var _command: GameButton
var _throw: GameButton
var _curtain: ColorRect
var _screen: CanvasLayer
var _dialogue: TALK
var _audio: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _track: String = ""
var _goal: String = "":
	set(value):
		if _goal != value:
			_goal = value
			if is_instance_valid(_hud):
				_hud.reset_story_hint()
var _shown_action := ""
var _shown_snow := -1
var _normal_speed: float
var _penguin_passed: bool = false
var _snow_lesson_seen: bool = false


func _ready() -> void:
	for x: int in 84:
		ground.set_cell(Vector2i(x, 19), 0, Vector2i(1, 1))
	ground.hide()
	ground.collision_enabled = false
	super()
	$Background/Far.hide()
	$Background/Near.hide()
	$Background/Sky/GroundBackdrop.hide()
	_hud.set_timer_allowed(false)
	GameState.level_time = 0
	_normal_speed = player.speed
	GameState.life_lost.connect(_on_life_lost)
	_obstacles = Node2D.new()
	add_child(_obstacles)
	_pickups = Node2D.new()
	add_child(_pickups)
	vityok = PURSUER.new()
	vityok.target = player
	add_child(vityok)
	_art = ART.new()
	_art.chapter = self
	_art.z_index = -2
	add_child(_art)
	_street_decor = ART.new()
	_street_decor.chapter = self
	_street_decor.street_decor_only = true
	_street_decor.z_index = _art.z_index
	add_child(_street_decor)
	Settings.graphics_changed.connect(_refresh_street_decor)
	_build_controls()
	_hud.bind_story_hint(player, _story_hint_target)
	_audio = _make_audio(-6)
	_ambience = _make_audio(-10)
	_set_place(Place.ROOM, 192)
	SafeArea.watch(self, _frame_place)
	Settings.changed.connect(_frame_place)


func _make_audio(volume: float) -> AudioStreamPlayer:
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.bus = &"SFX"
	voice.volume_db = volume
	add_child(voice)
	return voice


func _play_sound(kind: StringName, ambience: bool = false) -> void:
	var channel: AudioStreamPlayer = _ambience if ambience else _audio
	channel.stream = CUES.chapter(kind)
	channel.play()


func _build_controls() -> void:
	_screen = CanvasLayer.new()
	_screen.layer = 12
	add_child(_screen)
	_heading = _story_label(23, UiTokens.WHITE)
	_heading.name = "LocationHeading"
	_heading_info = _story_label(11, UiTokens.WHITE)
	_label = _story_label(13, UiTokens.WHITE)
	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.name = "StoryActions"
	buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(buttons)
	_command = _button("Interact", KEY_E, interact, buttons)
	_throw = _button("Throw", KEY_F, throw_snowball, buttons)
	_throw.text = "Снежок"
	_curtain = ColorRect.new()
	_curtain.color = Color("1b212a")
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.hide()
	_screen.add_child(_curtain)
	_chase_countdown = Label.new()
	_chase_countdown.name = "ChaseCountdown"
	_chase_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chase_countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chase_countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chase_countdown.add_theme_font_override(&"font", RUSSO)
	_chase_countdown.add_theme_font_size_override(&"font_size", 88)
	_screen.add_child(_chase_countdown)
	_chase_countdown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chase_countdown.hide()
	$TouchControls.bind_story_actions(buttons, _command, [_throw])
	SafeArea.watch(_screen, _safe_area)


func _story_label(points: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", RUSSO)
	label.add_theme_font_size_override(&"font_size", points)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", UiTokens.INK)
	label.add_theme_constant_override(&"outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_screen.add_child(label)
	return label


func _safe_area() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	for label: Label in [_heading, _heading_info, _label]:
		label.offset_left = insets.x + 10
		label.offset_right = -insets.z - 10
	_heading.offset_top = insets.y + 44
	_heading_info.offset_top = insets.y + 73
	_label.offset_top = insets.y + 46


func _button(node_name: String, code: Key, callback: Callable, host: Node) -> GameButton:
	var button: GameButton = GameButton.new()
	button.name = node_name
	button.theme = preload("res://ui/theme/game_theme.tres")
	button.size_preset = GameButton.Size.SMALL
	button.variant = GameButton.Variant.SECONDARY
	button.focus_mode = Control.FOCUS_NONE
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = code
	button.shortcut = Shortcut.new()
	button.shortcut.events = [key]
	button.pressed.connect(callback)
	host.add_child(button)
	return button


func _set_place(next: Place, x: float) -> void:
	_hud.reset_story_hint()
	if next != Place.GARAGES and place == Place.GARAGES:
		chase = false
		vityok.active = false
	if _countdown_left > 0.0:
		_finish_countdown()
	var previous: Place = place
	place = next
	if place == Place.BUS:
		UiRouter.prepare_stage(self, Levels.CHAPTER_TWO, "PackedScene")
	elif previous == Place.BUS:
		UiRouter.clear_stage()
	_clock = 0
	_shot.clear()
	for child: Node in _obstacles.get_children():
		_obstacles.remove_child(child)
		child.queue_free()
	var width: float = float(WIDTHS[place])
	if place == Place.PASSAGE:
		_course = COURSE.new()
		_course.set("route", course_id)
		_course.set("hero", player)
		_course.set("collected", _course_collected)
		_course.connect("checkpoint_reached", _course_checkpoint)
		_course.connect("token_collected", _course_token)
		_obstacles.add_child(_course)
	else:
		_solid(Rect2(0, FLOOR_Y, width, 180))
	_solid(Rect2(-24, -240, 24, 700))
	_solid(Rect2(width, -240, 24, 700))
	match place:
		Place.COURT:
			_add_courtyard_car_collision()
			_solid(Rect2(474, 278, 48, 18))
			_solid(Rect2(637, 281, 30, 15))
			_solid(Rect2(667, 266, 52, 30))
			_solid(Rect2(719, 281, 30, 15))
		Place.GARAGES:
			_solid(Rect2(451, 274, 72, 22))
			_solid(Rect2(678, 267, 49, 29))
			_solid(Rect2(965, 278, 32, 18))
		Place.PRIVATE:
			_solid(Rect2(897, 174, 16, 122), &"IceGate")
		Place.VALYA:
			if battle < Battle.PIES:
				_solid(Rect2(810, 173, 16, 123), &"IceGate")
	camera.reset_smoothing()
	_frame_place()
	_move_to(x)
	_update_music(previous)
	if place == Place.PASSAGE or previous == Place.PASSAGE:
		GameState.set_checkpoint(player.global_position)
	if place == Place.PASSAGE and GameState.lives < GameState.MAX_LIVES:
		GameState.reset_lives()
	_spawn_side_tokens()
	player.visible = place != Place.BUS
	$TouchControls.set_movement_visible(player.visible)
	JVCR.place_on(_art, Levels.CHAPTER_ONE, StringName(Place.keys()[place]))
	if place == Place.PASSAGE:
		JVCR.place_on(_course, Levels.CHAPTER_ONE, StringName("PASSAGE%d" % course_id))
	_show_location()
	_art.queue_redraw()
	_refresh_street_decor()


## Войти в следующий платформенный переход сюжетного маршрута.
func _update_music(previous: Place) -> void:
	var track: StringName = &""
	if place in [Place.COURT, Place.KOSMOS, Place.GARAGES, Place.PRIVATE, Place.VALYA,
			Place.STOP, Place.PASSAGE, Place.DEAD_END]:
		track = &"chkalovsk"
	if place == Place.BUS:
		Sfx.music.zone(self, &"bus73", player, Vector2(486, 250), 520.0)
	else:
		Sfx.music.zone(self, track)
	Sfx.music.chase(place == Place.GARAGES and chase)
	if previous == Place.CAFE and place != Place.CAFE:
		Sfx.music.remove_speaker(&"coffee")
	if previous == Place.LETOV and place != Place.LETOV:
		Sfx.music.remove_speaker(&"letov", true)
	match place:
		Place.GARAGES: Sfx.music.prepare(&"chase")
		Place.CAFE: Sfx.music.speaker(&"coffee", player, Vector2(392, 200), 310.0)


func _start_course(index: int) -> void:
	course_id = index
	_travel(Place.PASSAGE, COURSE.ENTRY)


func _course_checkpoint(at: Vector2) -> void:
	GameState.set_checkpoint(at)
	if GameState.lives < GameState.MAX_LIVES:
		GameState.reset_lives()
	Sfx.play(&"checkpoint")
	_goal = "Чекпоинт · дальше к выходу →"


func _course_token(_id: String) -> void:
	course_tokens += 1


func _frame_place() -> void:
	var top: int = -90 if place == Place.KOSMOS else -25
	var bottom: int = 375
	var magnification: float = 1.0
	if place != Place.BUS:
		var inset: float = SafeArea.viewport_insets(get_viewport()).w
		var clearance: float = inset + UiTokens.TOUCH_MARGIN \
			+ UiTokens.TOUCH_HEIGHT * Settings.touch_scale * UiTokens.TOUCH_SCALE_BOOST + ROAD_CLEARANCE
		# У «Космоса» оставляем в кадре ракету целиком вместе с дорогой.
		if place == Place.KOSMOS:
			var height: float = get_viewport_rect().size.y
			magnification = clampf((height - clearance - ROAD_CLEARANCE) / (FLOOR_Y - ROCKET_TOP), 0.5, 1.0)
		bottom = maxi(bottom, ceili(FLOOR_Y + clearance / magnification))
	camera.zoom = Vector2.ONE * magnification
	camera.frame_world(Rect2i(0, top, int(WIDTHS[place]), bottom - top))
	_art.queue_redraw()


func _spawn_side_tokens() -> void:
	for child: Node in _pickups.get_children():
		_pickups.remove_child(child)
		child.queue_free()
	var tokens: Dictionary = SIDE_TOKENS.get(place, {})
	for id: String in tokens:
		if _collected_side_tokens.has(id):
			continue
		var token: Area2D = TOKEN_SCENE.instantiate()
		token.position = tokens[id]
		token.set(&"bob_height", 3.0)
		token.get_node(^"Coin").scale = Vector2(0.75, 0.75)
		token.picked_up.connect(_remember_side_token.bind(id))
		_pickups.add_child(token)


func _remember_side_token(id: String) -> void:
	_collected_side_tokens[id] = true


func _add_courtyard_car_collision() -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.position = COURTYARD_CAR_ORIGIN
	body.collision_mask = 0
	var collision: CollisionPolygon2D = CollisionPolygon2D.new()
	collision.polygon = COURTYARD_CAR_HULL
	body.add_child(collision)
	_obstacles.add_child(body)


func _solid(bounds: Rect2, id: StringName = &"") -> void:
	var body: StaticBody2D = StaticBody2D.new()
	if not id.is_empty():
		body.name = id
	body.collision_mask = 0
	body.position = bounds.get_center()
	var collision: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = bounds.size
	collision.shape = shape
	body.add_child(collision)
	_obstacles.add_child(body)


func _unbolt() -> void:
	var gate: StaticBody2D = _obstacles.get_node_or_null("IceGate")
	if gate != null:
		gate.queue_free()


func _move_to(x: float) -> void:
	player.position = Vector2(x, FLOOR_Y - 12.2)
	player.velocity = Vector2.ZERO
	player.knockback_timer = 0
	camera.snap_to_player()


func _travel(next: Place, x: float) -> void:
	if _transition:
		return
	_transition = true
	_hud.reset_story_hint()
	_clear_input()
	player.set_physics_process(false)
	_curtain.show()
	_curtain.modulate.a = 0
	var change: Tween = create_tween()
	change.tween_property(_curtain, "modulate:a", 1.0, 0.17)
	change.tween_callback(_set_place.bind(next, x))
	change.tween_property(_curtain, "modulate:a", 0.0, 0.22)
	await change.finished
	_transition = false
	_curtain.hide()
	player.set_physics_process(true)
	match next:
		Place.CAFE:
			GameState.set_checkpoint(player.global_position)
			Sfx.play(&"checkpoint")
			_say(TEXT.CAFE)
		Place.VALYA:
			_logs.clear()
			_log_time = 1.15
			_safe = 1.15
			GameState.set_checkpoint(player.global_position)
			_say(TEXT.VALYA)
		Place.STOP:
			GameState.set_checkpoint(player.global_position)
		Place.BUS:
			_start_finale()


func _clear_input() -> void:
	for action: StringName in GameState.MOVE_ACTIONS:
		Input.action_release(action)


func _say(lines: Array) -> void:
	_busy = true
	_hud.reset_story_hint()
	_clear_input()
	player.set_physics_process(false)
	$TouchControls.hide()
	_dialogue = TALK.new()
	_dialogue.play(_screen, lines)
	await _dialogue.finished
	_dialogue = null
	_busy = false
	if not _finishing:
		player.set_physics_process(true)
		$TouchControls.show()


func _process(delta: float) -> void:
	if UiRouter.is_busy():
		return
	if Settings.background_animations or place not in [Place.BUS, Place.PASSAGE]:
		_art.queue_redraw()
	if not _street_decor.visible:
		return
	_street_decor_age += delta / maxf(Engine.time_scale, 0.001)
	var interval := 1.0 / 18.0 if Settings.world_resolution == 0 else 0.0
	if not _street_decor.district_decor_view.encloses(_street_decor_rect().grow(12.0)) or (
			Settings.background_animations and _street_decor_age >= interval):
		_refresh_street_decor()


func _street_decor_rect() -> Rect2:
	var extent := get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - extent * 0.5, extent)


func _refresh_street_decor() -> void:
	_street_decor.visible = place in [Place.KOSMOS, Place.STOP]
	_street_decor_age = 0.0
	_street_decor.district_decor_view = _street_decor_rect().grow(72.0)
	_street_decor.district_decor_clock = _clock
	_street_decor.queue_redraw()


func _physics_process(delta: float) -> void:
	if _countdown_left > 0.0:
		if not UiRouter.is_busy():
			_tick_chase_countdown(delta / Engine.time_scale)
		return
	_clock += delta
	if place == Place.ROOM:
		GameState.level_time = 0
	elif not _busy and not _transition:
		_chapter_time += delta / Engine.time_scale
	if _busy or _transition or _finishing or UiRouter.is_busy():
		_command.hide()
		_throw.hide()
		return
	_safe = maxf(0.0, _safe - delta)
	_slow = maxf(0.0, _slow - delta)
	player.speed = _normal_speed * (0.57 if _slow > 0.0 else 1.0)
	_update_events(delta)
	var options: Array[Dictionary] = _nearby()
	var action: String = "" if options.is_empty() else options[0]["text"]
	if action != _shown_action or _command.visible != not action.is_empty():
		_shown_action = action
		_command.visible = not action.is_empty()
		if _command.visible:
			_command.text = action + (" · E" if not OS.has_feature("mobile") else "")
	var throwing := place == Place.PRIVATE or (place == Place.VALYA and battle == Battle.AXE)
	if _throw.visible != throwing:
		_throw.visible = throwing
	if throwing and snow != _shown_snow:
		_shown_snow = snow
		_throw.text = "Снежок %d / 3%s" % [snow, " · F" if not OS.has_feature("mobile") else ""]
	var disabled := snow == 0 or not _shot.is_empty()
	if _throw.disabled != disabled:
		_throw.disabled = disabled
	if _goal != _label.text:
		_show_goal()


func _show_location() -> void:
	_goal = _place_goal()
	if _heading_tween != null:
		_heading_tween.kill()
	if _goal_tween != null:
		_goal_tween.kill()
	_label.hide()
	_heading.text = LABELS[place]
	if place == Place.PASSAGE:
		_heading.text = COURSE.TITLES[course_id]
	match place:
		Place.ROOM: _heading_info.text = "Чкаловский посёлок · утро"
		Place.COURT: _heading_info.text = "Двор дома № 5 · ул. Петра Осминина"
		Place.STOP: _heading_info.text = "Автобус № 73 · в сторону Стрельникова"
		_: _heading_info.text = ""
	_heading.show()
	_heading_info.show()
	_heading.modulate.a = 1
	_heading_info.modulate.a = 1
	_heading_tween = create_tween()
	_heading_tween.tween_interval(2.8)
	_heading_tween.tween_property(_heading, "modulate:a", 0.0, 0.35)
	_heading_tween.parallel().tween_property(_heading_info, "modulate:a", 0.0, 0.35)
	_heading_tween.tween_callback(_hide_location)


func _hide_location() -> void:
	_heading.hide()
	_heading_info.hide()
	_show_goal()


func _show_goal() -> void:
	if _heading.visible or _countdown_left > 0.0:
		return
	if _goal_tween != null:
		_goal_tween.kill()
	_label.text = _goal
	_label.visible = not _goal.is_empty()
	_label.modulate.a = 1
	_goal_tween = create_tween()
	_goal_tween.tween_interval(4.5)
	_goal_tween.tween_property(_label, "modulate:a", 0.0, 0.3)
	_goal_tween.tween_callback(_label.hide)


func _place_goal() -> String:
	if place == Place.PASSAGE:
		return COURSE.GOALS[course_id]
	match place:
		Place.ROOM: return "Возьми рюкзак"
		Place.COURT: return "Добраться до Политеха"
		Place.KOSMOS: return "Иди вдоль проспекта"
		Place.GARAGES: return "Мимо гаражей"
		Place.CAFE: return "Найди боковую дверь"
		Place.PRIVATE: return "Найди проход за синим забором"
		Place.VALYA: return "Два полена обратно в поленницу"
		Place.STOP: return "Сядь в автобус № 73"
		Place.BUS: return ""
		_: return "Осмотрись или вернись на маршрут"


func _offer(options: Array[Dictionary], x: float, radius: float, id: String, label: String) -> void:
	var distance: float = absf(player.position.x - x)
	if distance <= radius:
		options.append({"id": id, "text": label, "distance": distance})


func _nearby() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	match place:
		Place.PASSAGE:
			_offer(options, COURSE.EXIT, 44, "course_exit", "Дальше по маршруту")
		Place.ROOM:
			_offer(options, 250, 48, "backpack", "Взять рюкзак") if not backpack else null
			_offer(options, 345, 44, "ticket", "Осмотреть билет")
			if morning_done and not keys_taken:
				_offer(options, 497, 36, "keys", "Взять ключи")
			_offer(options, 575, 44, "leave_room", "Выйти")
		Place.COURT:
			_offer(options, 952, 50, "avenue", "На Космический проспект")
		Place.KOSMOS:
			_offer(options, 370, 57, "rocket", "Осмотреть ракету")
			_offer(options, WALL_ENTRANCE, 34, "letov", "К стене Летова")
			_offer(options, 855, 45, "garages", "К гаражам")
		Place.GARAGES:
			if not chase:
				_offer(options, ALLEY_ENTRANCE, 32, "tupik", "В гаражный тупик")
				_offer(options, 284, 56, "vityok", "Поговорить")
		Place.CAFE:
			if not coffee_token:
				_offer(options, 339, 34, "token", "Взять жетон")
			_offer(options, 570, 48, "private", "В боковую дверь")
		Place.PRIVATE:
			_offer(options, 223, 48, "snow", "Снежки")
			_offer(options, 783, 35, "refill", "Пополнить снежки")
			if ice_hit:
				_offer(options, 930, 48, "valya", "Войти во двор")
		Place.VALYA:
			if battle == Battle.LOGS:
				if carrying_log:
					_offer(options, 397, 34, "log", "Положить в поленницу")
				elif returned_logs == 0:
					_offer(options, 318, 35, "take_log", "Поднять полено")
				elif returned_logs == 1:
					_offer(options, 511, 35, "take_log", "Поднять полено")
			elif battle == Battle.AXE:
				_offer(options, 576, 43, "refill", "Пополнить снежки")
			elif battle == Battle.PIES:
				if not pie_eaten:
					_offer(options, 644, 39, "pie", "Съесть пирожок")
				_offer(options, 810, 50, "reward", "Подойти к калитке")
			elif battle == Battle.WON:
				_offer(options, 855, 50, "stop", "К автобусной остановке")
		Place.STOP:
			_offer(options, BUS_DOOR, 48, "board", "Сесть в автобус")
		Place.LETOV:
			_offer(options, BRANCH_EXIT, 54, "back_to_avenue", "На Космический проспект")
			_offer(options, WALL_FAR_EXIT, 48, "back_to_avenue", "На Космический проспект")
			_offer(options, 388, 52, "cassette", "Осмотреть кассету")
			_offer(options, 515, 44, "broken", "Осмотреть ключ")
		Place.DEAD_END:
			_offer(options, BRANCH_EXIT, 55, "back_to_garages", "Вернуться к гаражам")
			_offer(options, 388, 49, "syringes", "Осмотреть находку")
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	return options


func _story_hint_target() -> Vector2:
	if _busy or _transition or _finishing or UiRouter.is_busy():
		return Vector2.INF
	var x := INF
	match place:
		Place.ROOM: x = 250.0 if not backpack else (345.0 if not morning_done else (497.0 if not keys_taken else 575.0))
		Place.COURT: x = 614.0 if not _penguin_passed else 952.0
		Place.KOSMOS: x = 855.0
		Place.GARAGES:
			if not chase:
				x = 284.0
		Place.CAFE: x = 570.0
		Place.PRIVATE:
			if ice_hit:
				x = 930.0
			elif snow == 0:
				x = 223.0 if not bucket_hit else 783.0
			else:
				var target: Vector2 = _targets()[0]["pos"]
				x = target.x - 78.0
		Place.VALYA:
			match battle:
				Battle.LOGS: x = 397.0 if carrying_log else (318.0 if returned_logs == 0 else 511.0)
				Battle.AXE: x = 576.0 if snow == 0 else 737.0
				Battle.PIES: x = 810.0 if pie_eaten else 644.0
				Battle.WON: x = 855.0
		Place.STOP: x = BUS_DOOR
		Place.PASSAGE: x = COURSE.EXIT
	if not is_finite(x):
		return Vector2.INF
	return to_global(Vector2(x, FLOOR_Y - 38.0))


func interact() -> void:
	if _busy or _transition or _finishing or UiRouter.is_busy():
		return
	var options: Array[Dictionary] = _nearby()
	if options.is_empty():
		return
	match str(options[0]["id"]):
		"backpack":
			backpack = true
			Sfx.play(&"token")
			await _morning()
		"ticket":
			ticket_seen = true
			_play_sound(&"water", true)
			_step_dream()
			_pigeon_after_dream()
			await _say([["Билет", "Омск → Санкт-Петербург\nСегодня, вечерний поезд."]])
		"keys":
			keys_taken = true
			_play_sound(&"keys")
		"leave_room":
			if backpack:
				_travel(Place.COURT, 94)
			else:
				_say([["Гена", "Рюкзак на стуле. Без него на пары не пойду."]])
		"avenue": _start_course(0)
		"rocket": _say([["Гена", "Вот кому отсюда точно было куда лететь."]])
		"garages": _start_course(1)
		"letov": _travel(Place.LETOV, 90)
		"tupik": _travel(Place.DEAD_END, 95)
		"back_to_avenue": _travel(Place.KOSMOS, WALL_ENTRANCE + 20)
		"back_to_garages": _travel(Place.GARAGES, ALLEY_ENTRANCE + 26)
		"cassette":
			cassette_seen = true
			Sfx.music.speaker(&"letov", player, Vector2(388, 263), 340.0)
			_say([["Кассета", "Чкаловск. Сторона Б"]])
		"broken": _say([["Гена", "Переломленный ключ. Половину снегом занесло."]])
		"syringes":
			syringes_seen = true
			_say([["Гена", "Шприцы. Что внутри — неизвестно. Пойду отсюда."]])
		"vityok":
			await _say(TEXT.VITYOK)
			_begin_chase()
		"token":
			coffee_token = true
			GameState.add_tokens(1)
			Sfx.play(&"token")
		"private": _start_course(2)
		"snow":
			_refill()
			if not _snow_lesson_seen:
				_snow_lesson_seen = true
				_goal = "Попади в ведро и жестянку"
				_say(TEXT.SNOW)
		"refill": _refill()
		"valya": _start_course(3)
		"take_log":
			carrying_log = true
			_goal = "Отнеси полено к поленнице"
		"log": _return_log()
		"pie": _eat_pie()
		"reward": _reward()
		"stop": _start_course(4)
		"course_exit": _travel(COURSE_DESTINATIONS[course_id] as Place, COURSE_ARRIVALS[course_id])
		"board": _travel(Place.BUS, 293)


func _morning() -> void:
	_goal = "Ключи у двери · можно осмотреть билет"
	_pigeon()
	await _say(TEXT.MORNING)
	morning_done = true


func _pigeon() -> void:
	pigeon_arrived = true
	_ambience.stop()
	_play_sound(&"pigeon")
	_art.queue_redraw()


func _pigeon_after_dream() -> void:
	await get_tree().create_timer(1.7, false).timeout
	if place == Place.ROOM and is_instance_valid(_ambience) and _ambience.playing:
		_pigeon()


func _step_dream() -> void:
	for i: int in 3:
		if not _ambience.playing:
			break
		Sfx.play(&"step")
		await get_tree().create_timer(0.47).timeout


func _begin_chase() -> void:
	if place != Place.GARAGES or chase or _countdown_left > 0.0 or UiRouter.is_busy():
		return
	_countdown_left = 4.0
	_busy = true
	_hud.reset_story_hint()
	GameState.timer_held = true
	_move_to(324)
	player.set_physics_process(false)
	vityok.position = Vector2(210, FLOOR_Y)
	vityok.velocity = Vector2.ZERO
	vityok.stride = 0.0
	$TouchControls.set_actions_visible(false)
	_heading.hide()
	_heading_info.hide()
	_label.hide()
	_command.hide()
	_throw.hide()
	_hud.set_chase_countdown(true)
	_chase_countdown.text = "3"
	_chase_countdown.show()


func _tick_chase_countdown(seconds: float) -> void:
	_countdown_left = maxf(0.0, _countdown_left - seconds)
	if _countdown_left > 0.0001:
		var digit := str(ceili(_countdown_left - 0.0001) - 1)
		if _chase_countdown.text != digit:
			_chase_countdown.text = digit
		return
	_finish_countdown(true)
	_start_chase()


func _finish_countdown(keep_direction: bool = false) -> void:
	_countdown_left = 0.0
	GameState.timer_held = false
	_busy = false
	_chase_countdown.hide()
	_hud.set_chase_countdown(false)
	if not keep_direction:
		_clear_input()
	player.set_physics_process(true)
	$TouchControls.set_actions_visible(true)
	$TouchControls.show()


func _start_chase() -> void:
	chase = true
	Sfx.music.chase(true)
	vityok.begin(Vector2(210, FLOOR_Y))
	_goal = "Беги! Прыгай через сугробы и к калитке"


func _update_events(delta: float) -> void:
	var x: float = player.position.x
	if place == Place.COURT and x > 563 and _track.is_empty():
		_track = "shovel"
		_goal = "Пропусти пингвина на картонке"
	if place == Place.COURT and not _penguin_passed and x > 608:
		if penguin_cycle(_clock) < 2.15:
			player.position.x = minf(x, 617)
		else:
			_penguin_passed = true
			_goal = "Мужик с лопатой: «Картонку обратно принеси»"
	if place == Place.COURT and x > 826 and _track != "avenue":
		_track = "avenue"
		_goal = "Космический проспект →"
	if place == Place.GARAGES:
		if chase:
			vityok.tick(delta)
			if vityok.can_catch() and (player.position + Vector2(0, 12)).distance_to(vityok.position) < 21:
				chase = false
				Sfx.music.chase(false)
				vityok.active = false
				chase_retries += 1
				_move_to(257)
				Sfx.play(&"hurt")
				_goal = "Витёк догнал · попробуй снова от лавочки"
				_hud.reset_story_hint(chase_retries >= 2)
			elif x > 1232:
				chase = false
				Sfx.music.chase(false)
				vityok.active = false
				_travel(Place.CAFE, 145)
		elif x > 343:
			_move_to(316)
			_goal = "Витёк у лавочки"
	if place == Place.VALYA and battle == Battle.LOGS:
		_log_time -= delta
		if _log_time <= 0.0:
			_logs.append(779)
			_log_time = 2.25
		for i: int in range(_logs.size() - 1, -1, -1):
			_logs[i] -= delta * 118
			if _logs[i] < 35:
				_logs.remove_at(i)
			elif _safe <= 0 and absf(_logs[i] - x) < 18 and player.position.y > FLOOR_Y - 29:
				player.hit_by_enemy(_logs[i])
				_safe = 1.0
				_logs.remove_at(i)
	if not _shot.is_empty():
		_advance_shot(delta)
	_update_battle_hud()


func penguin_cycle(t: float) -> float:
	return fposmod(t, 7.2)


func _refill() -> void:
	snow = MAX_SNOW
	Sfx.play(&"token")


func _targets() -> Array[Dictionary]:
	if place == Place.PRIVATE:
		var targets: Array[Dictionary] = []
		if not bucket_hit:
			targets.append({"id": "bucket", "pos": Vector2(376, 275)})
		if not tin_hit:
			targets.append({"id": "tin", "pos": Vector2(554, 258)})
		if bucket_hit and tin_hit and not ice_hit:
			targets.append({"id": "ice", "pos": Vector2(898, 246)})
		return targets
	if place == Place.VALYA and battle == Battle.AXE:
		return [{"id": "boss_ice", "pos": Vector2(815, 247)}]
	return []


func throw_snowball() -> void:
	if _busy or _transition or snow <= 0 or not _shot.is_empty() or not _throw.visible:
		return
	var start: Vector2 = player.position + Vector2(player.facing * 10, -12)
	var end: Vector2 = start + Vector2(player.facing * 110, 17)
	var nearest: float = 148
	var id: String = ""
	for target: Dictionary in _targets():
		var distance: float = start.distance_to(target.pos)
		if distance < nearest and (target.pos.x - start.x) * player.facing >= -10:
			nearest = distance
			end = target.pos
			id = target.id
	snow -= 1
	_shot = {"start": start, "end": end, "elapsed": 0.0, "id": id}
	Sfx.play(&"jump")


func snowball_position() -> Vector2:
	var t: float = clampf(float(_shot.elapsed) / 0.42, 0, 1)
	return (_shot.start as Vector2).lerp(_shot.end, t) + Vector2(0, -sin(t * PI) * 28)


func _advance_shot(delta: float) -> void:
	_shot.elapsed += delta
	if _shot.elapsed < 0.42:
		return
	var hit: String = _shot.id
	_shot.clear()
	if hit.is_empty():
		return
	Sfx.play(&"stomp")
	match hit:
		"bucket": bucket_hit = true
		"tin": tin_hit = true
		"ice":
			ice_hit = true
			_unbolt()
			_goal = "Калитка открыта"
		"boss_ice":
			boss_ice_hit = true
			battle = Battle.PIES
			_unbolt()
			_goal = "Можно взять пирожок или сразу идти к выходу"
			_say(TEXT.PIE)
	if place == Place.PRIVATE and bucket_hit and tin_hit and not ice_hit:
		_goal = "Сбей наледь с задвижки"


func _return_log() -> void:
	if not carrying_log:
		return
	carrying_log = false
	returned_logs += 1
	Sfx.play(&"checkpoint")
	if returned_logs >= 2:
		battle = Battle.AXE
		_logs.clear()
		_goal = "Топор застрял · сбей лёд с задвижки"
	else:
		_goal = "Осталось вернуть одно полено"


func _eat_pie() -> void:
	if pie_eaten:
		return
	pie_eaten = true
	GameState.restore_life()
	_slow = 4.0
	Sfx.play(&"checkpoint")
	_goal = "Горячо! Гена немного замедлился"


func _reward() -> void:
	if reward_given:
		return
	reward_given = true
	battle = Battle.WON
	GameState.restore_life(true)
	Sfx.play(&"ui_success")
	_goal = "Пирожок в дорогу · +1 жизнь"
	await _say(TEXT.REWARD)


func _update_battle_hud() -> void:
	var value: int = (3 - int(battle)) if place == Place.VALYA else 0
	var label: String = "Терпение бабы Вали"
	if value != _hud.get_meta(&"valya_hp", -1):
		_hud.set_meta(&"valya_hp", value)
		_hud.set_boss_meter(label, value, 3)


func _on_life_lost() -> void:
	if GameState.lives > 0:
		return
	if place == Place.VALYA and not reward_given:
		GameState.reset_lives()
		_reset_valya.call_deferred()


func _reset_valya() -> void:
	battle = Battle.LOGS
	returned_logs = 0
	carrying_log = false
	boss_ice_hit = false
	pie_eaten = false
	_slow = 0.0
	_logs.clear()
	_log_time = 1.15
	_safe = 1.15
	snow = MAX_SNOW
	_clear_input()
	_set_place(Place.VALYA, 97)
	GameState.set_checkpoint(player.global_position)
	_goal = "Попробуй снова · два полена обратно в поленницу"


func _start_finale() -> void:
	_finishing = true
	_clear_input()
	player.set_physics_process(false)
	_play_sound(&"doors")
	await _say([["Гена → мама", "Сел у «Космоса». На 73-м в сторону Стрельникова."], ["Мама → Гена", "Ключи взял?"]])
	if keys_taken:
		keys_jingled = true
		_play_sound(&"keys")
	await get_tree().create_timer(0.70, false, false, true).timeout
	hero_turned = true
	_art.queue_redraw()
	await get_tree().create_timer(1.0, false, false, true).timeout
	reflection_delay = 1.0
	reflection_turned = true
	_art.queue_redraw()
	await get_tree().create_timer(0.37, false, false, true).timeout
	_curtain.show()
	_curtain.modulate.a = 0
	var fade: Tween = create_tween()
	fade.tween_property(_curtain, "modulate:a", 1.0, 0.35)
	await fade.finished
	GameState.level_time = _chapter_time
	var extra_heart: bool = GameState.lives > GameState.MAX_LIVES
	GameState.finish_level(level_path)
	if extra_heart:
		GameState.restore_life(true)
	GameState.change_level(Levels.CHAPTER_TWO)
