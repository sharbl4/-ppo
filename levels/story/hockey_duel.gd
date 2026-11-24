extends RefCounted

signal goal_scored(phase: int)
signal failed(reason: String)
signal sound(kind: StringName)

const LEFT := 23.0
const RIGHT := 611.0
const TOP := 205.0
const BOTTOM := 295.0
const GOAL_LINE := 579.0
const RADIUS := 3.0
const POST_RADIUS := 2.0
const LANES := [237.0, 278.0]
const GOAL_HALF := 16.0
const SHOT_SPEED := 445.0
const ICE_DRAG := 54.0
const AIM_ANGLES := [0.0, -0.25, -0.43, 0.25, 0.43]
const WINDUP_TIME := 1.65
const MAX_PICKUP_SPEED := 195.0

var phase := 1
var practice := true
var active := true
var elapsed := 0.0
var skater := Vector2.ZERO
var speed := 0.0
var speed_y := 0.0
var lane := 1
var lane_target := false
var puck := Vector2.ZERO
var puck_velocity := Vector2.ZERO
var held := false
var owner := "loose"
var damir := Vector2.ZERO
var goal_y := 278.0
var next_goal_y := 278.0
var windup := 0.0
var shot_target := Vector2(160, 278)
var shot_direction := Vector2.LEFT
var released := false
var bank_return := false
var went_around := false
var bounce_count := 0
var reset_count := 0
var idle := 0.0
var trial_slid := false
var trial_picked := false
var trial_shot := false
var trial_braked := false
var received_rebound := false
var last_reason := ""
var aim_direction := Vector2.RIGHT
var aim_slot := 0
var damir_state: StringName = &"idle"
var damir_stick_angle := 0.0
var skater_facing := 1.0
var bank_attack := false
var pickup_delay := 0.0
var poke_timer := 0.0


func reset(next_phase: int, training: bool = false) -> void:
	if phase != next_phase or practice != training:
		bank_attack = false
	phase = next_phase
	practice = training
	active = true
	elapsed = 0
	skater = Vector2(175, 278)
	speed = 0
	speed_y = 0
	lane = 1
	lane_target = false
	damir = Vector2(390, 278) if phase == 1 else Vector2(410, 238 if phase == 2 else 270)
	puck = damir - Vector2(16, 0) if phase == 1 and not practice else Vector2(207, 278)
	puck_velocity = Vector2.ZERO
	held = false
	owner = "damir" if phase == 1 and not practice else "loose"
	goal_y = _goal_at(0)
	next_goal_y = _goal_at(0.8)
	windup = 0
	shot_target = Vector2(160, 278)
	shot_direction = Vector2.LEFT
	released = false
	bank_return = false
	went_around = false
	bounce_count = 0
	idle = 0
	trial_slid = false
	trial_picked = false
	trial_shot = false
	trial_braked = false
	received_rebound = false
	aim_slot = 0
	aim_direction = Vector2.RIGHT
	damir_state = &"idle"
	damir_stick_angle = 0
	skater_facing = 1
	pickup_delay = 0
	poke_timer = 0
	last_reason = ""


func retry(reason: String) -> void:
	reset_count += 1
	if phase == 1 and not practice:
		bank_attack = not bank_attack
	reset(phase, practice)
	last_reason = reason
	failed.emit(reason)


func _goal_at(time: float) -> float:
	return 258.0 + sin(time * 1.22) * 23.0 if phase == 2 and not practice else 278.0


func can_pick() -> bool:
	return active and pickup_delay <= 0 and not held and owner != "damir" and skater.distance_to(puck) < 33.0 and puck_velocity.length() < MAX_PICKUP_SPEED


func pick() -> bool:
	if not can_pick():
		return false
	held = true
	owner = "gena"
	puck_velocity = Vector2.ZERO
	trial_picked = true
	aim_slot = 0
	aim_direction = Vector2.RIGHT
	_place_held_puck()
	sound.emit(&"pickup")
	return true


func change_aim() -> void:
	if active and held:
		aim_slot = (aim_slot + 1) % AIM_ANGLES.size()
		aim_direction = Vector2.from_angle(AIM_ANGLES[aim_slot])
		_place_held_puck()


