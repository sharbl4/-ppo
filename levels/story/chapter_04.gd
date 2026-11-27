extends "res://levels/template/level.gd"

const OBSTACLES = preload("res://levels/story/story_obstacles.gd")
const SIDE_ROUTE = preload("res://levels/story/story_side_route.gd")
const ART = preload("res://levels/story/white_nights_art.gd")
const TALK = preload("res://levels/story/chapter_dialogue.gd")
const AUDIO = preload("res://levels/story/white_nights_audio.gd")
const THEME: Theme = preload("res://ui/theme/game_theme.tres")
const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")

enum Place { PORCH, RIDE, EAST, CROSSING, WEST, ASCENT, THEATRE, TARA, GATE, STATION }

const ROUTE_OBSTACLES: Dictionary = {
	Place.PORCH: [OBSTACLES.Kind.SNOW, 150, 235, 320],
	Place.EAST: [OBSTACLES.Kind.SNOW, 169, 255, 326, 440, 590, 724],
	Place.CROSSING: [OBSTACLES.Kind.MAINTENANCE, 166, 269, 370, 466],
	Place.WEST: [OBSTACLES.Kind.STREET, 136, 348, 435, 513],
	Place.ASCENT: [OBSTACLES.Kind.STREET, 421, 478, 574, 1044, 1156, 1267],
	Place.THEATRE: [OBSTACLES.Kind.SNOW, 192, 310, 425, 535, 657, 791],
	Place.TARA: [OBSTACLES.Kind.SNOW, 176, 287, 407, 535, 656],
}

const WALK_TOKENS: Dictionary = {
	Place.PORCH: [Vector2(209, 17), Vector2(382, 17)],
	Place.EAST: [Vector2(117, 17), Vector2(452, 35), Vector2(793, 17)],
	Place.CROSSING: [Vector2(222, 17), Vector2(386, 32)],
	Place.WEST: [Vector2(193, 17), Vector2(562, 17)],
	Place.ASCENT: [Vector2(274, 17), Vector2(589, 34), Vector2(926, 17), Vector2(1216, 17)],
	Place.THEATRE: [Vector2(255, 17), Vector2(676, 38), Vector2(849, 17)],
	Place.TARA: [Vector2(241, 17), Vector2(547, 31), Vector2(724, 17)],
	Place.GATE: [Vector2(211, 17), Vector2(722, 17)],
	Place.STATION: [Vector2(154, 17), Vector2(251, 34), Vector2(478, 17)],
}

enum Gate { REST, OPEN, WARNING, CLOSED }

const WIDTHS: Array[int] = [720, 640, 930, 640, 700, 1430, 970, 850, 1000, 640]
const TITLES: Array[String] = ["ОмГТУ · проспект Мира, 11", "", "Любинский проспект",
	"Переход под улицей Ленина", "Степаныч · у главного корпуса ОмГМУ",
	"Улица Ленина · подъём к драмтеатру", "Улица Ленина · драмтеатр",
	"Тарская улица", "Тарские ворота", "Омск-Пассажирский · привокзальная площадь"]
const FLOOR: float = 296.0
const FEET: float = 12.2
const BENCH: float = 383.0
const MANHOLE: float = 268.0
const PLAZA_EXIT: float = 602.0
const ASCENT_PROFILE: Array[Vector2] = [
	Vector2(0, FLOOR), Vector2(106, FLOOR), Vector2(326, 235),
	Vector2(392, 225), Vector2(978, 225), Vector2(1268, 188), Vector2(1430, 188),
]
const MITTEN: float = 668.0
const PROMOTER: float = 815.0
const LOOP_START: float = 524.0
const LEAFLET_TURN: float = 966.0
const THEATRE_EXIT: float = 1360.0
const CROWD_SPACING: float = 23.0
const CROWD_FOLLOWERS: int = 5
const CROWD_SPEED: float = 195.0
const CROWD_ENTRY: float = -44.0
const LAMP: float = 178.0
const GATE_START: float = 290.0
const ARCH: float = 510.0
const ICE: float = ARCH - 41.0
const GATE_OPEN_AT: float = 1.18
const GATE_WARN_AT: float = 5.15
const GATE_CLOSE_AT: float = 6.05
const GATE_PERIOD: float = 8.3
const GATE_COLORS: Array[Color] = [Color("f5ae9f"), Color("9aebad"), Color("ffd38b"), Color("f5ae9f")]
const ARRIVAL: String = "Внимание. Объявляется посадка на поезд Омск — Санкт-Петербург."

