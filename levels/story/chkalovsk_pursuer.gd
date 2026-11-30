extends CharacterBody2D

const JUMP_VELOCITY: float = -308.0
const GRAVITY: float = 980.0
const HEAD_START: float = 0.4
const ACCELERATION_TIME: float = 0.65

var target: Player
var active: bool = false
var stride: float = 0.0
var _chase_age: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 2.0
	var body: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(16, 28)
	body.shape = shape
	body.position.y = -14
	add_child(body)


## Используем те же физические стены и сугробы, через которые прыгает герой.
func tick(delta: float) -> void:
	if not active:
		return
	_chase_age += delta / Engine.time_scale
	if not can_catch():
		return
	var direction: float = signf(target.position.x - position.x)
	var acceleration := smoothstep(HEAD_START, HEAD_START + ACCELERATION_TIME, _chase_age)
	var run_speed: float = target.get_run_speed() * 0.92 * acceleration
	velocity.x = direction * run_speed
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		var origin: Vector2 = global_position + Vector2(0, -7)
		var probe: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
				origin, origin + Vector2(direction * 25, 0), 1, [get_rid(), target.get_rid()])
		if not get_world_2d().direct_space_state.intersect_ray(probe).is_empty():
			velocity.y = JUMP_VELOCITY
	stride += absf(velocity.x) * delta
	move_and_slide()


func begin(at: Vector2) -> void:
	position = at
	velocity = Vector2.ZERO
	stride = 0.0
	_chase_age = 0.0
	active = true


func can_catch() -> bool:
	return active and _chase_age >= HEAD_START