func release() -> bool:
	if not active or not held:
		return false
	held = false
	owner = "loose"
	pickup_delay = 0.18
	puck_velocity = Vector2(speed, speed_y) * 0.3
	return true


func shoot() -> bool:
	if not active or not held:
		return false
	held = false
	owner = "gena"
	trial_shot = true
	idle = 0
	pickup_delay = 0.22
	puck_velocity = aim_direction * SHOT_SPEED
	sound.emit(&"shot")
	return true


func _place_held_puck() -> void:
	puck = skater + aim_direction * 14.0
	puck.y = clampf(puck.y, TOP + RADIUS, BOTTOM - RADIUS)


func step(delta: float, axis_x: float, switch_lane: bool, axis_y: float = 0.0) -> void:
	if not active or delta <= 0:
		return
	if not held and not Rect2(LEFT - RADIUS, TOP - RADIUS, RIGHT - LEFT + RADIUS * 2, BOTTOM - TOP + RADIUS * 2).has_point(puck):
		retry("Шайба за пределами площадки · повтор попытки")
		return
	var remaining := delta
	while remaining > 0 and active:
		var dt := minf(remaining, 1.0 / 120.0)
		remaining -= dt
		_tick(dt, axis_x, switch_lane, axis_y)
		switch_lane = false
		if not last_reason.is_empty() and is_zero_approx(elapsed):
			return


func _tick(dt: float, axis_x: float, switch_lane: bool, axis_y: float) -> void:
	var previous_goal := goal_y
	elapsed += dt
	pickup_delay = maxf(0, pickup_delay - dt)
	goal_y = _goal_at(elapsed)
	if phase == 2:
		var distance := maxf(0, GOAL_LINE + RADIUS - (skater.x + 14)) / aim_direction.x
		var duration := (SHOT_SPEED - sqrt(maxf(0, SHOT_SPEED * SHOT_SPEED - 2 * ICE_DRAG * distance))) / ICE_DRAG
		next_goal_y = _goal_at(elapsed + duration)
	if switch_lane:
		lane = 1 - lane
		lane_target = true
	if absf(axis_y) > 0.1:
		lane_target = false
	var target_y := axis_y * 123.0
	if lane_target:
		var distance: float = LANES[lane] - skater.y
		target_y = clampf(distance * 8.0, -123.0, 123.0)
	speed_y = move_toward(speed_y, target_y, 460.0 * dt)
	var prior := speed
	var braking := is_zero_approx(axis_x) or axis_x * speed < 0
	speed = move_toward(speed, axis_x * 195.0, (380.0 if braking else 310.0) * dt)
	skater += Vector2(speed, speed_y) * dt
	skater = skater.clamp(Vector2(LEFT + 12, TOP + 9), Vector2(GOAL_LINE - 20, BOTTOM - 9))
	if not lane_target:
		lane = 0 if skater.y < 258 else 1
	if absf(speed) > 10:
		skater_facing = signf(speed)
	trial_slid = trial_slid or absf(speed) > 52 or absf(speed_y) > 48
	trial_braked = trial_braked or (trial_slid and braking and absf(prior) > 28 and absf(speed) < absf(prior))
	if held:
		_place_held_puck()
	if not practice and _update_damir(dt):
		return
	if held:
		return
	_move_puck(dt, previous_goal)
	if not active:
		return
	idle = idle + dt if puck_velocity.length() < 8 else 0.0
	if not practice and (idle > 13 or elapsed > 75):
		retry("Шайба остановилась. Попытка начинается с прежнего счёта")