var place: Place = Place.PORCH
var complete: bool = false
var clock: float = 0.0
var lyuba_pose: float = 0.0
var lyuba_walk: float = 0.0
var phone_up: bool = false
var ticket_closeup: bool = false
var ticket_inside: bool = false
var stepanych_pose: float = 0.0
var flyer: bool = false
var leaflet_loops: int = 0
var crowd_passed: bool = false
var mitten_held: bool = false
var mitten_returned: bool = false
var gate_age: float = 0.0
var gate_retries: int = 0
var ice_seen: bool = false
var gate_opened: bool = false
var gate_latch: float = -1.0
var ice_break_x: float = 0.0
var snow_sweep: float = 0.0
var draft_text: String = ""
var draft_saved: bool = false
var reaching_ticket: bool = false
var reach_progress: float = 0.0
var ride_to_station: bool = false
var prints: Array[Vector2] = []

var _geometry: Node2D
var _side_tokens: Dictionary = {}
var _scenery: ART
var _actors: ART
var _decor: ART
var _decor_age := 0.0
var _painted_print_x := INF
var _layer: CanvasLayer
var _title: Label
var _goal_line: Label
var _gate_line: Label
var _buttons: HFlowContainer
var _act: GameButton
var _flyer_button: GameButton
var _dialogue: TALK
var _voice: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _sounds: Dictionary = {}
var _busy: bool = false
var _lyuba_met: bool = false
var _stepanych_met: bool = false
var _last_gate: Gate = Gate.REST
var _last_print: float
var _actor_pose: Array = []
var _ride_background := ""
var _ui_state: Array = []
var _loop_wait: float = 0.0
var _ice_window_used: bool = false


func _ready() -> void:
	# The template still owns the player, camera, HUD, pause and touch controls.
	ground.set_cell(Vector2i(0, 19), 0, Vector2i(1, 1))
	ground.collision_enabled = false
	ground.hide()
	super()
	$Background/Sky.hide()
	$Background/Far.hide()
	$Background/Near.hide()
	_hud.set_timer_allowed(false)
	_geometry = Node2D.new()
	add_child(_geometry)
	_scenery = ART.new()
	_scenery.chapter = self
	_scenery.z_index = -2
	add_child(_scenery)
	_decor = ART.new()
	_decor.chapter = self
	_decor.street_decor = true
	_decor.z_index = -1
	add_child(_decor)
	Settings.graphics_changed.connect(_refresh_decor)
	_actors = ART.new()
	_actors.chapter = self
	_actors.actors = true
	_actors.z_index = 1
	add_child(_actors)
	_voice = _audio_player(-8.0)
	_voice.finished.connect(Sfx.music.duck.bind(&"gate_bell", 0.0))
	_ambient = _audio_player(-21.0)
	_build_ui()
	_set_place(Place.PORCH, 408.0, -1.0)


func _audio_player(volume: float) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.bus = &"SFX"
	node.volume_db = volume
	add_child(node)
	return node


func _sound(kind: StringName) -> void:
	if not _sounds.has(kind):
		var duration: float = 1.2 if kind == &"bell" else 0.58
		_sounds[kind] = AUDIO.clip(kind, duration)
	Sfx.music.duck(&"gate_bell", -10.0 if kind == &"bell" else 0.0)
	_voice.stream = _sounds[kind]
	_voice.play()


func _ambience(kind: StringName) -> void:
	if not _sounds.has(kind):
		_sounds[kind] = AUDIO.clip(kind, 5.0, true)
	_ambient.stream = _sounds[kind]
	_ambient.play()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_title = _label(18)
	_goal_line = _label(11)
	_gate_line = _label(12)
	_buttons = HFlowContainer.new()
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_layer.add_child(_buttons)
	_act = _button("Действие", KEY_E, interact)
	_flyer_button = _button("Взять листовку", KEY_F, take_flyer)
	$TouchControls.bind_story_actions(_buttons, _act, [_flyer_button])
	SafeArea.watch(self, _fit_labels)


func _label(size: int) -> Label:
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_constant_override(&"outline_size", 5)
	label.add_theme_color_override(&"font_outline_color", Color("25313e"))
	_layer.add_child(label)
	return label


