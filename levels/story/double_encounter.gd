extends RefCounted

signal changed

enum Phase { WAIT, DEMO, COFFEE, ICE, BOARD, WON }

const ICE_TARGET: Vector2 = Vector2(722, 244)
const COFFEE: Vector2 = Vector2(598, 635)
const FALLEN_ICE: Vector2 = Vector2(745, 778)
const BOARD: Vector2 = Vector2(841, 895)
const COFFEE_MARK := 571.0
const ICE_MARK := 714.0
const BOARD_MARK := 823.0
const DELAY: float = 1.0
const SHADOW_OFFSET: float = 46.0

var hero: CharacterBody2D
var phase: Phase = Phase.WAIT
var position: Vector2
var pass_x: float = 0.0
var facing: float = -1.0
var demo_ready: bool = false
var ice_released: bool = false
var age: float = 0.0
var _history: Array[Vector4] = []
var _floor: bool = true
var _demo_walked: bool = false
var _demo_jumped: bool = false
var _turn_age: float = -100.0
var _previous_facing: float = 1.0


func reset() -> void:
	phase = Phase.WAIT
	position = Vector2(608, 284)
	pass_x = 0.0
	facing = -1
	demo_ready = false
	ice_released = false
	_clear()


func demonstrate() -> void:
	phase = Phase.DEMO
	_clear()


func begin() -> void:
	phase = Phase.COFFEE
	ice_released = false
	position = Vector2(490, 284)
	facing = 1
	_clear()


func _clear() -> void:
	age = 0
	_history.clear()
	_floor = true
	_demo_walked = false
	_demo_jumped = false
	_turn_age = -100
	_previous_facing = 1


func release_ice() -> void:
	if phase == Phase.ICE:
		ice_released = true


func step(delta: float) -> void:
	if phase == Phase.WAIT or phase == Phase.WON:
		return
	age += delta
	var direction: float = signf(hero.velocity.x)
	if direction != 0.0:
		if direction < 0 and _previous_facing > 0 and hero.position.x >= 552 and hero.position.x <= 591:
			_turn_age = age
		_previous_facing = direction
	_history.append(Vector4(hero.position.x, hero.position.y, _previous_facing, age))
	# Keep the sample immediately before the playback time for interpolation.
	var playback: float = age - DELAY
	if playback < 0.0:
		return
	while _history.size() > 1 and _history[1].w <= playback:
		_history.pop_front()
	var first: Vector4 = _history[0]
	var second: Vector4 = _history[mini(1, _history.size() - 1)]
	var blend: float = clampf((playback - first.w) / maxf(second.w - first.w, 0.001), 0, 1)
	var previous := position
	position = Vector2(lerpf(first.x, second.x, blend) + SHADOW_OFFSET, lerpf(first.y, second.y, blend))
	facing = first.z
	var on_ground: bool = position.y >= 282.0
	match phase:
		Phase.DEMO:
			_demo_walked = _demo_walked or absf(previous.x - position.x) > 0.4
			_demo_jumped = _demo_jumped or position.y < 274.0
			demo_ready = _demo_walked and _demo_jumped
		Phase.COFFEE:
			if _in_zone(COFFEE) and on_ground and facing > 0 and age - _turn_age < 1.45 and hero.position.x < COFFEE.x:
				_advance(Phase.ICE)
		Phase.ICE:
			if ice_released and _in_zone(FALLEN_ICE) and on_ground and hero.position.x < FALLEN_ICE.x:
				_advance(Phase.BOARD)
		Phase.BOARD:
			if _in_zone(BOARD) and not _floor and on_ground and not _hero_on_board():
				position.y = 284.0
				pass_x = position.x - 13.0
				_advance(Phase.WON)
	_floor = on_ground


func _in_zone(zone: Vector2) -> bool:
	return position.x >= zone.x and position.x <= zone.y


func _hero_on_board() -> bool:
	return hero.position.x >= BOARD.x and hero.position.x <= BOARD.y and hero.is_on_floor()


func hero_missed() -> bool:
	if not hero.is_on_floor():
		return false
	var x: float = hero.position.x
	return (phase == Phase.COFFEE and x > COFFEE.x + 6) \
		or (phase == Phase.ICE and ice_released and x >= FALLEN_ICE.x) \
		or (phase == Phase.BOARD and x >= BOARD.x)


func _advance(next: Phase) -> void:
	phase = next
	changed.emit()
