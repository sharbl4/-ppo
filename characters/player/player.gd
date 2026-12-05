class_name Player
extends CharacterBody2D

signal respawned

## Сколько секунд пробежать, чтобы подсказка «бег» засчиталась
const RUN_HINT_SECONDS: float = 0.5
## Опора — пол, если нормаль смотрит вверх круче этого (y нормали меньше)
const FLOOR_NORMAL_Y: float = -0.7
## Наклон в полёте растёт со скоростью бега, но не больше, чем при такой её доле
const MAX_AIR_TILT_RUN: float = 1.5
const CROUCH_HEIGHT: float = 0.62
const CROUCH_SPEED: float = 0.45
## Конец бонуса «Омская птица»: крылья мигают с этим периодом, секунд
## (видны первую половину), а с «меньше вспышек» тускнеют до этой прозрачности
const WINGS_BLINK_PERIOD: float = 0.2
const WINGS_FADED_ALPHA: float = 0.25
## Неуязвимость после удара: мигание до прозрачности BLINK_ALPHA и обратно,
## по BLINK_HALF_PERIOD секунд в каждую сторону; с «меньше вспышек» — просто полупрозрачен
const BLINK_ALPHA: float = 0.3
const BLINK_HALF_PERIOD: float = 0.1
const INVULNERABLE_ALPHA: float = 0.5

const DUST_SCENE: PackedScene = preload("res://objects/effects/dust.tscn")

## Скорость бега, пикселей в секунду. Темп всего мира — Tempo.HERO_SPEED:
## меняй там, тогда мобы и транспорт ускорятся вместе с героем
@export var speed: float = Tempo.HERO_SPEED
## Начальная скорость прыжка (минус — вверх)
@export var jump_velocity: float = -320.0
## Сколько секунд после схода с края ещё можно прыгнуть («койот»)
@export var coyote_time: float = 0.07
## Нажал прыжок за столько секунд до приземления — прыжок всё равно сработает
@export var jump_buffer_time: float = 0.1
## Отпустил прыжок на подъёме — скорость подъёма умножается на это число (прыжок ниже)
@export var jump_cut_multiplier: float = 0.5
## Гравитация, пикселей в секунду за секунду
@export var gravity: float = 980.0
## Если герой упал ниже этой высоты — это как яма
@export var fall_limit_y: float = 600.0
## Скорость отброса от врага (x — в сторону, минус y — вверх)
@export var knockback_velocity: Vector2 = Vector2(160.0, -180.0)
## Сколько секунд после удара управление не перебивает отброс
@export var knockback_time: float = 0.25
## Сколько секунд после удара враги не отнимают жизни
@export var invulnerable_time: float = 1.5
## Отскок после прыжка на врага (минус — вверх)
@export var stomp_bounce: float = -220.0
## Отскок, если в этот момент зажат прыжок
@export var stomp_bounce_high: float = -340.0
## Наибольшая скорость падения при планировании («Омская птица»)
@export var glide_fall_speed: float = 50.0
## За сколько секунд до конца бонуса крылья начинают мигать
@export var bonus_warning_time: float = 1.5
## Скорость взмахов крыльями при планировании
@export var flap_speed: float = 18.0
## Размах взмаха крыльями при планировании, градусов в каждую сторону
@export var wing_flap_degrees: float = 30.0
## Сложенные крылья (бонус есть, но не планируем), градусов
@export var wing_folded_degrees: float = -70.0
## Во сколько раз быстрее бег с бонусом «Кофе»
@export var coffee_speed_multiplier: float = 1.4