func _fit_labels() -> void:
	var inset: Vector4 = SafeArea.viewport_insets(get_viewport())
	var labels: Array[Label] = [_title, _goal_line, _gate_line]
	for i: int in labels.size():
		var label: Label = labels[i]
		label.offset_left = inset.x + 20
		label.offset_right = -inset.z - 20
		label.offset_top = 41.0 + i * 21.0 + inset.y
		label.offset_bottom = label.offset_top + 21.0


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


func _set_place(next: Place, spawn: float, facing: float = 1.0) -> void:
	_scenery.route_background = null
	_scenery.route_background_path = ""
	if place == Place.RIDE and next != Place.RIDE and not _ride_background.is_empty():
		_scenery.route_background = UiRouter.take_stage(self, _ride_background) as Texture2D
		_scenery.route_background_path = _ride_background
		_ride_background = ""
	place = next
	clock = 0
	prints.clear()
	var width: int = WIDTHS[place]
	for child: Node in _geometry.get_children():
		_geometry.remove_child(child)
		child.queue_free()
	if place == Place.ASCENT:
		var slope := StaticBody2D.new()
		slope.collision_mask = 0
		var collider := CollisionPolygon2D.new()
		collider.polygon = PackedVector2Array(ASCENT_PROFILE + [Vector2(width, 421), Vector2(0, 421)])
		slope.add_child(collider)
		_geometry.add_child(slope)
	else:
		_solid(Rect2(0, FLOOR, width, 125))
	_solid(Rect2(-24, -80, 24, 500))
	_solid(Rect2(width, -80, 24, 500))
	var obstacles: Array = OBSTACLES.STATION_LUGGAGE if place == Place.STATION else ROUTE_OBSTACLES.get(place, [])
	OBSTACLES.add_to(_geometry, obstacles, floor_y)
	SIDE_ROUTE.add_walk_tokens(_geometry, WALK_TOKENS.get(place, []), _side_tokens, place, floor_y)
	camera.frame_world(Rect2i(0, 0, width, 360))
	player.fall_limit_y = 415
	player.footstep_sound = &"step" if place == Place.CROSSING else &"snow_step"
	player.footstep_pitch = 0.95
	player.facing = facing
	player.body.scale.x = facing
	_move(spawn)
	_update_music()
	player.visible = place != Place.RIDE
	GameState.set_checkpoint(player.position)
	_title.text = TITLES[place]
	match place:
		Place.CROSSING: _ambience(&"guitars")
		Place.RIDE: _ambience(&"ride")
		_: _ambience(&"traffic")
	if place == Place.GATE:
		_ambient.volume_db = -29.0
		gate_age = 0
		_last_gate = Gate.REST
	else:
		_ambient.volume_db = -21.0
	_scenery.refresh_background()
	_actor_pose.clear()
	_actors.queue_redraw()
	_refresh_decor()
	_refresh_ui()


func _update_music() -> void:
	var track: StringName = &""
	if place in [Place.EAST, Place.CROSSING, Place.WEST, Place.ASCENT, Place.THEATRE, Place.TARA, Place.GATE]:
		track = &"lyubochka"
	elif place == Place.STATION:
		track = &"station"
	Sfx.music.zone(self, track)
	if place == Place.EAST:
		Sfx.music.prepare(&"lyubochka_cue")
	if track != &"lyubochka":
		Sfx.music.cancel_cue()
		Sfx.music.duck(&"gate_bell", 0.0)


