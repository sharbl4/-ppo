extends "res://levels/template/level.gd"

const ART = preload("res://levels/story/neftyaniki_view.gd")
const TALK = preload("res://levels/story/chapter_dialogue.gd")
const AUDIO = preload("res://levels/story/chapter_audio.gd")
const HAZARDS = preload("res://levels/story/neftyaniki_hazards.gd")
const DOUBLE = preload("res://levels/story/double_encounter.gd")
const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const THEME: Theme = preload("res://ui/theme/game_theme.tres")
const FLOOR: float = 296.0

enum Place { BUS, REFINERY, NEFTE, MIRA, CAMPUS, COURT, LOBBY, TERMINAL, CROSSING, MIRA_GLIDE, MIRA_FLIGHT }
enum Ride { SEAT, HOLD, APPROACH, INSPECT, EVADE, REQUEST, PHANTOM, ARRIVED }
enum Bird { WAIT, THIEF, DISTRACTED, RETURNED }

const WIDTHS: Array[int] = [640, 920, 1200, 1360, 1660, 1130, 760, 790, 2040, 1510, 1190]
const TITLES: Array[String] = ["Автобус № 73 · до Стрельникова", "Омский НПЗ · проспект Губкина",
	"Нефтезаводская улица", "Проспект Мира", "Кампус ОмГТУ", "Внутренний двор · УЛК-8", "Вестибюль · УЛК-8",
	"Проспект Мира, 9Б · ТК «Терминал»", "Нефтезаводская · переправа",
	"Проспект Мира · подход к «Кристаллу»", "Проспект Мира · к кампусу"]
const RIDER_SHELTERS: Array[float] = [405.0, 480.0, 556.0]
const BUS_FIRST_RAIL: float = 310.0
const BUS_EXIT_BUTTON: float = 565.0
const CONTROLLER_STOP: float = 364.0
const CONTROLLER_OFFSCREEN: float = 660.0
const CONTROLLER_SPEED: float = 143.0
const BIRD_TIN: Vector2 = Vector2(701, 249)
const BIRD_DROP: float = 732.0
const BENCH: float = 581.0
const DOOR: float = 978.0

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
var shot: Dictionary = {}
var _coin_held: bool = false
var _checkpoint_place: Place = Place.NEFTE
var _checkpoint_x: float = 90.0
var double: DOUBLE
var goal: String = ""
var complete: bool = false
var seated: bool = false
var door_open: float = 0.0

var _solids: Node2D
var _hazards: HAZARDS
var _view: Node2D
var _layer: CanvasLayer
var _dialogue: TALK
var _title: Label
var _goal: Label
var _buttons: HBoxContainer
var _act: GameButton
var _alt: GameButton
var _throw: GameButton
var _curtain: ColorRect
var _voice: AudioStreamPlayer
var _sounds: Dictionary[StringName, AudioStreamWAV] = {}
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
	add_child(_hazards)
	double = DOUBLE.new()
	double.hero = player
	double.changed.connect(_on_double_changed)
	_view = ART.new()
	_view.chapter = self
	_view.z_index = -2
	add_child(_view)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	_voice.volume_db = -8
	add_child(_voice)
	_build_ui()
	GameState.life_lost.connect(_life_lost)
	_set_place(Place.BUS, 300)


func _exit_tree() -> void:
	_return_bird_coin()
	super()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_title = _label(20)
	_goal = _label(11)
	_buttons = HBoxContainer.new()
	_buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.add_theme_constant_override(&"separation", 5)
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
	_title.offset_top = insets.y + 43
	_goal.offset_top = insets.y + 67
	_buttons.offset_left = insets.x + 109
	_buttons.offset_right = -insets.z - 77
	_buttons.offset_top = -insets.w - 53
	_buttons.offset_bottom = -insets.w - 9


func _checkpoint(x: float = -1.0) -> void:
	_score_checkpoint = GameState.score
	_checkpoint_place = place
	_checkpoint_x = player.position.x if x < 0.0 else x
	GameState.set_checkpoint(to_global(Vector2(_checkpoint_x, FLOOR - 12.2)))


