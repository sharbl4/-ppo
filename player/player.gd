class_name Player
extends CharacterBody2D

## Скорость бега, пикселей в секунду
@export var speed: float = 192.0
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
## Во сколько раз быстрее бег с бонусом «Кофе»
@export var coffee_speed_multiplier: float = 1.4

# Точка старта, куда герой возвращается, если нет чекпоинта
var start_position: Vector2
# Неуязвим после удара врага или возврата после ямы
var invulnerable: bool = false
# Сколько ещё секунд длится неуязвимость
var invulnerable_timer: float = 0.0
# Сколько ещё секунд длится отброс
var knockback_timer: float = 0.0
# Мигание во время неуязвимости
var blink_tween: Tween
# Планируем прямо сейчас (для анимации крыльев)
var gliding: bool = false
# Время для взмахов и мигания крыльев
var wing_time: float = 0.0
# Сколько ещё секунд можно прыгнуть после схода с края
var coyote_timer: float = 0.0
# Сколько ещё секунд ждёт нажатый заранее прыжок
var jump_buffer_timer: float = 0.0
# Летим вверх от прыжка с земли: отпустил кнопку — прыжок ниже (отскок от врага не срезается)
var jump_rising: bool = false

@onready var wings: Node2D = $Body/Pose/Wings
@onready var left_wing: Node2D = $Body/Pose/Wings/LeftWing
@onready var right_wing: Node2D = $Body/Pose/Wings/RightWing


func _ready() -> void:
	start_position = global_position
	# По группе героя находят враги (например, сорока)
	add_to_group("player")


func _physics_process(delta: float) -> void:
	# Упал за нижнюю границу уровня
	if global_position.y > fall_limit_y:
		hurt()
		return

	# Отсчёт неуязвимости. На паузе не идёт: _physics_process стоит
	if invulnerable:
		invulnerable_timer -= delta
		if invulnerable_timer <= 0.0:
			_end_invulnerability()

	# Падаем, пока не стоим на земле
	if not is_on_floor():
		velocity.y += gravity * delta

	# С птицей: падаем медленно, пока зажат прыжок. Подъём не трогаем
	gliding = false
	if GameState.has_bonus(&"glide") and not is_on_floor() and velocity.y > 0.0 \
			and Input.is_action_pressed("jump"):
		velocity.y = minf(velocity.y, glide_fall_speed)
		gliding = true

	# На земле — можно прыгать; сошёл с края — ещё coyote_time секунд можно
	if is_on_floor():
		coyote_timer = coyote_time
		jump_rising = false
	# Прыжок только по нажатию, удержание не прыгает снова.
	# Нажатие ждёт jump_buffer_time секунд: нажал чуть раньше приземления — прыгнет
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		velocity.y = jump_velocity
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		jump_rising = true
	jump_buffer_timer -= delta
	if not is_on_floor():
		coyote_timer -= delta

	# Отпустил прыжок на подъёме — подъём медленнее, прыжок ниже.
	# С зажатой кнопкой прыжок полный (по нему считаются провалы)
	if jump_rising:
		if velocity.y >= 0.0:
			jump_rising = false
		elif not Input.is_action_pressed("jump"):
			velocity.y *= jump_cut_multiplier
			jump_rising = false

	if knockback_timer > 0.0:
		# Пока летим от удара, управление не работает
		knockback_timer -= delta
	else:
		# -1 влево, 1 вправо, 0 стоим
		var direction: float = Input.get_axis("move_left", "move_right")
		velocity.x = direction * get_run_speed()

	move_and_slide()


## Крылья: видны только с бонусом, машут при планировании, мигают в конце
func _process(delta: float) -> void:
	if not GameState.has_bonus(&"glide"):
		wings.visible = false
		return

	wing_time += delta
	var angle: float
	if gliding:
		angle = sin(wing_time * flap_speed) * deg_to_rad(30.0)
	else:
		# Сложены вдоль тела
		angle = deg_to_rad(-70.0)
	# Левое крыло поворачиваем в одну сторону, правое — зеркально
	left_wing.rotation = angle
	right_wing.rotation = -angle

	wings.visible = true
	# Бонус скоро кончится: мигаем раз в 0.2 секунды
	if GameState.get_bonus_time(&"glide") < bonus_warning_time:
		wings.visible = fmod(wing_time, 0.2) < 0.1


## Скорость бега с учётом множителя бега и бонуса «Кофе»
func get_run_speed() -> float:
	var run_speed: float = speed * GameState.run_speed_multiplier
	if GameState.has_bonus(&"coffee"):
		return run_speed * coffee_speed_multiplier
	return run_speed


## Яма или падение: герой теряет жизнь и возвращается к кофейне или на старт
func hurt() -> void:
	GameState.lose_life()
	respawn()


## Удар врага: жизнь минус, отброс и неуязвимость, но без возврата на старт
func hit_by_enemy(enemy_x: float) -> void:
	if invulnerable:
		return
	GameState.lose_life()

	# Отбрасываем в сторону от врага
	var side: float = 1.0
	if global_position.x < enemy_x:
		side = -1.0
	velocity = Vector2(knockback_velocity.x * side, knockback_velocity.y)
	jump_rising = false
	knockback_timer = knockback_time
	start_invulnerability()


## Неуязвимость с миганием на invulnerable_time секунд.
## Если уже мигаем — просто продлеваем время
func start_invulnerability() -> void:
	invulnerable_timer = invulnerable_time
	if invulnerable:
		return
	invulnerable = true
	blink_tween = create_tween().set_loops()
	blink_tween.tween_property(self, "modulate:a", 0.3, 0.1)
	blink_tween.tween_property(self, "modulate:a", 1.0, 0.1)


## Неуязвимость закончилась: перестаём мигать
func _end_invulnerability() -> void:
	invulnerable = false
	blink_tween.kill()
	modulate.a = 1.0


## Отскок вверх после прыжка на врага; с зажатым прыжком — выше
func bounce() -> void:
	jump_rising = false
	if Input.is_action_pressed("jump"):
		velocity.y = stomp_bounce_high
	else:
		velocity.y = stomp_bounce


## Нижний край героя (по форме коллизии)
func bottom_y() -> float:
	var shape: RectangleShape2D = $CollisionShape2D.shape
	return global_position.y + shape.size.y / 2.0


## Вернуть героя к последней кофейне (или на старт) и дать неуязвимость,
## чтобы враг у точки появления не снял жизнь сразу
func respawn() -> void:
	if GameState.has_checkpoint:
		global_position = GameState.checkpoint
	else:
		global_position = start_position
	velocity = Vector2.ZERO
	knockback_timer = 0.0
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	jump_rising = false
	start_invulnerability()