func _solid(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_mask = 0
	body.position = rect.get_center()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collider.shape = shape
	body.add_child(collider)
	_geometry.add_child(body)


func _move(x: float) -> void:
	player.position = Vector2(x, floor_y(x) - FEET)
	player.velocity = Vector2.ZERO
	player.knockback_timer = 0
	_last_print = x
	camera.snap_to_player()


func floor_y(x: float) -> float:
	if place != Place.ASCENT:
		return FLOOR
	for i: int in range(1, ASCENT_PROFILE.size()):
		var right: Vector2 = ASCENT_PROFILE[i]
		if x <= right.x:
			var left: Vector2 = ASCENT_PROFILE[i - 1]
			return lerpf(left.y, right.y, clampf(inverse_lerp(left.x, right.x, x), 0, 1))
	return ASCENT_PROFILE[-1].y


func _hold_at(x: float) -> void:
	player.position.x = x
	player.velocity.x = 0


func _physics_process(delta: float) -> void:
	if UiRouter.is_busy():
		return
	clock += delta
	_loop_wait = move_toward(_loop_wait, 0, delta)
	snow_sweep = move_toward(snow_sweep, 0, delta)
	if not _busy and not complete:
		_remember_prints()
		_follow_route()
	if place == Place.GATE and not complete:
		_tick_gate(delta)
	_sync_ui()


func _process(delta: float) -> void:
	if UiRouter.is_busy():
		return
	if place in [Place.RIDE, Place.ASCENT, Place.GATE] or (Settings.background_animations
			and place in [Place.CROSSING, Place.STATION]) or phone_up:
		_actors.queue_redraw()
	else:
		var pose := [lyuba_pose, lyuba_walk, phone_up, stepanych_pose, mitten_returned,
			ticket_closeup, reaching_ticket, reach_progress]
		var print_x: float = prints.back().x if not prints.is_empty() else INF
		if pose != _actor_pose or (Settings.decorative_effects > 0 and print_x != _painted_print_x):
			_actor_pose = pose
			_painted_print_x = print_x
			_actors.queue_redraw()
	if not _decor.visible:
		return
	_decor_age += delta / maxf(Engine.time_scale, 0.001)
	var view := _decor_view()
	var interval := 1.0 / 18.0 if Settings.world_resolution == 0 else 0.0
	if not _decor.street_decor_view.encloses(view.grow(12.0)) or (
			Settings.background_animations and _decor_age >= interval):
		_refresh_decor()


func _decor_view() -> Rect2:
	var extent := get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - extent * 0.5, extent)


func _refresh_decor() -> void:
	_decor.visible = place == Place.EAST or (Settings.background_animations
		and Settings.decorative_effects > 0 and place not in [Place.RIDE, Place.CROSSING])
	_decor_age = 0.0
	_decor.street_decor_view = _decor_view().grow(72.0)
	_decor.street_decor_time = clock
	_decor.queue_redraw()


func _remember_prints() -> void:
	if Settings.decorative_effects == 0:
		return
	var x: float = player.position.x
	if place == Place.CROSSING or not player.is_on_floor() or absf(x - _last_print) < 17:
		return
	_last_print = x
	prints.append(Vector2(x, floor_y(x) + 1.0 + (prints.size() % 2) * 2.0))
	if prints.size() > 60:
		prints.pop_front()


func _follow_route() -> void:
	var x: float = player.position.x
	match place:
		Place.PORCH:
			if x < 113: _ride(Place.EAST, 107)
		Place.EAST:
			if not _lyuba_met and x >= BENCH - 56:
				_meet_lyuba()
			elif x > 855:
				_set_place(Place.CROSSING, 68)
		Place.CROSSING:
			if x > 566: _set_place(Place.WEST, 88)
		Place.WEST: _walk_west(x)
		Place.ASCENT: _walk_ascent(x)
		Place.THEATRE:
			if x > 886: _set_place(Place.TARA, 84)
		Place.TARA:
			if x > 768: _reach_gate()
		Place.GATE:
			if gate_opened and not _busy and x > 785: _phone_and_station()


func _walk_west(x: float) -> void:
	if not _stepanych_met and x >= MANHOLE - 41:
		_meet_stepanych()
		return
	if x >= PLAZA_EXIT:
		_set_place(Place.ASCENT, 48)


func _walk_ascent(x: float) -> void:
	if _loop_wait > 0:
		_hold_at(LOOP_START)
		return
	if x < 23:
		_set_place(Place.WEST, PLAZA_EXIT - 27, -1.0)
		return
	if not (flyer or crowd_passed) and x >= PROMOTER - 43 \
			and absf(player.velocity.x) > 1.0 and _can_join_crowd():
		crowd_passed = true
		Sfx.play(&"ui_tick")
	if crowd_passed and x > THEATRE_EXIT:
		_set_place(Place.THEATRE, 100)
		return
	if not (flyer or crowd_passed) and x > PROMOTER - 14:
		_hold_at(PROMOTER - 14)
		return
	if flyer and x >= LEAFLET_TURN:
		_repeat_plaza()


