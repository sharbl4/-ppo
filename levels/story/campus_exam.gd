extends RefCounted

enum Phase { DERIVATIVE, LIMIT, DISCONTINUITY, PASSED }

const DESK := Rect2(262, 258, 83, 38)
const BOARD_X: float = 525.0
const GAP := Vector2(330, 388)
const LIMIT_CYCLE: float = 8.0
const DERIVATIVE_CYCLE: float = 4.6

var phase: Phase = Phase.DERIVATIVE
var age: float = 0.0
var target: float = 430.0
var volleys: int = 0
var segment: int = -1
var has_piece: bool = false


func reset() -> void:
	phase = Phase.DERIVATIVE
	_reset_clock()


func _reset_clock() -> void:
	age = 0.0
	target = 430.0
	volleys = 0
	segment = -1
	has_piece = false


func advance() -> void:
	phase = (int(phase) + 1) as Phase
	_reset_clock()


func beat() -> int:
	if phase == Phase.DERIVATIVE:
		var time: float = fposmod(age, DERIVATIVE_CYCLE)
		return 0 if time < 1.35 else (1 if time < 1.95 else 2)
	if phase == Phase.LIMIT:
		var time: float = fposmod(age, LIMIT_CYCLE)
		if time < 0.95: return 0
		if time < 2.25: return 1
		if time < 3.75: return 2
		if time < 4.70: return 3
		if time < 6.00: return 4
		return 5
	return -1


func step(delta: float, foot: Vector2) -> StringName:
	age += delta
	if phase == Phase.DISCONTINUITY and not has_piece and absf(foot.x - 303.0) < 16 and foot.y < 231:
		has_piece = true
		return &"tin"
	var current: int = beat()
	if current == segment:
		return &""
	segment = current
	if phase == Phase.DERIVATIVE:
		match segment:
			0:
				target = clampf(foot.x + 18.0 * signf(BOARD_X - foot.x), 187, 488)
				return &"chalk"
			1: return &"tangent"
			2: volleys += 1
	if phase == Phase.LIMIT:
		match segment:
			0: return &"left"
			3: return &"right"
	return &""


func wave() -> Rect2:
	var time: float = fposmod(age, LIMIT_CYCLE)
	if beat() == 1:
		return Rect2(lerpf(-70, 650, (time - 0.95) / 1.30), 275, 63, 21)
	if beat() == 4:
		return Rect2(lerpf(650, -70, (time - 4.70) / 1.30), 226, 63, 22)
	return Rect2()


func hits(foot: Vector2) -> bool:
	var body := Rect2(foot - Vector2(7, 22), Vector2(14, 20))
	if phase == Phase.DERIVATIVE and beat() == 1:
		return not (DESK.has_point(foot - Vector2(0, 2)) and foot.y > 278) \
				and body.intersects(Rect2(target - 34, 255, 68, 42))
	return phase == Phase.LIMIT and wave().has_area() and body.intersects(wave())


func can_interact(foot: Vector2) -> bool:
	if absf(foot.x - BOARD_X) > 34.0:
		return false
	match phase:
		Phase.DERIVATIVE: return volleys > 0 and beat() == 2
		Phase.LIMIT: return foot.y < 218.0 and beat() in [2, 5]
		Phase.DISCONTINUITY: return has_piece and foot.y < 203.0
	return false


func platforms() -> Array[Rect2]:
	if phase == Phase.LIMIT:
		return [Rect2(177, 261 + sin(age * 2.0) * 6, 88, 8),
			Rect2(285, 235 + sin(age * 2.0 + 1.2) * 7, 88, 8),
			Rect2(394, 208 + sin(age * 2.0 + 2.0) * 6, 76, 8), Rect2(490, 192, 76, 8)]
	if phase in [Phase.DISCONTINUITY, Phase.PASSED]:
		var panels: Array[Rect2] = [Rect2(148, 258, 91, 8), Rect2(258, 222, GAP.x - 258, 8),
			Rect2(GAP.y, 222, 458 - GAP.y, 8), Rect2(475, 185, 91, 8)]
		if phase == Phase.PASSED:
			panels.append(Rect2(GAP.x, 222, GAP.y - GAP.x, 8))
		return panels
	return []