func _set_place(next: Place, spawn: float) -> void:
	place = next
	scene_age = 0.0
	shot.clear()
	for child: Node in _solids.get_children():
		_solids.remove_child(child)
		child.queue_free()
	var width: float = WIDTHS[place]
	var cutouts: Array[Vector2] = _hazards.configure(StringName(Place.keys()[place]))
	var start: float = 0.0
	for gap: Vector2 in cutouts:
		_solid(Rect2(start, FLOOR, gap.x - start, 160))
		start = gap.y
	_solid(Rect2(start, FLOOR, width - start, 160))
	if place == Place.CROSSING:
		_solid(HAZARDS.CURB, true)
	elif place == Place.MIRA_FLIGHT:
		_solid(HAZARDS.LAUNCH)
	_solid(Rect2(-32, -100, 32, 540))
	_solid(Rect2(width, -100, 32, 540))
	camera.limit_left = 0
	camera.limit_top = -30
	camera.limit_bottom = 375
	camera.limit_right = int(width)
	player.fall_limit_y = 368
	player.speed = _normal_speed
	_move(spawn)
	if place == Place.COURT:
		double.reset()
		snow = 3
		door_open = 0.0
	_hud.set_boss_meter("", 0, 3)
	_title.text = TITLES[place]
	_title.modulate.a = 1
	if _title_motion != null:
		_title_motion.kill()
	_title_motion = create_tween()
	_title_motion.tween_interval(3.0)
	_title_motion.tween_property(_title, ^"modulate:a", 0.0, 0.3)
	_view.queue_redraw()
	match place:
		Place.BUS:
			ride = Ride.SEAT
			ride_age = 0.0
			controller_x = CONTROLLER_OFFSCREEN
			controller_facing = -1.0
			controller_stride = 0.0
			controller_moving = false
			bus_braking = false
			player.hide()
			player.set_physics_process(false)
			$TouchControls.hide()
			goal = "Глава 2 · Двойник"
		Place.REFINERY: goal = "У остановки что-то шуршит"
		Place.NEFTE: goal = "К Политеху по Нефтезаводской"
		Place.CROSSING: goal = "Дождись «Газели» и запрыгни на крышу"
		Place.MIRA: goal = "Пережди транспорт у остановки"
		Place.MIRA_GLIDE: goal = "Подбери крылья и держи прыжок до посадки"
		Place.MIRA_FLIGHT: goal = "Взлети с помоста, когда вороны вернутся на ограду"
		Place.CAMPUS: goal = "Зайди в кампус ОмГТУ"
		Place.COURT: goal = "Во дворе кто-то сидит на лавочке"
		Place.LOBBY: goal = "Глава «Двойник» пройдена"
		Place.TERMINAL: goal = "Сверни с Мира во двор восьмого корпуса"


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


func _move(x: float) -> void:
	_release()
	player.position = Vector2(x, FLOOR - 12.2)
	player.velocity = Vector2.ZERO
	player.knockback_timer = 0
	camera.snap_to_player()


func _release() -> void:
	for action: StringName in GameState.MOVE_ACTIONS:
		Input.action_release(action)


func _travel(next: Place, spawn: float) -> void:
	_traveling = true
	_release()
	player.set_physics_process(false)
	_curtain.show()
	_curtain.modulate.a = 0.0
	var fade: Tween = create_tween()
	fade.tween_property(_curtain, ^"modulate:a", 1.0, 0.16)
	fade.tween_callback(_set_place.bind(next, spawn))
	fade.tween_property(_curtain, ^"modulate:a", 0.0, 0.24)
	await fade.finished
	_curtain.hide()
	player.set_physics_process(true)
	_traveling = false
	match next:
		Place.REFINERY: _start_bird()
		Place.NEFTE, Place.CROSSING, Place.MIRA, Place.MIRA_GLIDE, Place.MIRA_FLIGHT, Place.CAMPUS, Place.TERMINAL, Place.COURT: _checkpoint()
		Place.LOBBY: _finish()


func _say(lines: Array) -> void:
	_busy = true
	_release()
	player.set_physics_process(false)
	_dialogue = TALK.new()
	_dialogue.play(_layer, lines)
	await _dialogue.finished
	_dialogue = null
	_busy = false
	player.set_physics_process(not seated)


func _sound(kind: StringName) -> void:
	if not _sounds.has(kind):
		_sounds[kind] = AUDIO.clip(kind)
	_voice.stream = _sounds[kind]
	_voice.play()