func crowd_x() -> float:
	var exit: float = WIDTHS[Place.ASCENT] + CROWD_FOLLOWERS * CROWD_SPACING + 44.0
	return CROWD_ENTRY + fposmod(clock * CROWD_SPEED, exit - CROWD_ENTRY)


func promoter_turning() -> bool:
	var lead: float = crowd_x()
	return lead >= PROMOTER - 91 and lead < PROMOTER + 107


func _can_join_crowd() -> bool:
	var x: float = player.position.x
	return (promoter_turning() and _near(PROMOTER - 32, 72)
		and x >= crowd_x() - CROWD_FOLLOWERS * CROWD_SPACING - 12 and x <= crowd_x() + 26)


func take_flyer() -> void:
	if not _can_take_flyer():
		return
	flyer = true
	Sfx.play(&"ui_tick")
	_refresh_ui()


func _can_take_flyer() -> bool:
	return (not (_busy or UiRouter.is_busy()) and place == Place.ASCENT and not (flyer or crowd_passed)
		and not promoter_turning() and _near(PROMOTER - 23, 64))


func _repeat_plaza() -> void:
	flyer = false
	leaflet_loops += 1
	_loop_wait = 0.5
	prints.clear()
	_move(LOOP_START)
	_sound(&"stage")
	if leaflet_loops == 1:
		_say([["Гена", "Опять сцена. Я ведь только что вышел с площади."]])
	elif leaflet_loops == 2:
		_say([["Промоутер", "Вам уже давали?"]])


func _reach_gate() -> void:
	_set_place(Place.GATE, LAMP)
	Sfx.play(&"checkpoint")


func gate_state() -> Gate:
	if gate_age < GATE_OPEN_AT: return Gate.REST
	if gate_age < GATE_WARN_AT: return Gate.OPEN
	if gate_age < GATE_CLOSE_AT: return Gate.WARNING
	return Gate.CLOSED


func gate_signal_color() -> Color:
	return GATE_COLORS[gate_state()]


func gate_aperture() -> float:
	if gate_opened:
		if gate_latch < 0.54:
			return 1.0 - gate_latch / 0.54
		return clampf((gate_latch - 0.84) * 1.25, 0.0, 1.0)
	match gate_state():
		Gate.OPEN: return lerpf(0.22, 1.0, clampf((gate_age - GATE_OPEN_AT) * 3.3, 0.0, 1.0))
		Gate.WARNING: return lerpf(1.0, 0.22, inverse_lerp(GATE_WARN_AT, GATE_CLOSE_AT, gate_age))
		Gate.CLOSED: return 0.22
	return 0.22


func _tick_gate(delta: float) -> void:
	if gate_opened:
		if gate_latch < 2.0:
			var last: float = gate_latch
			gate_latch += delta
			if last < 0.54 and gate_latch >= 0.54:
				_sound(&"slam")
			if last < 0.87 and gate_latch >= 0.87:
				_sound(&"creak")
			if last < 1.85 and gate_latch >= 1.85:
				_say([["Часовой", "А тебя там кто-нибудь ждёт?"],
					["Гена", "В Петербурге? Нет."], ["Часовой", "Я про здесь."]])
		if player.position.x > ICE and gate_latch < 1.85:
			_hold_at(ICE)
		return
	if _busy:
		return
	gate_age = fposmod(gate_age + delta, GATE_PERIOD)
	var state: Gate = gate_state()
	if state != _last_gate:
		_last_gate = state
		match state:
			Gate.OPEN:
				_ice_window_used = false
				_sound(&"creak")
			Gate.WARNING: _sound(&"bell")
			Gate.CLOSED:
				_sound(&"slam")
				if player.position.x >= GATE_START:
					_reset_gate_attempt()
	if state in [Gate.REST, Gate.CLOSED] and player.position.x >= GATE_START:
		_reset_gate_attempt()
	if player.position.x >= ICE:
		_hold_at(ICE)
		if not ice_seen:
			ice_seen = true
			_ice_window_used = true


func _reset_gate_attempt() -> void:
	gate_retries += 1
	snow_sweep = 0.85
	prints.clear()
	_move(LAMP)


func _near(x: float, radius: float) -> bool:
	return absf(player.position.x - x) <= radius and player.position.y >= floor_y(player.position.x) - 34


