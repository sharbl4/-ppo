extends Area2D

## Охранник делает рывок после предупреждения, затем даёт окно для прыжка.
signal health_changed(remaining: int, maximum: int)
signal defeated

const MAX_HEALTH: int = 3
const HEAD_Y: float = -46.0
const DASH_SPEED: float = 154.0
const TELL_TIME: float = 0.52
const REST_TIME: float = 0.85
const SKIN: Color = Color("bc8a6f")

enum Phase { READY, TELL, DASH, REST, DOWN }

@export var target: Player
@export var left_limit: float = 5380.0
@export var right_limit: float = 5600.0

var remaining: int = MAX_HEALTH
var active: bool = false
var _phase: Phase = Phase.READY
var _time_left: float = 0.0
var _stomp_lock: float = 0.0
var _direction: float = -1.0
var _stride: float = 0.0


func begin() -> void:
	if active or remaining == 0:
		return
	active = true
	_telegraph()
	health_changed.emit(remaining, MAX_HEALTH)


func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(target) or HitStop.active():
		return
	_stomp_lock = maxf(_stomp_lock - delta, 0.0)
	_time_left -= delta
	match _phase:
		Phase.TELL:
			if _time_left <= 0.0:
				_phase = Phase.DASH
				_time_left = 0.58
		Phase.DASH:
			var next_x: float = clampf(position.x + _direction * DASH_SPEED * delta, left_limit, right_limit)
			_stride += absf(next_x - position.x)
			position.x = next_x
			if _time_left <= 0.0 or is_equal_approx(next_x, left_limit) or is_equal_approx(next_x, right_limit):
				_rest()
		Phase.REST:
			if _time_left <= 0.0:
				_telegraph()
	if overlaps_body(target):
		_contact()


func _process(_delta: float) -> void:
	if active and not HitStop.active():
		queue_redraw()


func _telegraph() -> void:
	_phase = Phase.TELL
	_time_left = TELL_TIME
	_direction = -1.0 if target.global_position.x < global_position.x else 1.0


func _rest() -> void:
	_phase = Phase.REST
	_time_left = REST_TIME


func _contact() -> void:
	if _stomp_lock > 0.0:
		return
	var local_y: float = target.global_position.y - global_position.y
	if target.velocity.y > 0.0 and local_y < HEAD_Y + 1.0:
		remaining -= 1
		_stomp_lock = 0.24
		target.bounce()
		Sfx.play(&"stomp")
		HitStop.start()
		health_changed.emit(remaining, MAX_HEALTH)
		if remaining == 0:
			active = false
			_phase = Phase.DOWN
			set_deferred(&"monitoring", false)
			GameState.add_score(25)
			queue_redraw()
			defeated.emit()
		else:
			_rest()
	elif local_y >= HEAD_Y + 4.0:
		target.hit_by_enemy(global_position.x)


func _draw() -> void:
	var step: float = roundf(sin(_stride / 5.0) * 5.0) if _phase == Phase.DASH else 0.0
	var crouch: float = 4.0 if _phase == Phase.TELL else (22.0 if _phase == Phase.DOWN else 0.0)
	var coat: Color = UiTokens.INK.lightened(0.11) if _stomp_lock > 0.0 else UiTokens.INK
	draw_line(Vector2(-8, -18), Vector2(-8 + step, -3), UiTokens.GRAPHITE_DARK, 8.0)
	draw_line(Vector2(8, -18), Vector2(8 - step, -3), UiTokens.GRAPHITE_LIGHT, 8.0)
	draw_rect(Rect2(-14 + step, -5, 12, 5), UiTokens.GRAPHITE_DARK)
	draw_rect(Rect2(3 - step, -5, 12, 5), UiTokens.GRAPHITE_DARK)
	draw_rect(Rect2(-17, -36 + crouch, 34, 19), coat)
	draw_rect(Rect2(-12, -36 + crouch, 24, 18), UiTokens.GRAPHITE_LIGHT)
	draw_rect(Rect2(-10, -32 + crouch, 20, 5), coat)
	draw_rect(Rect2(-2, -33 + crouch, 4, 13), UiTokens.BORDER)
	draw_rect(Rect2(-8, -47 + crouch, 16, 12), SKIN)
	draw_rect(Rect2(-9, -48 + crouch, 18, 5), UiTokens.GRAPHITE_DARK)
	draw_rect(Rect2(_direction * 3.0 - 2.0, -42 + crouch, 5, 2), UiTokens.GRAPHITE_DARK)
	draw_rect(Rect2(-8, -38 + crouch, 16, 3), UiTokens.GRAPHITE_DARK)
	draw_rect(Rect2(-13, -33 + crouch, 5, 3), UiTokens.GOLD)
	var reach: float = 12.0 if _phase == Phase.DASH else 0.0
	draw_line(Vector2(_direction * 14.0, -30 + crouch), Vector2(_direction * (18.0 + reach), -24 + crouch), coat, 7.0)
	draw_rect(Rect2(_direction * (19.0 + reach) - 3.0, -27 + crouch, 6, 6), SKIN)
	if _phase == Phase.TELL:
		draw_rect(Rect2(-2, -64, 4, 9), UiTokens.GOLD)
		draw_rect(Rect2(-2, -53, 4, 3), UiTokens.GOLD)