func _update_damir(dt: float) -> bool:
	if phase == 1:
		if not released:
			windup += dt
			damir_state = &"windup"
			damir_stick_angle = -1.3 * windup / WINDUP_TIME
			if windup < 0.52:
				shot_target = skater - Vector2(15, 0)
			var target := shot_target
			if bank_attack:
				target.y = 2 * (BOTTOM - RADIUS) - target.y
			puck = damir - Vector2(16, 0)
			shot_direction = puck.direction_to(target)
			if windup >= WINDUP_TIME:
				released = true
				puck_velocity = shot_direction * 400
				sound.emit(&"shot")
			return true
		damir_state = &"recovering"
		damir_stick_angle = move_toward(damir_stick_angle, 0, dt * 3)
		damir = damir.move_toward(Vector2(440, 224), dt * 72)
		return false
	if phase == 2:
		var guard_y := 258.0 - 26.0 * sin((elapsed + 0.37) * 1.22)
		var cover_y := lerpf(skater.y, goal_y, 0.52)
		damir = damir.move_toward(Vector2(411, lerpf(guard_y, cover_y, 0.27 if held else 0.08)), dt * 53)
		damir_state = &"skating"
		return false

	var guard := Vector2(408, goal_y)
	var gap := damir.distance_to(skater)
	went_around = went_around or (bank_return and skater.x > damir.x + 18)
	if not held or gap > 105:
		poke_timer = 0
		damir_state = &"guard"
		damir = damir.move_toward(guard, dt * 34)
		return false
	damir_state = &"poke"
	poke_timer += dt
	damir_stick_angle = -minf(0.8, poke_timer * 1.8)
	damir = damir.move_toward(skater, dt * (95 if poke_timer > 0.30 else 45))
	if damir.distance_to(puck) < 17 and poke_timer > 0.30:
		release()
		puck_velocity = Vector2(-145, -45)
		poke_timer = 0
		sound.emit(&"board")
	return false


func _move_puck(dt: float, previous_goal: float) -> void:
	var steps := maxi(1, ceili(puck_velocity.length() * dt / 1.2))
	var slice := dt / steps
	for i: int in steps:
		var previous := puck
		puck += puck_velocity * slice
		var post_y := lerpf(previous_goal, goal_y, float(i + 1) / steps)
		# The posts collide in the moving goal's frame of reference.
		for side: float in [-1.0, 1.0]:
			var post := Vector2(GOAL_LINE, post_y + side * GOAL_HALF)
			var away := puck - post
			if away.length_squared() < pow(RADIUS + POST_RADIUS, 2):
				var normal := away.normalized() if not away.is_zero_approx() else Vector2.LEFT
				var post_velocity := Vector2(0, (goal_y - previous_goal) / dt)
				var relative := puck_velocity - post_velocity
				puck = post + normal * (RADIUS + POST_RADIUS + 0.01)
				if relative.dot(normal) < 0:
					puck_velocity = relative.bounce(normal) * 0.78 + post_velocity
					bounce_count += 1
					sound.emit(&"board")
		if puck.y < TOP + RADIUS or puck.y > BOTTOM - RADIUS:
			puck.y = clampf(puck.y, TOP + RADIUS, BOTTOM - RADIUS)
			puck_velocity.y *= -0.89
			bank_return = bank_return or owner == "gena"
			bounce_count += 1
			sound.emit(&"board")
		if puck.x < LEFT + RADIUS or puck.x > RIGHT - RADIUS:
			var left_board := puck.x < LEFT + RADIUS
			puck.x = clampf(puck.x, LEFT + RADIUS, RIGHT - RADIUS)
			puck_velocity.x *= -0.47
			if left_board and owner == "damir":
				owner = "loose"
				received_rebound = true
			bounce_count += 1
			sound.emit(&"board")
		if phase == 1 and owner == "damir" and puck.distance_to(skater) < 13:
			retry("Дамир попал в Гену · уйди с подсвеченной траектории")
			return
		if not practice and phase > 1 and owner == "gena" and puck_velocity.x > 0 and puck.distance_to(damir) < 15:
			puck_velocity = Vector2(-puck_velocity.x * 0.55, puck_velocity.y + signf(puck.y - damir.y) * 70)
			owner = "loose"
			damir_state = &"block"
			sound.emit(&"board")
		var boundary := GOAL_LINE + RADIUS
		if owner == "gena" and previous.x <= boundary and puck.x > boundary:
			var crossing := (boundary - previous.x) / (puck.x - previous.x)
			var crossing_y := lerpf(previous.y, puck.y, crossing)
			var crossing_goal := lerpf(previous_goal, goal_y, (i + crossing) / steps)
			if absf(crossing_y - crossing_goal) < GOAL_HALF - RADIUS - POST_RADIUS:
				active = false
				goal_scored.emit(phase)
				return
		puck_velocity = puck_velocity.move_toward(Vector2.ZERO, ICE_DRAG * slice)
