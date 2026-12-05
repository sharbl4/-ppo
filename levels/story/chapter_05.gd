extends "res://levels/template/level.gd"

const JVCR := preload("res://levels/story/jvcr_decals.gd")
const ROUTE_BACKGROUND := "res://assets/sprites/performance/chapter_05-07.png"
const OBSTACLES = preload("res://levels/story/story_obstacles.gd")
const SIDE_ROUTE = preload("res://levels/story/story_side_route.gd")
const ART = preload("res://levels/story/demons_art.gd")
const TALK = preload("res://levels/story/chapter_dialogue.gd")
const CUES = preload("res://levels/story/story_cues.gd")
const BALL_CREAK: AudioStreamWAV = preload("res://assets/sounds/sfx/derzhava-creak.wav")
const BALL_SLAM: AudioStreamWAV = preload("res://assets/sounds/sfx/derzhava-slam.wav")
const THEME: Theme = preload("res://ui/theme/game_theme.tres")
const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const SELECT := "res://ui/menus/level_select.tscn"
const DESTINATION := "САНКТ-ПЕТЕРБУРГ"
const CARRIAGE := "07"
const SEAT := "36"
const DEPARTURE := 23 * 60 + 48

signal interaction_zone_changed
signal objective_changed

enum Place { STATION, HALL, PLATFORM, GATE, RIVER, BRIDGE, KIROVSK, ARENA, FOYER, RIDE }

const ROUTE_OBSTACLES: Dictionary = {
	Place.STATION: OBSTACLES.STATION_LUGGAGE,
	Place.HALL: [OBSTACLES.Kind.CASE, 178, 383, 495, 619, 747],
	Place.PLATFORM: [OBSTACLES.Kind.CASE, 183, 284, 388, 526, 582],
	Place.GATE: [OBSTACLES.Kind.STREET, 544],
	Place.BRIDGE: [OBSTACLES.Kind.STREET, 165, 335, 2190, 2658, 3120],
	Place.ARENA: [OBSTACLES.Kind.SNOW, 177, 309, 444, 575, 705],
}

const WALK_TOKENS: Dictionary = {
	Place.STATION: [Vector2(223, 17), Vector2(431, 17)],
	Place.HALL: [Vector2(247, 17), Vector2(509, 37), Vector2(821, 17)],
	Place.PLATFORM: [Vector2(243, 17), Vector2(541, 34), Vector2(762, 17)],
	Place.GATE: [Vector2(215, 17), Vector2(558, 37)],
	Place.RIVER: [Vector2(286, 17), Vector2(722, 35), Vector2(1101, 41), Vector2(1579, 17), Vector2(1788, 17)],
	Place.BRIDGE: [Vector2(288, 17), Vector2(660, 17), Vector2(944, 17), Vector2(1342, 17),
		Vector2(1668, 17), Vector2(2380, 17), Vector2(2672, 35), Vector2(3040, 17), Vector2(3535, 17)],
	Place.KIROVSK: [Vector2(545, 17), Vector2(891, 17), Vector2(1220, 17), Vector2(2020, 17),
		Vector2(2355, 17), Vector2(2698, 17), Vector2(2944, 17), Vector2(3375, 17), Vector2(3860, 17)],
	Place.ARENA: [Vector2(243, 17), Vector2(462, 37), Vector2(828, 17), Vector2(980, 17)],
}

enum Photo { ABSENT, HELD, STOLEN, DROPPED, RECOVERED }
enum Wind { CALM, WARNING, GUST }

const WIDTHS: Array[int] = [640, 1000, 960, 810, 1910, 3850, 4080, 1320, 640, 640]
const TITLES: Array[String] = [
	"Омск-Пассажирский · привокзальная площадь", "Омск-Пассажирский · зал ожидания",
	"Омск-Пассажирский · выход на перрон", "Омск-Пассажирский · выход на площадь",
	"Площадь Бухгольца", "Ленинградский мост", "Старый Кировск · улица Суворова",
	"Улица Лукашевича · G-Drive Арена", "G-Drive Арена · зрительский вход", "",
]
const FLOOR := 296.0
const FEET := 12.2
const HALL_DOOR := 326.0
const LOST_FOUND := 310.0
const READER := 681.0
const SNOW_GATE := 679.0
const BALL_PEDESTAL := 354.0
const BALL_START := 465.0
const BALL_END := 1734.0
const BALL_RADIUS := 36.0
const BALL_MOUNT := 254.0
const BRIDGE_DECK := 540.0
const LEFT_BANK := 1720.0
const DESCENT_END := 2125.0
const PARK_TURN := 2440.0
const SUVOROV_APPROACH := 3300.0
const BRIDGE_PROFILE: Array[Vector2] = [
	Vector2(0, 296), Vector2(208, 296), Vector2(451, 224), Vector2(540, 212),
	Vector2(1720, 212), Vector2(1830, 229), Vector2(2060, 288), Vector2(2125, 296),
	Vector2(3850, 296),
]
const BRIDGE_GAPS: Array[Vector2] = [Vector2(810, 847), Vector2(1160, 1200), Vector2(1512, 1550)]
const WIND_PERIOD := 5.15
const WIND_WARNING := 2.86
const WIND_GUST := 4.20
const VOLODARSKOGO_TURN := 920.0
const DIMITROVA_TURN := 1750.0
const PROF_INTERSECTION := 2780.0
const ADMIN_APPROACH := 3240.0
const WORKSHOP_TURN := 3550.0
const THEFT := 3440.0
const DROP := 3670.0
const MARAT := 3750.0
const MARAT_SPEAKER_RADIUS := 290.0
const KIROVSK_STOP := 3990.0
const KIROVSK_PROFILE: Array[Vector2] = [
	Vector2(0, 296), Vector2(720, 296), Vector2(837, 292), Vector2(970, 294),
	Vector2(1120, 296), Vector2(2210, 296), Vector2(2330, 284), Vector2(2435, 284),
	Vector2(2570, 296), Vector2(3500, 296), Vector2(3580, 291), Vector2(3800, 291),
	Vector2(3880, 296), Vector2(4080, 296),
]
const KIROVSK_CHECKPOINTS := [82.0, 1060.0, 1790.0, 3190.0, 3565.0]
const YARD_SHELTERS := [Vector2(142, 178), Vector2(415, 454), Vector2(1368, 1414)]
const DOG_RUNS := [Vector2(336, 197), Vector2(1600, 1420)]
const DOG_WARNING := 1.12
const DOG_ATTACK := 1.08
const DOG_STAGGER := 0.12
const DOG_MEMBERS := 3
const DOG_REST := 2.8
const PATROL_ROUTES := [Vector2(496, 665), Vector2(1500, 1688)]
const ARENA_FRONT := 972.0
const ARENA_DOOR := 1072.0
const ARENA_ENTRANCE := "3"

