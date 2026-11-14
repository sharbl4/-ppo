extends Enemy

## Прохожий замечает героя, делает короткий рывок и возвращается на свой участок.
const SPRITE_SCALE: float = 0.78
const NOTICE_DISTANCE: float = 104.0
const DASH_SPEED: float = 98.0
const SKIN: Color = Color("dba489")
const HAIR: Array[Color] = [Color("d45f94"), Color("50bfa8"), Color("987ad9"), Color("e19446")]
const COATS: Array[Color] = [Color("333947"), Color("6b425d"), Color("335e58"), Color("424b79")]

@export var outfit: int = 0
@export var patrol: float = 68.0
@export var phase: float = 0.0
@export var pace: float = 31.0

var _origin: Vector2
var _distance: float
var _facing: float = 1.0
var _windup: float = 0.0
var _dash: float = 0.0
var _recovery: float = 0.0
@export var target: Player


func _ready() -> void:
	_origin = position
	_distance = phase
	position.x = _origin.x + pingpong(_distance, patrol) - patrol * 0.5


func move(delta: float) -> void:
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_dash = 0.38
	elif _dash > 0.0:
		_dash -= delta
		_distance += delta * DASH_SPEED
		position.x = clampf(position.x + _facing * delta * DASH_SPEED, _origin.x - patrol, _origin.x + patrol)
		if _dash <= 0.0:
			_recovery = 0.8
	elif _recovery <= 0.0 and is_instance_valid(target) \
			and absf(target.global_position.x - global_position.x) < NOTICE_DISTANCE:
		_facing = -1.0 if target.global_position.x < global_position.x else 1.0
		_windup = 0.32
	else:
		_recovery -= delta
		_distance += delta * pace
		_update_patrol(delta)
	queue_redraw()


func _update_patrol(delta: float) -> void:
	var x: float = pingpong(_distance, patrol)
	var next_x: float = _origin.x + x - patrol * 0.5
	_facing = -1.0 if next_x < position.x else 1.0
	position.x = move_toward(position.x, next_x, pace * delta)


func start_death_animation() -> void:
	super()
	queue_redraw()


func _draw() -> void:
	var index: int = posmod(outfit, HAIR.size())
	var swing: float = roundf(sin(_distance * 0.45) * 4.0)
	var bob: float = absf(swing) / 3.0
	draw_set_transform(Vector2(0, 20 - bob), 0.0, Vector2(_facing, -1.0 if dead else 1.0) * SPRITE_SCALE)
	draw_line(Vector2(-4, -18), Vector2(-4 + swing, -3), UiTokens.INK, 6.0)
	draw_line(Vector2(4, -18), Vector2(4 - swing, -3), UiTokens.GRAPHITE_LIGHT, 6.0)
	draw_rect(Rect2(-6 + swing, -4, 8, 4), UiTokens.INK)
	draw_rect(Rect2(2 - swing, -4, 8, 4), UiTokens.INK)
	draw_rect(Rect2(-11, -36, 22, 21), COATS[index])
	draw_rect(Rect2(-13, -34, 6, 14), COATS[index].lightened(0.16))
	draw_rect(Rect2(7, -34, 6, 14) if _dash <= 0.0 else Rect2(8, -34, 12, 6), COATS[index].darkened(0.15))
	draw_rect(Rect2(0, -33, 2, 17), UiTokens.INK)
	draw_rect(Rect2(-7, -31, 5, 4), UiTokens.GOLD if index % 2 == 0 else UiTokens.WHITE)
	draw_rect(Rect2(3, -26, 4, 3), HAIR[index])
	draw_polyline(PackedVector2Array([Vector2(2, -21), Vector2(5, -18), Vector2(9, -21)]), UiTokens.BORDER, 1.0)
	draw_rect(Rect2(-6, -48, 13, 12), SKIN)
	draw_rect(Rect2(3, -44, 3, 2), UiTokens.INK)
	match index:
		0:
			draw_colored_polygon(PackedVector2Array([Vector2(-9, -42), Vector2(-9, -53), Vector2(-4, -55),
					Vector2(-1, -52), Vector2(3, -55), Vector2(9, -48), Vector2(6, -45), Vector2(-3, -48), Vector2(-4, -41)]), HAIR[index])
		1:
			draw_rect(Rect2(-9, -52, 17, 7), HAIR[index])
			draw_rect(Rect2(-11, -49, 6, 17), HAIR[index].darkened(0.22))
		2:
			draw_rect(Rect2(-8, -53, 15, 8), HAIR[index])
			draw_rect(Rect2(-9, -49, 5, 12), HAIR[index])
			draw_rect(Rect2(6, -49, 5, 14), HAIR[index].darkened(0.17))
		3:
			draw_rect(Rect2(-8, -52, 17, 7), HAIR[index])
			draw_rect(Rect2(-9, -51, 10, 4), UiTokens.INK)
	if not dead and _windup > 0.0:
		draw_rect(Rect2(-1, -67, 3, 7), UiTokens.DANGER)
		draw_rect(Rect2(-1, -58, 3, 2), UiTokens.DANGER)