func _physics_process(delta: float) -> void:
	clock += delta
	_view.queue_redraw()
	if _busy or _traveling or UiRouter.is_busy():
		_buttons.hide()
		return
	_buttons.show()
	scene_age += delta
	match place:
		Place.BUS: _ride_tick(delta)
		Place.REFINERY: bird_age += delta
		Place.CROSSING:
			if _checkpoint_x < 280.0 and player.position.x >= 280.0 and player.is_on_floor():
				_checkpoint(280.0)
			elif _checkpoint_x < 985.0 and player.position.x >= 985.0 and player.is_on_floor():
				_checkpoint(985.0)
				goal = "Пережди налёт и следи за люками"
		Place.MIRA_GLIDE:
			if (_checkpoint_place == place and _checkpoint_x < 374.0
					and player.position.x >= 374.0 and player.is_on_floor()):
				_checkpoint(374.0)
			_flight_checkpoints(605.0, 950.0, "Осмотрись у «Кристалла»")
		Place.MIRA_FLIGHT:
			_flight_checkpoints(380.0, 945.0, "Продолжай к кампусу")
		Place.CAMPUS:
			if _checkpoint_place == place and _checkpoint_x < 909.0 and player.position.x >= 909.0 and player.is_on_floor():
				_checkpoint(909.0)
		Place.COURT:
			double.step(delta / Engine.time_scale)
			player.speed = _normal_speed * (0.55 if seated else 1.0)
			if double.hero_missed():
				_retry_duel()
	_advance_shot(delta)
	_update_buttons()


func _flight_checkpoints(takeoff: float, landing: float, next_goal: String) -> void:
	if not player.is_on_floor() or place != _checkpoint_place:
		return
	if _checkpoint_x < takeoff and player.position.x >= takeoff:
		_checkpoint(takeoff)
	elif _checkpoint_x < landing and player.position.x >= landing:
		_checkpoint(landing)
		goal = next_goal


func _near(x: float, radius: float = 38) -> bool:
	return absf(player.position.x - x) <= radius


func _refresh(button: GameButton, label: String, key: String) -> void:
	button.visible = not label.is_empty()
	button.text = label + (" · " + key if not OS.has_feature("mobile") else "")


func _update_buttons() -> void:
	_refresh(_act, _action(), "E")
	_refresh(_alt, _alternative(), "Q")
	var throwing: bool = (place == Place.REFINERY and bird == Bird.THIEF) or (place == Place.COURT and double.phase == DOUBLE.Phase.ICE)
	_refresh(_throw, "Снежок %d" % snow if throwing else "", "F")
	_throw.disabled = snow == 0 or not shot.is_empty()
	_goal.text = goal


func _action() -> String:
	match place:
		Place.BUS:
			match ride:
				Ride.SEAT: return "Встать"
				Ride.HOLD:
					if _near(BUS_FIRST_RAIL, 34): return "Держаться"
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
			if bird == Bird.RETURNED and _near(861): return "По Нефтезаводской"
		Place.NEFTE:
			if _near(1140, 45): return "К переправе"
		Place.CROSSING:
			if _near(1982, 49): return "На проспект Мира"
		Place.MIRA:
			if _near(1298, 46): return "К «Кристаллу»"
		Place.MIRA_GLIDE:
			if _near(1454, 46): return "Дальше по Мира"
		Place.MIRA_FLIGHT:
			if _near(1130, 46): return "К кампусу"
		Place.CAMPUS:
			if _near(1598, 48): return "К «Терминалу»"
		Place.TERMINAL:
			if _near(719, 48): return "Во внутренний двор"
		Place.COURT:
			if double.phase == DOUBLE.Phase.WAIT and _near(BENCH): return "Поговорить"
			if double.phase == DOUBLE.Phase.DEMO and double.demo_ready and _near(BENCH, 105): return "Начать испытание"
			if double.phase == DOUBLE.Phase.ICE and _near(446): return "Набрать снега"
			if double.phase == DOUBLE.Phase.WON:
				if _near(DOOR, 41): return "Войти"
				if _near(BENCH): return "Встать" if seated else "Сесть рядом"
		Place.LOBBY:
			if _near(664, 50) and ResourceLoader.exists(Levels.CHAPTER_THREE): return "Дальше"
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
		Place.NEFTE: _travel(Place.CROSSING, 190)
		Place.CROSSING: _travel(Place.MIRA, 90)
		Place.MIRA: _travel(Place.MIRA_GLIDE, 90)
		Place.MIRA_GLIDE: _travel(Place.MIRA_FLIGHT, 90)
		Place.MIRA_FLIGHT: _travel(Place.CAMPUS, 90)
		Place.CAMPUS: _travel(Place.TERMINAL, 104)
		Place.TERMINAL: _travel(Place.COURT, 414)
		Place.COURT:
			match double.phase:
				DOUBLE.Phase.WAIT: _meet_double()
				DOUBLE.Phase.DEMO: _start_duel()
				DOUBLE.Phase.ICE: _refill()
				DOUBLE.Phase.WON:
					if _near(DOOR, 41): _enter_building()
					else: _sit()
		Place.LOBBY: GameState.change_level(Levels.CHAPTER_THREE)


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
	if not _busy and not _traveling and not _alternative().is_empty():
		_begin_evasion()