# These rectangles describe both the visible obstacle and the player's collision.
const SNOW_PILES: Array[Rect2] = [Rect2(226, 281, 32, 15), Rect2(425, 275, 43, 21)]
const RIVER_OBSTACLES: Array[Rect2] = [Rect2(707, 278, 33, 18), Rect2(1080, 272, 41, 24),
	Rect2(1448, 277, 35, 19)]

var place: Place = Place.STATION
var photo: Photo = Photo.ABSENT
var complete := false
var clock := 0.0
var snow_sweep := 0.0
var prints: Array[Vector2] = []
var reaching_ticket := false
var reach_progress := 0.0
var ticket_scanned := false
var ticket_text := DESTINATION
var ticket_visible := false
var photo_visible := false
var delayed_minutes := 0
var shovelfuls := 0
var ball_x := BALL_PEDESTAL
var ball_drop := 0.0
var ball_started := false
var ball_finished := false
var wind_age := 0.0
var wind := Wind.CALM
var left_checkpoint := false
var runner_x := THEFT
var marat_spoken := false
var yard_time := 0.0
var patrol_x: Array[float] = [565.0, 1630.0]
var patrol_facing: Array[float] = [-1.0, -1.0]
var patrol_alert: Array[float] = [0.0, 0.0]
var patrol_chase: Array[float] = [0.0, 0.0]
var patrol_cooldown: Array[float] = [0.0, 0.0]
var dog_elapsed: Array[float] = [-1.0, -1.0]
var yard_checkpoint_photo := Photo.HELD
var yard_checkpoint_x := 0.0
var yard_section := 0
var ride_caption := ""

var _geometry: Node2D
var _obstacles: Node2D
var _side_tokens: Dictionary = {}
var _scenery: ART
var _actors: ART
var _yard_decor: ART
var _yard_decor_age := 0.0
var _yard_print_dirty := false
var _legacy_yard_decor := OS.get_environment("OMSK_KIROVSK_DECOR") == "legacy"
var _painted_print: float = INF
var _layer: CanvasLayer
var _title: Label
var _hint: Label
var _status: Label
var _act: GameButton
var _buttons: HFlowContainer
var _dialogue: TALK
var _ambient: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _effects: AudioStreamPlayer
var _gate: StaticBody2D
var _busy := false
var _announcement_in := 1.4
var _last_print := 0.0
var _stone_art: Sprite2D
var _fresco_art: Sprite2D
var _cue := ""
var _cue_time := 0.0
var _ui_zone := -1
var _ui_story: Array = []
var _sound_cache: Dictionary = {}


func _ready() -> void:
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
	_obstacles = Node2D.new()
	add_child(_obstacles)
	_scenery = ART.new()
	_scenery.chapter = self
	_scenery.z_index = -2
	add_child(_scenery)
	_actors = ART.new()
	_actors.chapter = self
	_actors.actors = true
	_actors.yard_decor_inline = _legacy_yard_decor
	_actors.z_index = 1
	add_child(_actors)
	_yard_decor = ART.new()
	_yard_decor.chapter = self
	_yard_decor.actors = true
	_yard_decor.yard_decor = true
	_yard_decor.z_index = 1
	add_child(_yard_decor)
	Settings.graphics_changed.connect(_refresh_yard_decor)
	_stone_art = Sprite2D.new()
	_stone_art.texture = ART.STONE_SPRITE
	_stone_art.centered = false
	_stone_art.offset = Vector2(-44, -40)
	_actors.add_child(_stone_art)
	_fresco_art = Sprite2D.new()
	_fresco_art.texture = ART.FRESCO_SPRITE
	_stone_art.add_child(_fresco_art)
	player.respawned.connect(_retry)
	_ambient = _audio_player(-22)
	_voice = _audio_player(-10)
	_voice.finished.connect(Sfx.music.duck.bind(&"station_announcement", 0.0))
	_effects = _audio_player(-13)
	_build_ui()
	interaction_zone_changed.connect(_refresh_ui)
	objective_changed.connect(_refresh_ui)
	var payload := GameState.take_chapter_handoff(Levels.CHAPTER_FIVE)
	if payload.has("yard_photo"):
		photo = int(payload["yard_photo"]) as Photo
		marat_spoken = payload.get("marat_spoken", false)
		var spawn: float = payload["yard_x"]
		_set_place(Place.KIROVSK, spawn)
		return
	var entrance: Vector2 = payload.get("position", Vector2(222.0, FLOOR - FEET))
	if payload.has("ambience"):
		_sound_cache[&"station_traffic"] = payload["ambience"]
	_set_place(Place.STATION, entrance.x, float(payload.get("facing", 1.0)),
		float(payload.get("ambience_position", 0.0)))
	if not payload.is_empty():
		clock = float(payload.get("clock", 0.0))
		reach_progress = 1.0
		reaching_ticket = true


func _audio_player(volume: float) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	audio.bus = &"SFX"
	audio.volume_db = volume
	add_child(audio)
	return audio


