extends RefCounted
## Физическая симуляция хоккейного поединка с детерминистическим расчетом траекторий шайбы.
signal goal_scored(phase: int)
signal failed(reason: String)
signal sound(kind: StringName)

const LEFT := 40.0
const RIGHT := 602.0
const TOP := 205.0
const BOTTOM := 295.0
const GOAL_LINE := 579.0
const RADIUS := 3.0
const LANES := [238.0, 278.0]
const GOAL_HALF := 16.0
const SHOT_SPEED := 420.0
const BANK_SPEED := 380.0
const DAMIR_BLOCK_RADIUS := 24.0

var phase: int = 1
var practice: bool = true
var active: bool = true
var elapsed: float = 0.0
var skater: Vector2 = Vector2(175, 278)
var speed: float = 0.0
var speed_y: float = 0.0
var lane: int = 1
var puck: Vector2 = Vector2(200, 278)
var puck_velocity: Vector2 = Vector2.ZERO
var held: bool = false
var owner: String = "loose"
var damir: Vector2 = Vector2(390, 278)
var goal_y: float = 278.0
var next_goal_y: float = 278.0
var windup: float = 0.0
var shot_lane: float = 278.0
var released: bool = false
var bank_pending: bool = false
var bank_return: bool = false
var went_around: bool = false
var bounce_count: int = 0
var reset_count: int = 0
var idle: float = 0.0
var trial_slid: bool = false
var trial_picked: bool = false
var trial_shot: bool = false
var last_reason: String = ""

# Дополнительные свойства для отзывчивого управления и читаемой анимации
var aim_direction: Vector2 = Vector2(1.0, 0.0)
var damir_state: StringName = &"idle" # idle, windup, shot, skating, block, recovering
var damir_stick_angle: float = 0.0
var skater_facing: float = 1.0


func reset(next_phase: int, training: bool = false) -> void:
	phase = next_phase
	practice = training
	active = true
	elapsed = 0.0
	skater = Vector2(175, 278)
	speed = 0.0
	speed_y = 0.0
	lane = 1
	puck = Vector2(200, 278) if practice else Vector2(368, 278)
	puck_velocity = Vector2.ZERO
	held = false
	owner = "loose" if practice or phase > 1 else "damir"
	damir = Vector2(390 if phase == 1 else 410, 278 if phase == 1 else 238)
	goal_y = 278.0 if phase != 2 else 258.0
	next_goal_y = goal_y
	windup = 0.0
	shot_lane = 278.0
	released = false
	bank_pending = false
	bank_return = false
	went_around = false
	bounce_count = 0
	idle = 0.0
	aim_direction = Vector2(1.0, 0.0)
	damir_state = &"windup" if (phase == 1 and not practice) else &"idle"
	damir_stick_angle = 0.0
	skater_facing = 1.0
	if phase > 1:
		puck = Vector2(212, 278)
	last_reason = ""


func retry(reason: String) -> void:
	reset_count += 1
	reset(phase, practice)
	last_reason = reason
	failed.emit(reason)


func can_pick() -> bool:
	var pass_ready: bool = phase != 3 or not bank_pending
	return active and pass_ready and not held and owner != "damir" and skater.distance_to(puck) < 38.0 and puck_velocity.length() < 220.0


func pick() -> bool:
	if not can_pick():
		return false
	held = true
	owner = "gena"
	puck_velocity = Vector2.ZERO
	trial_picked = true
	sound.emit(&"pickup")
	return true


func shoot(bank: bool = false) -> bool:
	if not active or not held:
		return false
	held = false
	idle = 0.0
	trial_shot = true
	owner = "gena"

	if bank:
		aim_direction = Vector2(0.86, -0.51).normalized()
		puck_velocity = aim_direction * 360.0
		bank_pending = true
	else:
		aim_direction = Vector2(1.0, 0.0)
		puck_velocity = aim_direction * SHOT_SPEED

	puck = skater + aim_direction * 14.0
	sound.emit(&"shot")
	return true


