extends Enemy

## Прохожий замечает героя, делает короткий рывок и возвращается на свой участок.
const NOTICE_DISTANCE: float = 104.0
const DASH_SPEED: float = 98.0
const POSES: Texture2D = preload("res://assets/sprites/central/central-neformals.png")
const POSE_SIZE := Vector2(40, 60)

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
var _last_pose := Vector3i(-1, 0, 0)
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


func _process(_delta: float) -> void:
	if dead:
		return
	var pose := Vector3i(_pose_frame(), int(_facing), int(_windup > 0.0))
	if pose != _last_pose:
		_last_pose = pose
		queue_redraw()


func _update_patrol(delta: float) -> void:
	var x: float = pingpong(_distance, patrol)
	var next_x: float = _origin.x + x - patrol * 0.5
	_facing = -1.0 if next_x < position.x else 1.0
	position.x = move_toward(position.x, next_x, pace * delta)


func start_death_animation() -> void:
	super()
	queue_redraw()


func _pose_frame() -> int:
	return posmod(roundi(_distance * 3.6 / TAU), 8) + (8 if _dash > 0.0 else 0)


func _draw() -> void:
	draw_set_transform(Vector2(0, 40 if dead else 0), 0, Vector2(_facing, -1.0 if dead else 1.0))
	var source := Vector2(_pose_frame(), posmod(outfit, 4)) * POSE_SIZE
	draw_texture_rect_region(POSES, Rect2(Vector2(-20, -32), POSE_SIZE), Rect2(source, POSE_SIZE))
	if not dead and _windup > 0.0:
		draw_rect(Rect2(-1, -33, 3, 6), UiTokens.DANGER)
		draw_rect(Rect2(-1, -25, 3, 2), UiTokens.DANGER)