func _effect(kind: StringName, seconds: float = 0.7) -> void:
	if not _sound_cache.has(kind):
		_sound_cache[kind] = CUES.white_nights(kind, seconds)
	_effects.stream = _sound_cache[kind]
	_effects.play()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_title = _label(17)
	_hint = _label(11)
	_status = _label(10)
	_status.add_theme_color_override(&"font_color", Color("ffdfa0"))
	_buttons = HFlowContainer.new()
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_layer.add_child(_buttons)
	_act = GameButton.new()
	_act.theme = THEME
	_act.variant = GameButton.Variant.SECONDARY
	_act.size_preset = GameButton.Size.SMALL
	_act.focus_mode = Control.FOCUS_NONE
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	_act.shortcut = Shortcut.new()
	_act.shortcut.events = [key]
	_act.pressed.connect(interact)
	_buttons.add_child(_act)
	$TouchControls.bind_story_actions(_buttons, _act)
	SafeArea.watch(self, _fit_labels)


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
	_title.add_theme_font_size_override(&"font_size", 18 if place == Place.STATION else 17)
	var labels: Array[Label] = [_title, _hint, _status]
	for i: int in labels.size():
		var label := labels[i]
		label.offset_left = inset.x + 24
		label.offset_right = -inset.z - 24
		label.offset_top = inset.y + [41, 64, 84][i]
		label.offset_bottom = label.offset_top + 21
	if place == Place.ARENA:
		var viewport_height: float = get_viewport_rect().size.y
		_status.offset_top = viewport_height - inset.w - 30
		_status.offset_bottom = viewport_height - inset.w - 9


func _set_place(next: Place, spawn: float, facing: float = 1.0, ambience_position: float = 0.0) -> void:
	UiRouter._probe_transition("ch5_place_start", scene_file_path)
	var prepared: Texture2D
	var route_entry := place == Place.RIDE and next == Place.ARENA
	if route_entry:
		prepared = UiRouter.take_stage(self, ROUTE_BACKGROUND) as Texture2D
	elif next != Place.RIDE and not (place == Place.ARENA and next == Place.FOYER):
		UiRouter.clear_stage()
	_scenery.route_background = prepared
	_scenery.route_background_path = ROUTE_BACKGROUND if route_entry \
		and OS.get_environment("OMSK_ROUTE_PREFETCH") != "off" else ""
	place = next
	clock = 0.0
	prints.clear()
	_cue_time = 0.0
	snow_sweep = 0.0
	for layer: Node2D in [_geometry, _obstacles]:
		for child: Node in layer.get_children():
			layer.remove_child(child)
			child.queue_free()
	var width: int = WIDTHS[place]
	if place == Place.BRIDGE:
		_add_bridge_floor()
	elif place == Place.KIROVSK:
		_floor_section(0, width, KIROVSK_PROFILE)
	else:
		_solid(Rect2(0, FLOOR, width, 130), _geometry)
	_solid(Rect2(-24, -80, 24, 520), _geometry)
	_solid(Rect2(width, -80, 24, 520), _geometry)
	match place:
		Place.GATE:
			_add_obstacles(SNOW_PILES)
			_gate = _solid(Rect2(SNOW_GATE + 28, 0, 14, FLOOR), _obstacles)
		Place.RIVER:
			_add_obstacles(RIVER_OBSTACLES)
		Place.KIROVSK:
			_reset_yard_threats()
			yard_section = _kirovsk_section(spawn)
			_yard_checkpoint(spawn, photo, false)
	OBSTACLES.add_to(_obstacles, ROUTE_OBSTACLES.get(place, []), floor_y)
	SIDE_ROUTE.add_walk_tokens(_obstacles, WALK_TOKENS.get(place, []), _side_tokens, place, floor_y)
	player.fall_limit_y = 390
	player.facing = facing
	player.body.scale.x = facing
	player.footstep_sound = &"step" if place in [Place.HALL, Place.PLATFORM, Place.FOYER] else &"snow_step"
	player.footstep_pitch = 0.95 if place == Place.STATION else 1.0
	player.position = Vector2(spawn, floor_y(spawn) - FEET)
	player.visible = place != Place.RIDE
	player.velocity = Vector2.ZERO
	player.knockback_timer = 0.0
	_last_print = spawn
	camera.frame_world(Rect2i(0, 0, width, 360))
	camera.snap_to_player()
	_checkpoint(spawn)
	_update_music()
	_ambient.stop()
	if place == Place.ARENA:
		get_tree().create_timer(0.25, false).timeout.connect(_prepare_arena_chapter)
		var chant: AudioStreamWAV = preload("res://assets/sounds/sfx/arena_chant.wav").duplicate()
		chant.loop_mode = AudioStreamWAV.LOOP_FORWARD
		chant.loop_end = roundi(chant.get_length() * chant.mix_rate)
		_ambient.stream = chant
		_ambient.volume_db = -30
		_ambient.play()
	elif place == Place.RIDE:
		if not _sound_cache.has(&"ride"):
			_sound_cache[&"ride"] = CUES.white_nights(&"ride", 5.0, true)
		_ambient.stream = _sound_cache[&"ride"]
		_ambient.volume_db = -21
		_ambient.play()
	elif place == Place.STATION:
		if not _sound_cache.has(&"station_traffic"):
			_sound_cache[&"station_traffic"] = CUES.white_nights(&"traffic", 5.0, true)
		_ambient.stream = _sound_cache[&"station_traffic"]
		_ambient.volume_db = -21
		_ambient.play(ambience_position)
	elif place == Place.BRIDGE or place == Place.RIVER:
		if not _sound_cache.has(&"bridge_wind"):
			_sound_cache[&"bridge_wind"] = CUES.white_nights(&"traffic", 4.0, true)
		_ambient.stream = _sound_cache[&"bridge_wind"]
		_ambient.volume_db = -29
		_ambient.play()
	if place not in [Place.HALL, Place.PLATFORM]:
		_voice.stop()
	JVCR.place_on(_scenery, Levels.CHAPTER_FIVE, StringName(Place.keys()[place]))
	_scenery.refresh_background()
	_update_ball_art()
	_actors.queue_redraw()
	_refresh_yard_decor()
	_fit_labels()
	_refresh_ui()