@export_group("Анимация")
## На сколько пикселей подпрыгивает картинка на бегу
@export var run_bob_height: float = 1.5
## Длина шага на бегу, пикселей (одно подпрыгивание)
@export var run_step_length: float = 16.0
var footstep_pitch: float = 1.0
var footstep_sound: StringName = &"step"
## Наклон вперёд на бегу, градусов (при обычной скорости бега)
@export var run_tilt_degrees: float = 3.0
## Наклон вперёд в полёте, градусов (при обычной скорости бега). 0 — без наклона
@export var air_tilt_degrees: float = 8.0
## Наклон вперёд при планировании, градусов
@export var glide_tilt_degrees: float = 14.0
## Растяжка при планировании (x — вширь, y — в высоту)
@export var glide_stretch: Vector2 = Vector2(1.1, 0.9)
## Наклон назад при отбросе от врага, градусов
@export var hurt_tilt_degrees: float = 20.0
## Как быстро меняется наклон (больше — резче)
@export var tilt_speed: float = 12.0
## Растяжка в момент прыжка (x, y)
@export var jump_stretch: Vector2 = Vector2(0.8, 1.2)
## Наибольшее сжатие при приземлении: 0.3 — на 30% ниже и шире
@export var land_squash: float = 0.3
## С такой скорости падения сжатие при приземлении наибольшее
@export var land_full_speed: float = 450.0
## Пыль при приземлении, если падал быстрее этого
@export var dust_fall_speed: float = 250.0
## Пыль при развороте на бегу не чаще, чем раз в столько секунд
@export var turn_dust_interval: float = 0.25

# Точка старта, куда герой возвращается, если нет чекпоинта
var start_position: Vector2
# Сколько ещё секунд длится отброс
var knockback_timer: float = 0.0
# Планируем прямо сейчас (для анимации крыльев)
var gliding: bool = false
# Сколько ещё секунд можно прыгнуть после схода с края
var coyote_timer: float = 0.0
# Куда смотрит герой: 1 — вправо, -1 — влево (Body.scale.x)
var facing: float = 1.0
var crouching: bool = false
var _standing_shape: RectangleShape2D
var _crouching_shape: RectangleShape2D
var _standing_center: Vector2
var _head_clearance: PhysicsShapeQueryParameters2D

# Неуязвим после удара врага или возврата после ямы
var _invulnerable: bool = false
# Сколько ещё секунд длится неуязвимость
var _invulnerable_timer: float = 0.0
# Мигание во время неуязвимости
var _blink_tween: Tween
# Время для взмахов и мигания крыльев
var _wing_time: float = 0.0
# Сколько секунд уже пробежал (для подсказки «бег»)
var _run_hint_time: float = 0.0
# Сколько ещё секунд ждёт нажатый заранее прыжок
var _jump_buffer_timer: float = 0.0
# Летим вверх от прыжка с земли: отпустил кнопку — прыжок ниже (отскок от врага не срезается)
var _jump_rising: bool = false
# Стоял ли на земле в прошлом кадре — чтобы заметить приземление
var _was_on_floor: bool = true
# Фаза шага на бегу (для подпрыгивания картинки)
var _run_phase: float = 0.0
# Сколько ещё ждать до следующей пыли от разворота
var _turn_dust_timer: float = 0.0

@onready var body: Node2D = $Body
@onready var pose: Pose = $Body/Pose
@onready var _collision: CollisionShape2D = $CollisionShape2D

@onready var wings: Node2D = $Body/Pose/Wings
@onready var _left_wing: Node2D = $Body/Pose/Wings/LeftWing
@onready var _right_wing: Node2D = $Body/Pose/Wings/RightWing


func _ready() -> void:
	HitStop.reset()
	start_position = global_position
	if OS.has_feature("mobile"):
		pose.base_scale = 1.2
		pose.scale = Vector2.ONE * pose.base_scale
	var skin := ShopCatalog.find(Progress.equipped_skin)
	pose.use_sheets(ShopCatalog.skin_dir(Progress.equipped_skin), skin.get("directional", false))
	_standing_shape = _collision.shape
	_standing_center = _collision.position
	_crouching_shape = _standing_shape.duplicate()
	_crouching_shape.size.y *= CROUCH_HEIGHT
	var headroom := RectangleShape2D.new()
	headroom.size = Vector2(_standing_shape.size.x - 0.1, _standing_shape.size.y - _crouching_shape.size.y - 0.1)
	_head_clearance = PhysicsShapeQueryParameters2D.new()
	_head_clearance.shape = headroom
	_head_clearance.exclude = [get_rid()]
	# По группе героя находят враги (например, сорока)
	add_to_group("player")


