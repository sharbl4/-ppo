extends Node2D

const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const INK := Color("252a30")
const SNOW := Color("e8edf0")
const GOLD := Color("d3a64a")
const RED := Color("b83232")
const BLUE := Color("397b9b")
const BODY_HALF := Vector2(8, 12)

enum Kind { STEAM, SNOWBALL, CAR }
enum Phase { ARMED, WARNING, ACTIVE, CLEAR }

const WARNING_TIME: float = 0.70
const ACTIVE_TIME: Array[float] = [0.72, 0.62, 1.10]
const TRIGGER_DISTANCE: Array[float] = [144.0, 149.0, 170.0]
const SIGN_LABELS: Array[String] = ["ПАР", "УБОРКА СНЕГА", "ВЫЕЗД"]

var hero: Player
var kind: Kind
var warning_sound: AudioStream
var phase: Phase = Phase.ARMED
var _age: float = 0.0
var _hit: bool = false
var _cue: AudioStreamPlayer2D


func _ready() -> void:
	z_index = -1
	_cue = AudioStreamPlayer2D.new()
	_cue.bus = &"SFX"
	_cue.max_distance = 330.0
	_cue.attenuation = 1.2
	_cue.volume_db = -5.0
	_cue.stream = warning_sound
	add_child(_cue)


func _physics_process(delta: float) -> void:
	if not hero.visible or not hero.is_physics_processing():
		return
	var local_hero: Vector2 = to_local(hero.global_position)
	var distance: float = absf(local_hero.x)
	match phase:
		Phase.ARMED:
			if distance <= TRIGGER_DISTANCE[kind]:
				phase = Phase.WARNING
				_age = 0.0
				_cue.play()
				queue_redraw()
		Phase.WARNING:
			_age += delta
			if _age >= WARNING_TIME:
				_age = 0.0
				phase = Phase.ACTIVE
			queue_redraw()
		Phase.ACTIVE:
			_age += delta
			if _age >= ACTIVE_TIME[kind]:
				phase = Phase.CLEAR
			else:
				var collision: Rect2 = _danger(progress())
				var player_rect := Rect2(local_hero - BODY_HALF, BODY_HALF * 2.0)
				if not _hit and collision.has_area() and collision.intersects(player_rect):
					_hit = true
					hero.hit_by_enemy(to_global(collision.get_center()).x)
			queue_redraw()
		Phase.CLEAR:
			# Let the player wait and cross safely. Reset only when they walk away.
			if distance > TRIGGER_DISTANCE[kind] + 24.0:
				phase = Phase.ARMED
				_hit = false
				queue_redraw()


func progress() -> float:
	return clampf(_age / ACTIVE_TIME[kind], 0.0, 1.0) if phase == Phase.ACTIVE else 0.0


func _snow_x(t: float) -> float:
	return roundf(lerpf(39.0, -40.0, t))


func _car_depth(t: float) -> float:
	return smoothstep(0.0, 0.27, t) * (1.0 - smoothstep(0.54, 1.0, t))


func _car_rear(depth: float) -> Vector2:
	return Vector2(lerpf(13.0, 0.0, depth), lerpf(-56.0, 6.0, depth)).round()


func _danger(t: float) -> Rect2:
	match kind:
		Kind.STEAM:
			var h: float = 23.0 * minf(smoothstep(0.0, 0.18, t), 1.0 - smoothstep(0.83, 1.0, t))
			return Rect2(-12, -h, 24, h)
		Kind.SNOWBALL:
			return Rect2(_snow_x(t) - 9, -15, 18, 15)
		_:
			var depth: float = _car_depth(t)
			if depth < 0.82:
				return Rect2()
			var rear: Vector2 = _car_rear(depth)
			return Rect2(rear.x - 16, rear.y - 30, 32, 30)


func _draw() -> void:
	var warns: bool = phase == Phase.WARNING
	var active: bool = phase == Phase.ACTIVE
	var danger_width: float = [32.0, 102.0, 48.0][kind]
	if warns or active:
		for x: int in range(roundi(-danger_width / 2.0), roundi(danger_width / 2.0), 8):
			_box(x, -2, 5, 2, GOLD)
	var sign_offset: float = [24.0, -48.0, 34.0][kind]
	_draw_sign(sign_offset, warns or active)
	match kind:
		Kind.STEAM: _draw_steam(progress(), warns, active)
		Kind.SNOWBALL: _draw_snow(progress(), warns, active)
		Kind.CAR: _draw_car(progress(), warns, active)


func _draw_sign(x: float, signal_on: bool) -> void:
	var color: Color = GOLD if signal_on else Color("ded8bc")
	_box(x - 1, -27, 3, 22, Color("64747b"))
	_poly([Vector2(x, -43), Vector2(x + 11, -26), Vector2(x - 11, -26)], INK)
	_poly([Vector2(x, -40), Vector2(x + 8, -28), Vector2(x - 8, -28)], color)
	_box(x - 1, -36, 2, 4, INK)
	_box(x - 1, -31, 2, 2, INK)
	if signal_on:
		var title: String = SIGN_LABELS[kind]
		var label_width: float = ceilf(FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x)
		var left: float = roundf(x - label_width / 2.0)
		_box(left - 4, -57, label_width + 8, 12, INK)
		draw_string(FONT, Vector2(left, -48), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, color)


