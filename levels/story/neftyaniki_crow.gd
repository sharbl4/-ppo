extends "res://characters/enemies/crow/crow.gd"

## A readable pass: perch, shake wings, dive across the path, return above the player.
## Enemy still handles contact, stomping and the normal crow sprite animation.
var approach: Vector2
var stagger: float
var dive_y: float
var rest_time: float
var _age: float = 0.0
var _triggered: bool = false
var _airborne: bool = false
@onready var hero: Player = get_parent().get_parent().get_node(^"Player")


func _process(delta: float) -> void:
	if _airborne:
		super(delta)


func move(delta: float) -> void:
	if not _triggered:
		# The first pass starts when the player can see the birds prepare.
		if hero.position.x < minf(approach.x, approach.y) - 175.0:
			return
		_triggered = true
		_age = -stagger
	_age += delta
	var sweep: float = absf(approach.y - approach.x) / 165.0
	var t: float = fposmod(_age, rest_time + 1.80 + sweep) if _age >= 0.0 else _age
	var windup: float = 0.72
	var start: Vector2 = Vector2(approach.x, start_position.y - 27)
	var end: Vector2 = Vector2(approach.y, start_position.y - 22)
	var heading: float = signf(approach.y - approach.x)
	_airborne = t >= windup and t < 1.8 + sweep
	if t < windup:
		position = start_position
		wing.scale.y = 0.28 if t <= 0.0 else 0.60 + cos(t * 24.0) * 0.39
		rotation = -heading * 0.15 * maxf(sin(maxf(t, 0.0) * PI / windup), 0.0)
		body.scale.x = heading
		return
	time += delta
	rotation = 0.0
	if t < windup + 0.38:
		position = start_position.lerp(start, smoothstep(0.0, 1.0, (t - windup) / 0.38))
		body.scale.x = signf(approach.x - start_position.x)
	elif t < windup + 0.38 + sweep:
		var fraction: float = (t - windup - 0.38) / sweep
		position = start.lerp(end, fraction)
		position.y = lerpf(position.y, dive_y, sin(fraction * PI))
		body.scale.x = heading
	elif t < 1.8 + sweep:
		position = end.lerp(start_position, smoothstep(0.0, 1.0, (t - 1.1 - sweep) / 0.7))
		body.scale.x = signf(start_position.x - approach.y)
	else:
		position = start_position
		wing.scale.y = 0.28