## Крылья: видны только с бонусом, машут при планировании, мигают в конце
func _process(delta: float) -> void:
	if not GameState.has_bonus(&"glide"):
		wings.visible = false
		return

	_wing_time += delta
	var angle: float
	if gliding:
		angle = sin(_wing_time * flap_speed) * deg_to_rad(wing_flap_degrees)
	else:
		# Сложены вдоль тела
		angle = deg_to_rad(wing_folded_degrees)
	# Левое крыло поворачиваем в одну сторону, правое — зеркально
	_left_wing.rotation = angle
	_right_wing.rotation = -angle

	wings.visible = true
	wings.modulate.a = 1.0
	var time_left: float = GameState.get_bonus_time(&"glide")
	if time_left < bonus_warning_time:
		if Settings.reduce_flashes:
			# Без мигания: крылья плавно тускнеют к концу бонуса
			wings.modulate.a = lerpf(WINGS_FADED_ALPHA, 1.0, time_left / bonus_warning_time)
		else:
			# Бонус скоро кончится: мигаем
			wings.visible = fmod(_wing_time, WINGS_BLINK_PERIOD) < WINGS_BLINK_PERIOD / 2.0


func _physics_process(delta: float) -> void:
	# Микро-пауза после топота: на пару кадров замираем вместе с врагами
	if HitStop.active():
		return
	# Упал за нижнюю границу уровня
	if global_position.y > fall_limit_y:
		hurt()
		return

	# Отсчёт неуязвимости. На паузе не идёт: _physics_process стоит
	if _invulnerable:
		_invulnerable_timer -= delta
		if _invulnerable_timer <= 0.0:
			_end_invulnerability()

	_update_crouch()
	# Падаем, пока не стоим на земле
	if not is_on_floor():
		velocity.y += gravity * delta

	var stick_jump_held: bool = Input.is_action_pressed(&"touch_jump")
	var jump_held: bool = stick_jump_held or Input.is_action_pressed(&"jump")
	# С птицей: падаем медленно, пока зажат прыжок. Подъём не трогаем
	gliding = false
	if GameState.has_bonus(&"glide") and not is_on_floor() and velocity.y > 0.0 \
			and jump_held:
		velocity.y = minf(velocity.y, glide_fall_speed)
		gliding = true

	# На земле — можно прыгать; сошёл с края — ещё coyote_time секунд можно
	if is_on_floor():
		coyote_timer = coyote_time
		_jump_rising = false
	# Нажатие запоминается на короткое время. Удержание стика повторяет прыжок с земли.
	if Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"touch_jump"):
		_jump_buffer_timer = jump_buffer_time
	var jump_requested: bool = _jump_buffer_timer > 0.0 or (stick_jump_held and is_on_floor())
	if jump_requested and coyote_timer > 0.0 and not crouching:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		coyote_timer = 0.0
		_jump_rising = true
		pose.squash(jump_stretch)
		Sfx.play(&"jump")
		Progress.mark_done(&"jump")
	_jump_buffer_timer -= delta
	if not is_on_floor():
		coyote_timer -= delta

	# Отпустил прыжок на подъёме — подъём медленнее, прыжок ниже.
	# С зажатой кнопкой прыжок полный (по нему считаются провалы)
	if _jump_rising:
		if velocity.y >= 0.0:
			# Долетел до вершины с зажатой кнопкой — длинный прыжок
			_jump_rising = false
			Progress.mark_done(&"long_jump")
		elif not jump_held:
			velocity.y *= jump_cut_multiplier
			_jump_rising = false
			Progress.mark_done(&"short_jump")

	if knockback_timer > 0.0:
		# Пока летим от удара, управление не работает
		knockback_timer -= delta
	else:
		# -1 влево, 1 вправо, 0 стоим
		var direction: float = Input.get_axis("move_left", "move_right")
		velocity.x = direction * get_run_speed()
		if crouching:
			velocity.x *= CROUCH_SPEED

	# Скорость падения до касания земли — для силы приземления
	var fall_speed: float = velocity.y
	move_and_slide()
	_note_hint_actions(delta)
	_animate(delta, fall_speed)