func _draw_steam(t: float, warns: bool, active: bool) -> void:
	_box(-13, -5, 26, 6, Color("899da5"))
	_box(-10, -4, 20, 4, INK)
	for x: int in range(-9, 10, 4):
		_box(x, -3, 2, 2, Color("a0afb3"))
	if not warns and not active:
		return
	if warns:
		var puff: float = fposmod(_age * 2.5, 1.0)
		_box(-5 + roundf(puff * 4), -7 - roundf(puff * 10), 8, 3, Color(0.92, 0.96, 0.99, 0.62))
		return
	var h: float = _danger(t).size.y
	if h < 7.0:
		return
	_poly([Vector2(-8, -3), Vector2(-12, -h * 0.68), Vector2(-7, -h),
		Vector2(7, -h), Vector2(12, -h * 0.68), Vector2(8, -3)], Color(0.84, 0.92, 0.96, 0.50))
	for i: int in 6:
		var rise: float = fposmod(t * 4.3 + i / 6.0, 1.0)
		var x: float = roundf(sin(rise * 4.0 + i * 2.0) * (2.0 + rise * 5.0))
		var y: float = roundf(lerpf(-5.0, -h, rise))
		var opacity: float = lerpf(0.92, 0.37, rise)
		_box(x - 4, y, 8 + roundf(rise * 4.0), 2, Color(0.93, 0.97, 0.98, opacity))
		_box(x - 2, y - 1, 4 + roundf(rise * 4.0), 1, Color(0.96, 0.98, 0.98, opacity))


func _draw_snow(t: float, warns: bool, active: bool) -> void:
	# Snow blower sits by the curb; the compacted clump crosses the player lane.
	_box(25, -17, 42, 4, Color("829198"))
	_box(45, -32, 22, 14, RED)
	_box(48, -35, 16, 4, Color("a34b42"))
	_box(38, -25, 8, 8, BLUE)
	_box(35, -24, 7, 5, Color("aebdc2"))
	_box(56, -43, 3, 10, INK)
	_box(56, -44, 13, 3, Color("677f86"))
	draw_circle(Vector2(53, -17), 4, INK)
	draw_circle(Vector2(63, -17), 4, INK)
	_box(48, -40, 5, 4, GOLD if warns or active else Color("7c7061"))
	if active:
		var x: float = _snow_x(t)
		var snow_shape := PackedVector2Array([Vector2(-9, 7), Vector2(-10, 0), Vector2(-6, -7),
			Vector2(3, -8), Vector2(9, -3), Vector2(10, 4), Vector2(5, 8), Vector2(-6, 8)])
		var roll: float = -t * TAU * 1.45
		for i: int in snow_shape.size():
			snow_shape[i] = (snow_shape[i].rotated(roll) + Vector2(x, -8)).round()
		draw_colored_polygon(snow_shape, SNOW)
		_box(x + roundf(cos(roll) * 4), -9 + roundf(sin(roll) * 4), 3, 3, Color("a4bbc7"))
		for i: int in 3:
			_box(x + 12 + i * 4, -2 - i % 2 * 3, 2, 2, Color("c8d5da"))


func _draw_car(t: float, warns: bool, active: bool) -> void:
	var depth: float = _car_depth(t)
	var rear: Vector2 = _car_rear(depth)
	var factor: float = lerpf(0.61, 1.0, depth)
	draw_set_transform(rear, 0.0, Vector2(factor, factor))
	_box(-18, -3, 36, 5, Color(0.13, 0.18, 0.22, 0.45))
	_poly([Vector2(-17, -16), Vector2(-11, -28), Vector2(9, -28), Vector2(17, -17),
		Vector2(18, -5), Vector2(-18, -5)], Color("567180"))
	_poly([Vector2(-12, -18), Vector2(-9, -25), Vector2(7, -25), Vector2(12, -18)], Color("91afbe"))
	_box(-16, -14, 32, 6, Color("4b6674"))
	_box(-16, -7, 32, 2, Color("a4afb2"))
	_box(-15, -12, 6, 3, RED)
	_box(9, -12, 6, 3, RED)
	var reverse_light: Color = SNOW if warns or active else Color("90a3a8")
	_box(-11, -12, 2, 2, reverse_light)
	_box(9, -12, 2, 2, reverse_light)
	_box(-4, -10, 8, 3, Color("d3d7d1"))
	_box(-16, -6, 5, 5, INK)
	_box(11, -6, 5, 5, INK)
	draw_set_transform(Vector2.ZERO)


func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


func _poly(points: Array[Vector2], color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)