func _action() -> String:
	match place:
		Place.WEST:
			if mitten_held and _near(MANHOLE, 47): return "Вернуть рукавицу"
		Place.ASCENT:
			if not (mitten_held or mitten_returned) and _near(MITTEN, 28): return "Поднять рукавицу"
		Place.GATE:
			if (ice_seen and not gate_opened and not _ice_window_used
					and gate_state() == Gate.OPEN and _near(ICE, 34)):
				return "Сбить наледь"
	return ""


func interact() -> void:
	if _busy or UiRouter.is_busy():
		return
	match _action():
		"Поднять рукавицу":
			mitten_held = true
			Sfx.play(&"ui_tick")
		"Вернуть рукавицу":
			mitten_held = false
			mitten_returned = true
			_say([["Степаныч", "Спасибо. Дальше мимо театра. За изгибом Ленина сверни на Тарскую, к фонтану."],
				["Степаныч", "У ворот жди зелёного сигнала у фонаря. Заслышишь колокол — отойди назад."]])
		"Сбить наледь":
			ice_break_x = player.position.x
			gate_opened = true
			gate_latch = 0.0
			_sound(&"ice")
	_refresh_ui()


func _gate_hint() -> String:
	if gate_opened:
		return "Часовой открывает ворота" if gate_latch < 1.85 else "Пройди под аркой →"
	var at_lamp: bool = player.position.x < GATE_START
	if gate_state() == Gate.WARNING:
		return "Стой у фонаря" if at_lamp else "Ворота закрываются. Отойди к фонарю ←"
	if gate_state() != Gate.OPEN:
		return "Жди у фонаря. На зелёный иди сбивать лёд" if ice_seen else "Жди зелёного сигнала у фонаря"
	if _ice_window_used:
		return "Жди следующего зелёного сигнала" if at_lamp else "Лёд заклинил створку. Вернись к фонарю ←"
	if ice_seen:
		return "Нажми «Сбить наледь»" if _near(ICE, 34) else "Подойди ко льду и сбей его →"
	return "Иди вправо до льда у створки →"


func _gate_cue() -> String:
	if gate_opened:
		return ""
	match gate_state():
		Gate.OPEN: return "ОТКРЫТО · %d с" % ceili(GATE_WARN_AT - gate_age)
		Gate.WARNING: return "КОЛОКОЛ"
		_: return "ЗАКРЫТО"


func _story_ui_state() -> Array:
	var gate_ui: Array = []
	if place == Place.GATE:
		gate_ui = [gate_state(), gate_opened, gate_latch >= 1.85, ice_seen, _ice_window_used,
			player.position.x < GATE_START, _near(ICE, 34),
			ceili(GATE_WARN_AT - gate_age) if gate_state() == Gate.OPEN and not gate_opened else 0]
	return [place, _busy, _dialogue != null, _action(), _can_take_flyer(), ticket_inside,
		_stepanych_met, flyer, crowd_passed, player.position.x > LOOP_START - 70, gate_ui]


func _sync_ui() -> void:
	if _story_ui_state() != _ui_state:
		_refresh_ui()


func _refresh_ui() -> void:
	_ui_state = _story_ui_state()
	var hint: String = ""
	var cue: String = ""
	match place:
		Place.PORCH: hint = "Глава 4 · Белые ночи     /     К проспекту Мира ←"
		Place.EAST:
			hint = "К скамье на восточном тротуаре →" if not ticket_inside else "К подземному переходу →"
		Place.CROSSING: hint = "К западному тротуару →"
		Place.WEST:
			if _stepanych_met: hint = "Подъём к драмтеатру →"
			else: hint = "К Степанычу →"
		Place.ASCENT:
			if flyer: hint = "Пройди мимо сцены →"
			elif crowd_passed: hint = "Дальше вверх к драмтеатру →"
			elif player.position.x > LOOP_START - 70:
				hint = "Подожди группу. Пройдёшь с ней, когда кукла отвернётся."
			else: hint = "Вверх к площади у Музейной →"
		Place.THEATRE: hint = "По изгибу Ленина, затем на Тарскую →"
		Place.TARA: hint = "От фонтана по аллее к арке →"
		Place.GATE:
			hint = _gate_hint()
			cue = _gate_cue()
	_goal_line.text = "" if _dialogue != null else hint
	_gate_line.text = cue
	if place == Place.GATE:
		_gate_line.modulate = gate_signal_color()
	var action: String = _action()
	_act.visible = not _busy and not action.is_empty()
	if _act.visible:
		_act.text = action if OS.has_feature("mobile") else action + " · E"
	_flyer_button.visible = _can_take_flyer()
	if _flyer_button.visible:
		_flyer_button.text = "Взять листовку" if OS.has_feature("mobile") else "Взять листовку · F"