func _update_crouch() -> void:
	if Input.is_action_pressed(&"crouch") and knockback_timer <= 0.0 and (is_on_floor() or crouching):
		_set_crouching(true)
	elif crouching:
		# Проверяем только место для головы: пол и опора под ногами вне запроса.
		var center: Vector2 = _standing_center - Vector2(0, _crouching_shape.size.y * 0.5)
		_head_clearance.transform = global_transform.translated_local(center)
		_head_clearance.collision_mask = collision_mask
		if get_world_2d().direct_space_state.intersect_shape(_head_clearance, 1).is_empty():
			_set_crouching(false)


func _set_crouching(value: bool) -> void:
	if crouching == value:
		return
	crouching = value
	_collision.shape = _crouching_shape if crouching else _standing_shape
	_collision.position = _standing_center + Vector2(0, (_standing_shape.size.y - _collision.shape.size.y) * 0.5)


## Скорость бега с учётом множителя бега и бонуса «Кофе»
func get_run_speed() -> float:
	var run_speed: float = speed * GameState.run_speed_multiplier
	if GameState.has_bonus(&"coffee"):
		return run_speed * coffee_speed_multiplier
	return run_speed


## Яма или падение: герой теряет жизнь и возвращается к кофейне или на старт
func hurt() -> void:
	Sfx.play(&"fall")
	GameState.lose_life()
	_respawn()
	_shake_camera(UiTokens.SHAKE_FALL)


## Удар врага: жизнь минус, отброс и неуязвимость, но без возврата на старт
func hit_by_enemy(enemy_x: float) -> void:
	if _invulnerable:
		return
	Sfx.play(&"hurt")
	GameState.lose_life()

	# Отбрасываем в сторону от врага
	var side: float = 1.0
	if global_position.x < enemy_x:
		side = -1.0
	velocity = Vector2(knockback_velocity.x * side, knockback_velocity.y)
	_jump_rising = false
	# Смотрим на врага, хоть и летим от него
	facing = -side
	body.scale.x = facing
	knockback_timer = knockback_time
	start_invulnerability()
	_shake_camera(UiTokens.SHAKE_HIT)


## Неуязвимость с миганием на invulnerable_time секунд.
## Если уже мигаем — просто продлеваем время.
## С настройкой «меньше вспышек» не мигаем, а просто полупрозрачны
func start_invulnerability() -> void:
	_invulnerable_timer = invulnerable_time
	if _invulnerable:
		return
	_invulnerable = true
	if Settings.reduce_flashes:
		modulate.a = INVULNERABLE_ALPHA
		return
	_blink_tween = create_tween().set_loops()
	_blink_tween.tween_property(self, "modulate:a", BLINK_ALPHA, BLINK_HALF_PERIOD)
	_blink_tween.tween_property(self, "modulate:a", 1.0, BLINK_HALF_PERIOD)


## Отскок вверх после прыжка на врага; с зажатым прыжком — выше
func bounce() -> void:
	_jump_rising = false
	pose.squash(jump_stretch)
	if Input.is_action_pressed(&"jump") or Input.is_action_pressed(&"touch_jump"):
		velocity.y = stomp_bounce_high
	else:
		velocity.y = stomp_bounce


## Действия для обучающих подсказок: побегал, планирует, едет на транспорте
func _note_hint_actions(delta: float) -> void:
	if is_on_floor() and velocity.x != 0.0:
		_run_hint_time += delta
		if _run_hint_time >= RUN_HINT_SECONDS:
			Progress.mark_done(&"run")
	if gliding:
		Progress.mark_done(&"glide")
	# Едем на транспорте (турист тоже движется, но он не транспорт)
	if is_on_floor() and get_platform_velocity().length() > 1.0 and _on_transport():
		Progress.mark_done(&"ride")


## Стоим ли на транспорте (движущейся платформе из группы transport)
func _on_transport() -> bool:
	for i in get_slide_collision_count():
		var collision: KinematicCollision2D = get_slide_collision(i)
		var collider: Object = collision.get_collider()
		if collision.get_normal().y < FLOOR_NORMAL_Y and collider is Node and collider.is_in_group("transport"):
			return true
	return false


