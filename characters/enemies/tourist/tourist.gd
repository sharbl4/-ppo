extends AnimatableBody2D

## Турист с картой: урона не наносит, медленно топчется туда-обратно.
## Твёрдый — на него можно запрыгнуть, как на ступеньку (не выше 2 тайлов).
## Иногда фотографирует: вспышка на долю секунды, просто для жизни.
## Слой физики 2 («люди»): герой и самокат в него упираются, голуби проходят насквозь.

## Скорость ходьбы — доля от скорости героя (Tempo.HERO_SPEED)
@export var speed_ratio: float = 0.2
## На сколько пикселей уходит в каждую сторону от точки старта (0 — стоит на месте)
@export var patrol_distance: float = 32.0
## Фото не чаще, чем раз в столько секунд
@export var photo_interval_min: float = 3.0
## И не реже, чем раз в столько секунд
@export var photo_interval_max: float = 7.0
## Сколько секунд горит вспышка
@export var flash_time: float = 0.3
## Сжатие картинки в момент фото (x — вширь, y — в высоту)
@export var photo_squash: Vector2 = Vector2(1.08, 0.92)
## Сам встаёт на землю под собой, если она не дальше этого (0 — не искать)
@export var floor_snap_distance: float = 200.0

@export_group("Анимация")
## Покачивание с ноги на ногу, градусов
@export var sway_degrees: float = 3.0
## Скорость переминания на месте
@export var idle_sway_speed: float = 2.5
## Скорость переминания на ходу
@export var walk_sway_speed: float = 6.0
## На сколько пикселей поднимается нога
@export var step_height: float = 1.0

# Скорость ходьбы, пикселей в секунду (считается в _ready из speed_ratio)
var speed: float = 0.0
# 1 — идём вправо, -1 — влево
var direction: float = 1.0
# Середина топтания — там, где туриста поставили в уровне
var start_x: float
# Уже встал на землю (это делается один раз, в первом физическом кадре)
var snapped_to_floor: bool = false

# Сколько секунд до следующего фото и сколько ещё горит вспышка
var _photo_timer: float = 0.0
var _flash_timer: float = 0.0
# Фаза переминания с ноги на ногу
var _sway_phase: float = 0.0

@onready var body: Node2D = $Body
@onready var flash: Node2D = $Body/Pose/Flash
@onready var pose: Pose = $Body/Pose
@onready var _left_leg: Node2D = $Body/Pose/Placeholder/LeftLeg
@onready var _right_leg: Node2D = $Body/Pose/Placeholder/RightLeg


func _ready() -> void:
	start_x = position.x
	speed = speed_ratio * Tempo.HERO_SPEED
	direction = [-1.0, 1.0].pick_random()
	body.scale.x = direction
	_photo_timer = randf_range(photo_interval_min, photo_interval_max)
	flash.visible = false


## Переминается с ноги на ногу: качается и по очереди приподнимает ноги
func _process(delta: float) -> void:
	var walking: bool = patrol_distance > 0.0 and _flash_timer <= 0.0
	if _flash_timer > 0.0:
		pose.play(&"photo")
	elif walking:
		pose.play(&"walk")
	else:
		pose.play(&"idle")
	_sway_phase += delta * (walk_sway_speed if walking else idle_sway_speed)
	var sway: float = sin(_sway_phase)
	pose.tilt = deg_to_rad(sway_degrees) * sway
	_left_leg.position.y = -maxf(sway, 0.0) * step_height
	_right_leg.position.y = -maxf(-sway, 0.0) * step_height


func _physics_process(delta: float) -> void:
	if not snapped_to_floor:
		snapped_to_floor = true
		FloorSnap.snap(self, $CollisionShape2D.shape.size.y / 2.0, floor_snap_distance)

	# Пока горит вспышка — стоим на месте
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			flash.visible = false
		return

	_photo_timer -= delta
	if _photo_timer <= 0.0:
		take_photo()
		return

	if patrol_distance > 0.0:
		walk(delta)


## Шаг туда-обратно в пределах patrol_distance
func walk(delta: float) -> void:
	position.x += direction * speed * delta
	if position.x > start_x + patrol_distance:
		position.x = start_x + patrol_distance
		turn_around()
	elif position.x < start_x - patrol_distance:
		position.x = start_x - patrol_distance
		turn_around()


## Развернуться: идти в другую сторону
func turn_around() -> void:
	direction = -direction
	body.scale.x = direction


## Щёлк: вспышка и новый случайный срок до следующего фото.
## С настройкой «меньше вспышек» фотографирует без вспышки
func take_photo() -> void:
	flash.visible = not Settings.reduce_flashes
	_flash_timer = flash_time
	pose.squash(photo_squash)
	_photo_timer = randf_range(photo_interval_min, photo_interval_max)