func _freeze(active: bool) -> void:
	_busy = active
	for action: StringName in GameState.MOVE_ACTIONS:
		Input.action_release(action)
	player.velocity = Vector2.ZERO
	player.set_physics_process(not active and not complete)
	$TouchControls.visible = not active and not complete
	_buttons.visible = not active
	_refresh_ui()


func _say(lines: Array, caption: String = "Готово") -> void:
	_freeze(true)
	_dialogue = TALK.new()
	_dialogue.play(_layer, lines, {}, caption)
	_sync_ui()
	await _dialogue.closed
	_dialogue = null
	_freeze(false)


func _beat(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout


func _meet_lyuba() -> void:
	_lyuba_met = true
	_freeze(true)
	await _beat(0.36)
	_sound(&"creak")
	Sfx.music.cue(&"lyubochka_cue")
	await create_tween().tween_property(self, ^"lyuba_pose", 1.0, 0.62).finished
	await _beat(0.21)
	await create_tween().tween_property(self, ^"lyuba_walk", 1.0, 0.93).finished
	phone_up = true
	Sfx.play(&"ui_tick")
	await _beat(0.62)
	phone_up = false
	await _say([["Гена", "Я сегодня видел, как человек стал памятником. Это навсегда?"],
		["Любочка", "Скамейка у меня навсегда. А встать иногда получается."],
		["Гена", "Вы тоже уехать хотели?"],
		["Любочка", "Хотела. За варежками домой вернулась. Думала, на следующий успею."]])
	ticket_closeup = true
	await _say([["Любочка", "У тебя сгиб совсем истрепался. Убери билет во внутренний карман."]], "Убрать билет")
	ticket_closeup = false
	ticket_inside = true
	Sfx.play(&"ui_tick")


func _meet_stepanych() -> void:
	_stepanych_met = true
	_sound(&"slam")
	player.knockback_timer = 0.22
	player.velocity = Vector2(-109, -164)
	var rise := create_tween()
	rise.tween_property(self, ^"stepanych_pose", 1.0, 0.29)
	await _beat(0.5)
	await _say([["Степаныч", "Тише, это я. Рукавицу ветром унесло на площадь к сцене. Подашь, если по пути?"]])


func _ride(next: Place, spawn: float) -> void:
	_freeze(true)
	ride_to_station = next == Place.STATION
	_set_place(Place.RIDE, 320)
	if not Settings.background_animations and Settings.decorative_effects == 0 \
			and OS.get_environment("OMSK_ROUTE_PREFETCH") != "off":
		_ride_background = "res://assets/sprites/performance/chapter_04-%02d.png" % next
		UiRouter.prepare_stage(self, _ride_background)
	await _beat(2.15)
	_set_place(next, spawn)
	if next == Place.STATION:
		UiRouter.prepare_stage(self, Levels.CHAPTER_FIVE, "PackedScene")
		await _arrival()
	else:
		_freeze(false)


func _phone_and_station() -> void:
	_freeze(true)
	phone_up = true
	for i: int in "Я уезжаю".length():
		draft_text = "Я уезжаю".left(i + 1)
		Sfx.play(&"ui_tick")
		await _beat(0.14)
	await _say([["Сообщение маме", "Я уезжаю"]], "Оставить черновик")
	_freeze(true)
	draft_saved = true
	await _beat(0.40)
	phone_up = false
	_ride(Place.STATION, 222)


func _arrival() -> void:
	await _beat(0.8)
	Sfx.play(&"station_announcement")
	await _say([["Объявление на площади", ARRIVAL]], "Достать билет")
	_freeze(true)
	reaching_ticket = true
	await create_tween().tween_property(self, ^"reach_progress", 1.0, 0.45).finished
	complete = true
	GameState.chapter_handoff = {
		"path": Levels.CHAPTER_FIVE,
		"position": player.position,
		"facing": player.facing,
		"clock": clock,
		"ambience": _ambient.stream,
		"ambience_position": _ambient.get_playback_position(),
	}
	GameState.finish_level(level_path)
	GameState.change_level(Levels.CHAPTER_FIVE)