func _update_music() -> void:
	Sfx.music.chase(false)
	Sfx.music.cancel_cue()
	Sfx.music.duck(&"station_announcement", 0.0)
	Sfx.music.duck(&"marat_speaker", 0.0, true)
	Sfx.music.duck(&"ticket_scan", 0.0, true)
	if place != Place.KIROVSK:
		Sfx.music.remove_speaker(&"tire_shop", true)
	if place == Place.FOYER and Sfx.music.has_speaker(&"arena_entry"):
		Sfx.music.speaker(&"arena_entry", player, player.position + Vector2(-35, -20), 960.0)
	if place != Place.ARENA:
		Sfx.music.remove_speaker(&"arena_entry", place != Place.FOYER)
	match place:
		Place.STATION, Place.HALL, Place.PLATFORM, Place.GATE:
			Sfx.music.zone(self, &"station")
			Sfx.music.prepare(&"station_cue")
		Place.KIROVSK:
			Sfx.music.zone(self, &"kirovsk")
			Sfx.music.speaker(&"tire_shop", player, _marat_speaker_position(), MARAT_SPEAKER_RADIUS)
			_update_marat_music()
		Place.ARENA:
			Sfx.music.zone(self, &"")
			Sfx.music.speaker(&"arena_entry", player, Vector2(ARENA_DOOR, FLOOR - 45), 960.0)
		Place.FOYER:
			Sfx.music.zone(self, &"arena_warmup", player, Vector2(320, FLOOR - 45), 850.0)
		_:
			Sfx.music.zone(self, &"")
			if place == Place.RIVER:
				Sfx.music.prepare(&"chase")


func _prepare_arena_chapter() -> void:
	if place in [Place.ARENA, Place.FOYER]:
		UiRouter.prepare_stage(self, Levels.CHAPTER_SIX, "PackedScene")


func _marat_speaker_position() -> Vector2:
	return Vector2(MARAT, floor_y(MARAT) - 38)


func _update_marat_music() -> void:
	var speaker_audible := Sfx.music.has_speaker(&"tire_shop") \
			and player.global_position.distance_to(_marat_speaker_position()) < MARAT_SPEAKER_RADIUS
	Sfx.music.duck(&"marat_speaker", -80.0 if speaker_audible else 0.0, true)


func _solid(rect: Rect2, parent: Node2D) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_mask = 0
	body.position = rect.get_center()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	return body


func _add_obstacles(rects: Array[Rect2]) -> void:
	for rect: Rect2 in rects:
		_solid(rect, _obstacles)


func _add_bridge_floor() -> void:
	var left := 0.0
	for gap: Vector2 in BRIDGE_GAPS:
		_floor_section(left, gap.x, BRIDGE_PROFILE)
		left = gap.y
	_floor_section(left, WIDTHS[Place.BRIDGE], BRIDGE_PROFILE)


func _floor_section(left: float, right: float, profile: Array[Vector2]) -> void:
	var outline := PackedVector2Array([Vector2(left, floor_y(left))])
	for point: Vector2 in profile:
		if point.x > left and point.x < right:
			outline.append(point)
	outline.append(Vector2(right, floor_y(right)))
	outline.append(Vector2(right, 410))
	outline.append(Vector2(left, 410))
	var collider := CollisionPolygon2D.new()
	collider.polygon = outline
	var body := StaticBody2D.new()
	body.collision_mask = 0
	body.add_child(collider)
	_geometry.add_child(body)


func floor_y(x: float) -> float:
	if place in [Place.BRIDGE, Place.KIROVSK]:
		var profile := BRIDGE_PROFILE if place == Place.BRIDGE else KIROVSK_PROFILE
		for i: int in range(1, profile.size()):
			var right: Vector2 = profile[i]
			if x <= right.x:
				var left: Vector2 = profile[i - 1]
				return lerpf(left.y, right.y, clampf(inverse_lerp(left.x, right.x, x), 0, 1))
	return FLOOR


func _checkpoint(x: float, announce: bool = false) -> void:
	GameState.set_checkpoint(Vector2(x, floor_y(x) - FEET))
	if announce:
		Sfx.play(&"checkpoint")


func _near(x: float, radius: float = 34.0) -> bool:
	var pos := player.position
	return absf(pos.x - x) < radius and pos.y > floor_y(pos.x) - 35


func _physics_process(delta: float) -> void:
	if UiRouter.is_busy():
		return
	clock += delta
	_cue_time = move_toward(_cue_time, 0, delta)
	snow_sweep = move_toward(snow_sweep, 0, delta * 1.5)
	if not _busy and not complete:
		_advance(delta)
	_update_ui_state()


func _process(delta: float) -> void:
	if UiRouter.is_busy():
		return
	if place == Place.RIVER:
		_update_ball_art()
	if Settings.background_animations or _last_print != _painted_print \
			or place not in [Place.RIVER, Place.ARENA]:
		_painted_print = _last_print
		_actors.queue_redraw()
	if not _yard_decor.visible:
		return
	var view := _yard_camera_rect()
	var old := _yard_decor.yard_view
	_yard_decor_age += delta / maxf(Engine.time_scale, 0.001)
	# Refill the drawn margin before a camera snap, resize or turn exposes a new strip.
	var margin_exposed := not old.encloses(view.grow(12.0)) or old.size != view.grow(72.0).size
	var interval := 1.0 / 18.0 if Settings.world_resolution == 0 else 0.0
	var snow_in_motion := Settings.background_animations and Settings.decorative_effects > 0
	if margin_exposed or (_yard_decor_age >= interval and (_yard_print_dirty or snow_in_motion)):
		_refresh_yard_decor()