func _bus_action() -> void:
	match ride:
		Ride.SEAT:
			player.show()
			player.set_physics_process(true)
			$TouchControls.show()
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
	scene_bump = move_toward(scene_bump, 0.0, delta * 18)
	controller_moving = false
	match ride:
		Ride.HOLD:
			if not bus_braking and ride_age >= 0.9 and ride_age < 2.7:
				bus_braking = true
				_sound(&"bell")
				goal = "Торможение! Держись за поручень"
			if bus_braking and ride_age > 2.7:
				bus_braking = false
				scene_bump = 5.0
				player.velocity.x = 108.0
				player.knockback_timer = 0.14
				_sound(&"brake")
				goal = "Подойди к поручню и держись"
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
			if ride_age >= 1.05:
				left_reflection = true
			if ride_age >= 3.4:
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
		return
	if place == Place.REFINERY and bird == Bird.THIEF:
		bird = Bird.DISTRACTED
		bird_age = 0.0
		_sound(&"tin")
		goal = "Подбери добычу у навеса"
	elif place == Place.COURT:
		double.release_ice()
		_sound(&"tin")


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
	await _say([["Двойник", "Ключи взял?"], ["Гена", "Мама тебе тоже написала?"],
		["Двойник", "Она мне звонит. Я ей отвечаю через раз. Всё собираюсь перезвонить."],
		["Гена", "У него моя зашитая лямка. И билет, только совсем выцвел."]])
	double.demonstrate()
	goal = "Попробуй пройтись и подпрыгнуть · он повторит"


func _start_duel() -> void:
	double.begin()
	_move(444)
	snow = 3
	_on_double_changed()


func _on_double_changed() -> void:
	match double.phase:
		DOUBLE.Phase.COFFEE: goal = "Дойди до метки перед лужей и развернись"
		DOUBLE.Phase.ICE: goal = "Сбей наледь · дойди до метки перед ней"
		DOUBLE.Phase.BOARD: goal = "Прыгни к метке перед доской и остановись"
		DOUBLE.Phase.WON:
			goal = "Войти в 8-й корпус"
			Sfx.play(&"ui_success")
	if double.phase >= DOUBLE.Phase.COFFEE:
		_hud.set_boss_meter("Двойник", maxi(0, int(DOUBLE.Phase.WON) - int(double.phase)), 3)


func _sit() -> void:
	seated = not seated
	_release()
	player.velocity = Vector2.ZERO
	player.visible = not seated
	player.set_physics_process(not seated)


func _life_lost() -> void:
	if GameState.lives == 0 and place >= Place.NEFTE and not complete:
		GameState.reset_lives()
		_retry_walk.call_deferred()


func _retry_walk() -> void:
	GameState.score = _score_checkpoint
	GameState.score_changed.emit(GameState.score)
	_set_place(_checkpoint_place, _checkpoint_x)
	GameState.set_checkpoint(player.global_position)
	goal = "С контрольной точки · " + goal


func _retry_duel() -> void:
	double.reset()
	_move(414)
	snow = 3
	shot.clear()
	_hud.set_boss_meter("", 0, 3)
	goal = "Попробуй ещё раз · площадка и снег восстановлены"
	_sound(&"brake")


func _finish() -> void:
	if complete:
		return
	complete = true
	GameState.finish_level(level_path)
	goal = "Глава «Двойник» пройдена"
	if ResourceLoader.exists(Levels.CHAPTER_THREE):
		GameState.change_level(Levels.CHAPTER_THREE)
	else:
		GameState.enter_untimed_play()