func step(delta: float, axis_x: float, switch_lane: bool, axis_y: float = 0.0) -> void:
	if not active:
		return
	elapsed += delta

	# Переключение дорожки клавишей прыжка (для клавиатуры и обратной совместимости)
	if switch_lane:
		lane = 1 - lane

	# Скольжение коньков по льду с инерцией
	var target_speed_x: float = axis_x * 175.0
	var accel_x: float = (260.0 if axis_x != 0.0 else 120.0) * delta
	speed = move_toward(speed, target_speed_x, accel_x)
	skater.x = clampf(skater.x + speed * delta, LEFT + 12.0, GOAL_LINE - 26.0)

	# По вертикали: либо прямое управление axis_y, либо следование за выбранной дорожкой lane
	if absf(axis_y) > 0.1:
		speed_y = move_toward(speed_y, axis_y * 140.0, 240.0 * delta)
		skater.y = clampf(skater.y + speed_y * delta, TOP + 10.0, BOTTOM - 10.0)
		lane = 0 if skater.y < 258.0 else 1
	else:
		speed_y = move_toward(speed_y, 0.0, 160.0 * delta)
		var target_y: float = LANES[lane]
		skater.y = move_toward(skater.y, target_y, 140.0 * delta)

	if absf(speed) > 10.0:
		skater_facing = signf(speed)
	trial_slid = trial_slid or absf(speed) > 50.0 or absf(speed_y) > 40.0

	# Обновление вектора прицеливания при удержании шайбы
	if held:
		var target_aim := Vector2(1.0, 0.0)
		if absf(axis_y) > 0.2:
			target_aim = Vector2(0.85, signf(axis_y) * 0.52).normalized()
		elif lane == 0 and phase == 3:
			# На верхней дорожке в 3 фазе подсказываем угол к верхнему борту
			target_aim = Vector2(0.85, -0.52).normalized()
		elif absf(speed_y) > 20.0:
			target_aim = Vector2(0.9, signf(speed_y) * 0.43).normalized()
		aim_direction = aim_direction.slerp(target_aim, minf(1.0, 12.0 * delta))
		puck = skater + aim_direction * 14.0

	# Логика поведения Дамира и створа ворот по фазам
	if phase == 2 and not practice:
		goal_y = 258.0 + sin(elapsed * 0.95) * 22.0
		next_goal_y = 258.0 + sin((elapsed + 0.9) * 0.95) * 22.0
		# Дамир патрулирует с отставанием, периодически открывая верхний или нижний угол
		var announced_lane: float = LANES[floori(elapsed / 3.2) % 2]
		damir.y = move_toward(damir.y, announced_lane, 36.0 * delta)
		damir_state = &"skating"
	elif phase == 3:
		goal_y = 278.0
		# Дамир закрывает верхнюю траекторию и перекрывает ворота
		damir.x = 410.0
		damir.y = 238.0
		damir_state = &"guard"
		went_around = went_around or (bank_return and skater.x > damir.x + 20.0 and skater.y > 260.0)

	# Фаза 1: Замах и бросок Дамира
	if not practice and phase == 1 and not released:
		windup += delta
		damir_state = &"windup"
		damir_stick_angle = -1.3 * minf(1.0, windup / 1.5)
		if windup < 0.6:
			shot_lane = skater.y
		if windup >= 1.8:
			released = true
			owner = "damir"
			damir_state = &"shot"
			damir_stick_angle = 0.4
			puck = Vector2(damir.x - 15.0, shot_lane)
			puck_velocity = Vector2(-380.0, 0.0)
			sound.emit(&"shot")
		else:
			puck = damir - Vector2(15.0, 0.0)
			return

	if held:
		return

	# Субшаговая физика шайбы (swept collision)
	var speed_len: float = puck_velocity.length()
	var steps: int = maxi(1, ceili(speed_len * delta / 2.5))
	for i: int in steps:
		var dt: float = delta / steps
		var previous: Vector2 = puck
		puck += puck_velocity * dt

		# Столкновения с верхним и нижним бортом
		if puck.y < TOP + RADIUS:
			puck.y = TOP + RADIUS
			puck_velocity.y = absf(puck_velocity.y) * 0.88
			bounce_count += 1
			if bank_pending or (phase == 3 and puck_velocity.x > 50.0):
				bank_return = true
				bank_pending = false
			sound.emit(&"board")
		elif puck.y > BOTTOM - RADIUS:
			puck.y = BOTTOM - RADIUS
			puck_velocity.y = -absf(puck_velocity.y) * 0.88
			bounce_count += 1
			sound.emit(&"board")

		# Пересечение линии ворот (проверка полного захода шайбы внутрь створа)
		if previous.x - RADIUS <= GOAL_LINE and puck.x - RADIUS > GOAL_LINE and puck_velocity.x > 0.0:
			var t: float = (GOAL_LINE + RADIUS - previous.x) / (puck.x - previous.x)
			var crossing_y: float = lerpf(previous.y, puck.y, t)
			if absf(crossing_y - goal_y) < GOAL_HALF - RADIUS and owner == "gena":
				active = false
				sound.emit(&"pickup")
				goal_scored.emit(phase)
				return

		# Столкновения с левым и правым бортом
		if puck.x < LEFT + RADIUS:
			puck.x = LEFT + RADIUS
			puck_velocity.x = absf(puck_velocity.x) * 0.62
			bounce_count += 1
			sound.emit(&"board")
			if owner == "damir":
				owner = "loose"
				damir_state = &"recovering"
		elif puck.x > RIGHT - RADIUS:
			puck.x = RIGHT - RADIUS
			puck_velocity.x = -absf(puck_velocity.x) * 0.55
			bounce_count += 1
			sound.emit(&"board")

		# Попадание броска Дамира в Гену
		if owner == "damir" and puck.distance_to(skater) < 16.0:
			retry("Бросок Дамира попал в Гену · смени линию по замаху")
			return

		# Физический блок шайбы Дамиром (в фазах 2 и 3)
		if not practice and phase >= 2 and owner == "gena" and puck.distance_to(damir) < DAMIR_BLOCK_RADIUS:
			# Блок срабатывает только если шайба летит спереди (Дамир парирует клюшкой/щитком)
			if puck_velocity.x > 0.0 and puck.x < damir.x + 8.0:
				damir_state = &"block"
				sound.emit(&"tin")
				retry("Дамир перекрыл угол · дождись манёвра или сыграй в борт")
				return

		# Трение льда (замедление шайбы)
		puck_velocity = puck_velocity.move_toward(Vector2.ZERO, 38.0 * dt)

	if puck_velocity.length() < 18.0:
		idle += delta
	else:
		idle = 0.0

	# Тайм-аут при потере шайбы
	if not practice and (idle > 12.0 or elapsed > 60.0):
		retry("Шайба потеряна · текущая попытка сначала")