func _yard_camera_rect() -> Rect2:
	var extent := get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - extent * 0.5, extent)


func _refresh_yard_decor() -> void:
	_yard_decor.visible = place == Place.KIROVSK and not _legacy_yard_decor and (
		Settings.decorative_effects > 0)
	if not _yard_decor.visible:
		return
	_yard_decor.yard_view = _yard_camera_rect().grow(72.0)
	_yard_decor.yard_snow_time = clock
	_yard_decor_age = 0.0
	_yard_print_dirty = false
	_yard_decor.queue_redraw()


func _advance(delta: float) -> void:
	var x := player.position.x
	match place:
		Place.STATION:
			if absf(player.velocity.x) > 1:
				reaching_ticket = false
		Place.HALL, Place.PLATFORM:
			_update_announcements(delta)
		Place.GATE:
			if shovelfuls == 3 and x > 758:
				_ride(Place.RIVER, 95, "ВОКЗАЛ → ПЛОЩАДЬ БУХГОЛЬЦА")
		Place.RIVER:
			_update_ball(delta, x)
		Place.BRIDGE:
			_update_bridge(delta, x)
		Place.KIROVSK:
			_update_yard(delta, x)
		Place.ARENA:
			_ambient.volume_db = lerpf(-30, -11, clampf(x / ARENA_DOOR, 0, 1))
			if x >= ARENA_DOOR and player.position.y > FLOOR - 34:
				_finish()
	x = player.position.x
	if Settings.decorative_effects > 0 and player.is_on_floor() and absf(x - _last_print) > 10 \
			and place not in [Place.HALL, Place.PLATFORM, Place.FOYER]:
		_last_print = x
		prints.append(Vector2(x, floor_y(x) + 2))
		_yard_print_dirty = true
		if prints.size() > 55:
			prints.pop_front()


func _update_announcements(delta: float) -> void:
	_announcement_in -= delta
	if _announcement_in > 0:
		return
	delayed_minutes += 1
	_announcement_in = 9.0
	_voice.stream = preload("res://assets/sounds/sfx/delayed_departure.wav")
	_voice.play()
	Sfx.music.duck(&"station_announcement", -8.0)
	_show_cue("Время отправления изменено · %s" % departure_time(), 4.0)


func departure_time() -> String:
	var minutes: int = (DEPARTURE + delayed_minutes) % (24 * 60)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func _update_ball(delta: float, x: float) -> void:
	if x > 1845:
		_set_place(Place.BRIDGE, 75)
		if ball_started:
			Sfx.music.cue(&"bridge")
		Sfx.play(&"checkpoint")
		return
	if ball_finished:
		return
	if not ball_started:
		if x >= BALL_START:
			ball_started = true
			Sfx.music.chase(true)
			Sfx.music.prepare(&"bridge")
			_checkpoint(BALL_START - 36, true)
			_effects.stream = BALL_CREAK
			_effects.play()
		return
	if ball_drop < 1.0:
		ball_drop = minf(1.0, ball_drop + delta / 0.76)
		ball_x = BALL_PEDESTAL + 46 * ball_drop
		return
	var previous := ball_x
	ball_x = minf(BALL_END, ball_x + 179 * delta)
	if ball_x >= BALL_END:
		ball_finished = true
		Sfx.music.chase(false)
		_effects.stream = BALL_SLAM
		_effects.play()
		_checkpoint(BALL_END + 60, true)
		_show_cue("Шар ударился об ограждение. К тротуару моста через площадь →", 4.0)
	elif x + BALL_RADIUS + 8 > previous and x - BALL_RADIUS - 8 < ball_x:
		player.hurt()


func _update_ball_art() -> void:
	_stone_art.visible = place == Place.RIVER
	if not _stone_art.visible:
		return
	var height: float = lerpf(BALL_MOUNT, FLOOR, ball_drop) - BALL_RADIUS
	_stone_art.position = Vector2(ball_x, height + (4.0 if ball_finished else 0.0))
	_fresco_art.rotation = (ball_x - BALL_PEDESTAL) / BALL_RADIUS


func bridge_wind_at(x: float) -> Wind:
	if x < BRIDGE_DECK or x >= LEFT_BANK:
		return Wind.CALM
	var section := 0
	for gap: Vector2 in BRIDGE_GAPS:
		if x >= gap.x - 130 and x <= gap.y + 78:
			var phase := fposmod(wind_age + section * 1.31, WIND_PERIOD)
			if phase >= WIND_GUST:
				return Wind.GUST
			if phase >= WIND_WARNING:
				return Wind.WARNING
			return Wind.CALM
		section += 1
	return Wind.CALM


func _update_bridge(delta: float, x: float) -> void:
	wind_age += delta
	var previous := wind
	wind = bridge_wind_at(x)
	if previous != wind and wind == Wind.GUST:
		_effect(&"creak", 0.9)
	if wind != Wind.CALM:
		snow_sweep = 0.95 if wind == Wind.GUST else 0.38
	if wind == Wind.GUST:
		player.move_and_collide(Vector2(-260 * delta, 0))
	if x >= DESCENT_END and not left_checkpoint:
		left_checkpoint = true
		_checkpoint(DESCENT_END + 22, true)
		_show_cue("Левый берег · поворот к Старому Кировску →", 3.5)
	if x > WIDTHS[Place.BRIDGE] - 62:
		_set_place(Place.KIROVSK, 82)