## Картинка героя: разворот, анимация, покачивание, наклон, сжатие, пыль.
## На физику не влияет — двигается только Body/Pose
func _animate(delta: float, fall_speed: float) -> void:
	var on_floor: bool = is_on_floor()

	# Разворот по направлению бега. При отбросе не разворачиваемся:
	# герой летит назад, но смотрит на врага
	_turn_dust_timer -= delta
	if knockback_timer <= 0.0 and velocity.x != 0.0:
		var new_facing: float = signf(velocity.x)
		if new_facing != facing:
			facing = new_facing
			if on_floor and _turn_dust_timer <= 0.0:
				_spawn_dust()
				_turn_dust_timer = turn_dust_interval
	body.scale.x = facing

	# Приземление: сжимаемся тем сильнее, чем быстрее падали
	if on_floor and not _was_on_floor:
		var strength: float = clampf(fall_speed / land_full_speed, 0.0, 1.0)
		pose.squash(Vector2(1.0 + land_squash * strength, 1.0 - land_squash * strength))
		if fall_speed >= dust_fall_speed:
			_spawn_dust()
			Sfx.play(&"land")
	_was_on_floor = on_floor

	# Насколько быстро бежим по сравнению с обычным бегом
	var run_amount: float = absf(velocity.x) / speed
	var tilt_degrees: float = 0.0
	pose.stretch = Vector2.ONE
	pose.bob = 0.0
	if knockback_timer > 0.0:
		pose.play(&"hurt")
		tilt_degrees = -hurt_tilt_degrees
	elif crouching:
		pose.play(&"crouch", run_amount * 2.0)
	elif not on_floor:
		if gliding:
			pose.play(&"glide")
			tilt_degrees = glide_tilt_degrees
			pose.stretch = glide_stretch
		else:
			pose.play(&"jump" if velocity.y < 0.0 else &"fall")
			tilt_degrees = air_tilt_degrees * minf(run_amount, MAX_AIR_TILT_RUN)
	elif run_amount > 0.0:
		pose.play(&"run", run_amount)
		tilt_degrees = run_tilt_degrees * run_amount
		# Подпрыгиваем раз за шаг, и на каждый шаг — звук шага
		var step_before: int = floori(_run_phase / PI)
		_run_phase += absf(velocity.x) * delta / run_step_length * PI
		if floori(_run_phase / PI) > step_before:
			Sfx.play(footstep_sound, footstep_pitch)
		pose.bob = absf(sin(_run_phase)) * run_bob_height
	else:
		pose.play(&"idle")
		_run_phase = 0.0
	# Наклон меняем плавно
	pose.tilt = lerp_angle(pose.tilt, deg_to_rad(tilt_degrees), 1.0 - exp(-tilt_speed * delta))


## Облачко пыли у ног. Кладём в уровень, чтобы осталось на месте
func _spawn_dust() -> void:
	if Settings.decorative_effects == 0:
		return
	var dust: Node2D = DUST_SCENE.instantiate()
	get_parent().add_child(dust)
	dust.global_position = Vector2(global_position.x, _bottom_y())


## Тряхнуть камеру героя (Camera2D — ребёнок Player, в тестах её может не быть)
func _shake_camera(strength: float) -> void:
	var camera: Node = get_node_or_null(^"Camera2D")
	if camera != null and camera.has_method(&"shake"):
		camera.call(&"shake", strength)


## Неуязвимость закончилась: перестаём мигать
func _end_invulnerability() -> void:
	_invulnerable = false
	if _blink_tween != null:
		_blink_tween.kill()
	modulate.a = 1.0


## Нижний край героя (по форме коллизии)
func _bottom_y() -> float:
	return _collision.to_global(Vector2(0, _collision.shape.size.y * 0.5)).y


## Вернуть героя к последней кофейне (или на старт) и дать неуязвимость,
## чтобы враг у точки появления не снял жизнь сразу
func _respawn() -> void:
	if GameState.has_checkpoint:
		global_position = GameState.checkpoint
	else:
		global_position = start_position
	velocity = Vector2.ZERO
	knockback_timer = 0.0
	coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_rising = false
	_set_crouching(false)
	pose.reset()
	start_invulnerability()
	respawned.emit()