func _update_yard(delta: float, x: float) -> void:
	var section := _kirovsk_section(x)
	if section != yard_section:
		yard_section = section
		match section:
			1: _show_cue("С кольца на Володарского →", 2.6)
			2: _show_cue("Поворот на Димитрова · дальше путепровод →", 3.0)
			4: _show_cue("Поворот с Сибирской на Профинтерна →", 3.0)
			5: _show_cue("Через Кошевого к площади перед администрацией →", 3.0)
			6: _show_cue("По проезду на площадку шиномонтажа →", 3.0)
	for point: float in KIROVSK_CHECKPOINTS:
		if x >= point and point > yard_checkpoint_x:
			_yard_checkpoint(point, photo)
	_update_yard_threats(delta, x)
	if photo == Photo.HELD and x >= THEFT:
		_set_yard_photo(Photo.STOLEN)
		runner_x = THEFT + 17
		_effect(&"creak")
		_show_cue("Парень выхватил фотографию. За ним!", 2.1)
	if photo == Photo.STOLEN:
		runner_x = minf(DROP, runner_x + delta * 212)
		if runner_x >= DROP:
			_set_yard_photo(Photo.DROPPED)
			_effect(&"ice")
			_show_cue("Фотография на площадке у ворот.", 2.8)
	_update_marat_music()
	if marat_spoken and x >= KIROVSK_STOP:
		_ride(Place.ARENA, 72, "СТАРЫЙ КИРОВСК → ХК «АВАНГАРД»")


func _kirovsk_section(x: float) -> int:
	var turns := [VOLODARSKOGO_TURN, DIMITROVA_TURN, 2330.0, PROF_INTERSECTION,
		ADMIN_APPROACH, WORKSHOP_TURN, 3850.0]
	for i: int in turns.size():
		if x < turns[i]:
			return i
	return turns.size()


func _set_yard_photo(stage: Photo) -> void:
	photo = stage
	yard_checkpoint_photo = stage


func _yard_checkpoint(x: float, stage: Photo, announce: bool = true) -> void:
	_set_yard_photo(stage)
	yard_checkpoint_x = x
	_checkpoint(x, announce)


func _reset_yard_threats() -> void:
	yard_time = 0
	patrol_x.assign([565.0, 1630.0])
	patrol_facing.fill(-1.0)
	patrol_alert.fill(0.0)
	patrol_chase.fill(0.0)
	patrol_cooldown.fill(0.0)
	dog_elapsed.fill(-1.0)
	runner_x = THEFT + 17


func _yard_sheltered(x: float) -> bool:
	for passage: Vector2 in YARD_SHELTERS:
		if x >= passage.x and x <= passage.y:
			return true
	return false


func dog_position(index: int, member: int) -> float:
	var path: Vector2 = DOG_RUNS[index]
	var rush := dog_elapsed[index] - DOG_WARNING - member * DOG_STAGGER
	if rush <= DOG_ATTACK:
		return lerpf(path.x, path.y, clampf(rush / DOG_ATTACK, 0, 1))
	return lerpf(path.y, path.x, clampf((rush - DOG_ATTACK) / 1.25, 0, 1))


func _update_yard_threats(delta: float, x: float) -> void:
	yard_time += delta
	var sheltered := _yard_sheltered(x)
	var low := player.position.y > floor_y(x) - 33.0
	for i: int in patrol_x.size():
		var path: Vector2 = PATROL_ROUTES[i]
		var previous := patrol_x[i]
		var patrol_target := lerpf(path.x, path.y, 0.5 + 0.5 * cos(yard_time * TAU / 7.2))
		patrol_cooldown[i] = maxf(0, patrol_cooldown[i] - delta)
		if patrol_chase[i] > 0:
			patrol_chase[i] -= delta
			if sheltered or absf(patrol_x[i] - x) > 170 or patrol_chase[i] <= 0:
				patrol_chase[i] = 0
				patrol_cooldown[i] = 1.65
			else:
				patrol_x[i] = move_toward(patrol_x[i], clampf(x, path.x - 22, path.y + 24), 130 * delta)
				if low and absf(patrol_x[i] - x) < 18:
					player.hit_by_enemy(patrol_x[i])
					patrol_chase[i] = 0
					patrol_cooldown[i] = 1.65
		elif patrol_cooldown[i] <= 0 and not sheltered and absf(patrol_x[i] - x) < 84:
			if is_zero_approx(patrol_alert[i]):
				_show_cue("Патруль заметил Гену · можно отойти в проезд", 1.25)
			patrol_alert[i] += delta
			if patrol_alert[i] >= 0.55:
				patrol_alert[i] = 0
				patrol_chase[i] = 2.0
		else:
			patrol_alert[i] = 0
			patrol_x[i] = move_toward(patrol_x[i], patrol_target, 74 * delta)
		if not is_equal_approx(previous, patrol_x[i]):
			patrol_facing[i] = signf(patrol_x[i] - previous)
	for i: int in DOG_RUNS.size():
		var path: Vector2 = DOG_RUNS[i]
		if dog_elapsed[i] < 0.0:
			if x >= path.y - 72 and x <= path.x + 24:
				dog_elapsed[i] = 0.0
				_effect(&"bark", 0.8)
				_show_cue("Лай · собаки у открытых ворот", DOG_WARNING)
			continue
		dog_elapsed[i] += delta
		if dog_elapsed[i] >= DOG_WARNING + DOG_ATTACK + DOG_REST:
			dog_elapsed[i] = -1.0
			continue
		if sheltered or not low:
			continue
		for member: int in DOG_MEMBERS:
			var rush_age := dog_elapsed[i] - DOG_WARNING - member * DOG_STAGGER
			if rush_age >= 0 and rush_age < DOG_ATTACK and absf(dog_position(i, member) - x) < 17:
				player.hit_by_enemy(dog_position(i, member))
				break


func _ride(next: Place, spawn: float, caption: String) -> void:
	_freeze(true)
	ride_caption = caption
	_set_place(Place.RIDE, 320)
	if next == Place.ARENA and OS.get_environment("OMSK_ROUTE_PREFETCH") != "off":
		UiRouter.prepare_stage(self, ROUTE_BACKGROUND)
	await get_tree().create_timer(2.6, false, true).timeout
	_set_place(next, spawn)
	_freeze(false)


func restart_checkpoint() -> Dictionary:
	if place != Place.KIROVSK or yard_checkpoint_x <= 0:
		return {}
	return {"yard_photo": yard_checkpoint_photo, "yard_x": yard_checkpoint_x, "marat_spoken": marat_spoken}


func _retry() -> void:
	Sfx.music.chase(false)
	match place:
		Place.RIVER:
			if not ball_finished:
				ball_started = false
				ball_x = BALL_PEDESTAL
				ball_drop = 0
				_show_cue("Шар снова на постаменте. Перепрыгивай препятствия.", 2.5)
		Place.BRIDGE:
			wind_age = 0.0
			wind = Wind.CALM
			snow_sweep = 0.0
			_show_cue("Снег и вороны предупреждают о порыве.", 2.8)
		Place.KIROVSK:
			_reset_yard_threats()
			if yard_checkpoint_x > 0:
				photo = yard_checkpoint_photo
				_show_cue("Чекпоинт · патрули и стаи вернулись на исходные места", 2.8)
	camera.snap_to_player.call_deferred()


func _show_cue(message: String, seconds: float) -> void:
	_cue = message
	_cue_time = seconds
	objective_changed.emit()


func _action() -> String:
	match place:
		Place.STATION:
			if _near(HALL_DOOR, 45):
				return "Войти в вокзал"
		Place.HALL:
			if ticket_scanned and photo == Photo.ABSENT and _near(LOST_FOUND, 44):
				return "Обратиться в бюро находок"
			if not ticket_scanned and _near(913, 53):
				return "К перрону"
			if photo == Photo.HELD and _near(112, 48):
				return "На улицу"
		Place.PLATFORM:
			if not ticket_scanned and _near(READER, 42):
				return "Сканировать билет"
			if ticket_scanned and _near(102, 51):
				return "Вернуться в зал"
		Place.GATE:
			if shovelfuls < 3 and _near(SNOW_GATE, 40):
				return "Расчистить калитку  %d/3" % shovelfuls
		Place.KIROVSK:
			if photo == Photo.DROPPED and _near(DROP, 37):
				return "Поднять фотографию"
			if photo == Photo.RECOVERED and not marat_spoken and _near(MARAT, 45):
				return "Показать фото Марату"
		Place.FOYER:
			if complete:
				return "К выбору глав"
	return ""


func interact() -> void:
	if _busy or UiRouter.is_busy():
		return
	var action := _action()
	match action:
		"Войти в вокзал":
			_set_place(Place.HALL, 77)
		"К перрону":
			_set_place(Place.PLATFORM, 78)
		"Вернуться в зал":
			_set_place(Place.HALL, 885, -1)
		"Сканировать билет":
			_scan_ticket()
		"Обратиться в бюро находок":
			_lost_found()
		"На улицу":
			_set_place(Place.GATE, 91)
			_say([["Ильдар", "Я снег к калитке сгребал. Теперь она не открывается. Поможешь?"]], "Помочь")
		"Поднять фотографию":
			photo = Photo.RECOVERED
			Sfx.play(&"ui_tick")
			_yard_checkpoint(DROP + 26, Photo.RECOVERED)
		"Показать фото Марату":
			_marat()
		"К выбору глав":
			GameState.go_to_scene(SELECT, true)
		_:
			if action.begins_with("Расчистить калитку"):
				_clear_snow()
	_refresh_ui()


func _release_gate() -> void:
	_gate.queue_free()
	_gate = null


func _clear_snow() -> void:
	shovelfuls += 1
	snow_sweep = 0.9
	Sfx.play(&"snow_step")
	_scenery.queue_redraw()
	if shovelfuls == 3:
		_release_gate()
		_say([["Ильдар", "Вот теперь открывается. За калиткой остановка. Доедешь до площади Бухгольца, там выход к Иртышу."]], "К остановке")


func _freeze(active: bool) -> void:
	_busy = active
	for action: StringName in GameState.MOVE_ACTIONS:
		Input.action_release(action)
	player.velocity = Vector2.ZERO
	player.set_physics_process(not active and not complete)
	$TouchControls.visible = not active and not complete
	_buttons.visible = not active
	objective_changed.emit()


func _say(lines: Array, caption: String = "Готово") -> void:
	_freeze(true)
	_dialogue = TALK.new()
	_dialogue.play(_layer, lines, {}, caption)
	await _dialogue.closed
	_dialogue = null
	_freeze(false)


func _scan_ticket() -> void:
	_freeze(true)
	ticket_scanned = true
	Sfx.music.duck(&"ticket_scan", -68.0, true)
	ticket_visible = true
	Sfx.play(&"ui_tick")
	await get_tree().create_timer(0.55, false).timeout
	for length: int in range(DESTINATION.length() - 1, -1, -1):
		ticket_text = DESTINATION.left(length)
		await get_tree().create_timer(0.10, false).timeout
	ticket_text = "ОМСК"
	Sfx.music.cue(&"station_cue")
	await _say([
		["Гена", "Вагон тот же. Место то же. Почему до Омска?"],
		["Гена", "И на бумаге тоже. Нужно спросить в бюро находок."],
	], "К бюро находок")
	ticket_visible = false
	Sfx.music.duck(&"ticket_scan", 0.0, true)


func _lost_found() -> void:
	photo_visible = true
	await _say([
		["Бюро находок", "У Политеха нашли выцветший билет. Принесли фотографию и оставили адрес шиномонтажа в Старом Кировске."],
		["Гена", "Тридцать шестое. Как у меня. Это билет Двойника."],
	], "Забрать фото")
	photo_visible = false
	photo = Photo.HELD


func _marat() -> void:
	await _say([
		["Марат", "Узнаю. Билет забрал Дамир Шарипзянов, капитан ХК «Авангард». На удачу перед матчем."],
		["Гена", "И зачем хоккеисту билет до Петербурга?"],
		["Марат", "Говорит, с ним прёт. Ты у него после матча спроси."],
		["Гена", "У меня поезд до конца матча."],
		["Марат", "Ну тогда до матча."],
		["Марат", "Дойди до остановки и садись до ХК «Авангард». Оттуда через площадь к зрительскому входу."],
	], "К арене")
	marat_spoken = true
	_yard_checkpoint(MARAT, Photo.RECOVERED, false)


func _finish() -> void:
	_set_place(Place.FOYER, 320)
	complete = true
	_freeze(false)
	GameState.finish_level(level_path)
	GameState.enter_untimed_play()
	var next := Levels.next_main(level_path)
	if not next.is_empty():
		GameState.chapter_handoff = {"path": next, "position": player.position, "facing": player.facing}
		GameState.change_level(next)


func _objective() -> String:
	match place:
		Place.STATION: return "Глава 5 · Бесы  /  Подойди к главному входу"
		Place.HALL:
			if not ticket_scanned: return "Через зал к выходу на перрон →"
			if photo == Photo.ABSENT: return "← Бюро находок"
			return "← К выходу на площадь"
		Place.PLATFORM:
			return "← Вернись в зал" if ticket_scanned else "Состав уже стоит · проверь билет у сканера →"
		Place.GATE: return "К Ильдару у калитки →" if shovelfuls < 3 else "Через калитку к автобусу →"
		Place.RIVER:
			if ball_finished: return "К Ленинградской площади и подъёму на мост →"
			if ball_started: return "Шар катится следом · перепрыгивай препятствия →"
			return "Мимо «Державы» к Иртышу →"
		Place.BRIDGE:
			if left_checkpoint:
				if player.position.x < PARK_TURN: return "К повороту с Ленинградского проспекта →"
				if player.position.x < SUVOROV_APPROACH: return "Пешеходной дорожкой вдоль парка →"
				return "По улице Суворова к кварталу →"
			if player.position.x < BRIDGE_DECK: return "Вдоль подпорной стены · на тротуар моста →"
			if player.position.x > LEFT_BANK: return "По спуску на левый берег Иртыша →"
			return "Дождись паузы и перепрыгни разрыв →"
		Place.KIROVSK:
			if photo == Photo.STOLEN: return "Догони парня с фотографией →"
			if photo == Photo.DROPPED: return "Подбери фотографию у шиномонтажа"
			if marat_spoken: return "К остановке «Администрация Кировского округа» →"
			if photo == Photo.RECOVERED: return "Марат ждёт у шиномонтажа →"
			return ["По Суворова к кольцу →", "По Володарского до Димитрова →",
				"Через Граничную к путепроводу →", "С Торговой на Сибирскую →",
				"По Профинтерна до Кошевого →", "Вдоль площади к шиномонтажу →",
				"На площадку шиномонтажа →", "К остановке →"][yard_section]
		Place.ARENA: return "Через площадь к зрительскому входу № 3 →"
		Place.FOYER: return "Бесы · глава пройдена"
	return ""


# The same point/radius tests as interact() define the zone boundaries,
# including the height along the sloped floor and overlapping actions.
func _interaction_zone() -> int:
	var x := player.position.x
	match place:
		Place.STATION: return int(_near(HALL_DOOR, 45))
		Place.HALL:
			return int(_near(LOST_FOUND, 44)) | (int(_near(913, 53)) << 1) \
				| (int(_near(112, 48)) << 2) | (int(x < 168) << 3)
		Place.PLATFORM: return int(_near(READER, 42)) | (int(_near(102, 51)) << 1)
		Place.GATE: return int(_near(SNOW_GATE, 40))
		Place.RIVER: return int(x > 595)
		Place.BRIDGE:
			return int(x < BRIDGE_DECK) | (int(x > LEFT_BANK) << 1) \
				| (int(x >= PARK_TURN) << 2) | (int(x >= SUVOROV_APPROACH) << 3)
		Place.KIROVSK:
			if photo == Photo.DROPPED:
				return int(_near(DROP, 37))
			if photo == Photo.RECOVERED and not marat_spoken:
				return int(_near(MARAT, 45)) << 1
		Place.ARENA: return int(x < 575)
	return 0


func _objective_state() -> Array:
	return [place, photo, ticket_scanned, shovelfuls, ball_started, ball_finished,
		left_checkpoint, yard_section, marat_spoken, wind, _cue_time > 0.0, _busy, complete]

func _update_ui_state() -> void:
	if _interaction_zone() != _ui_zone:
		interaction_zone_changed.emit()
	elif _objective_state() != _ui_story:
		objective_changed.emit()


func _refresh_ui() -> void:
	_ui_zone = _interaction_zone()
	_ui_story = _objective_state()
	var title := TITLES[place]
	if place == Place.HALL and player.position.x < 168:
		title = "Омск-Пассажирский · тамбур"
	elif place == Place.RIVER and player.position.x > 595:
		title = "Иртышская набережная" if not ball_finished else "Ленинградская площадь"
	elif place == Place.BRIDGE and player.position.x >= PARK_TURN:
		title = "Левый берег · к Старому Кировску" if player.position.x < SUVOROV_APPROACH else "Улица Суворова"
	elif place == Place.KIROVSK:
		title = ["Улица Суворова", "Улица Володарского", "Димитрова · Граничная",
			"Карбышево-1 · Торговая", "Улица Профинтерна", "Профинтерна, 15",
			"Шиномонтаж Марата", "Улица Бетховена"][yard_section]
	if _title.text != title:
		_title.text = title
	_title.visible = place != Place.ARENA or player.position.x < 575
	_hint.visible = _title.visible
	var hint := _objective()
	if _hint.text != hint:
		_hint.text = hint
	var status := _cue if _cue_time > 0 else ""
	if place == Place.BRIDGE and wind != Wind.CALM:
		status = "Вороны взлетели · подожди" if wind == Wind.WARNING else "Порыв ветра"
	if _status.text != status:
		_status.text = status
	var action := "" if _busy else _action()
	if _act.text != action:
		_act.text = action
	_act.visible = not action.is_empty()
