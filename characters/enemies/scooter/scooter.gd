extends Enemy

## Самокат из кикшеринга: быстро едет по земле, на краю или у стены разворачивается.
## Прыжок сверху ломает его пополам: половинки и колёса разлетаются и падают за экран.
## Сбоку — урон, как от любого врага.

## Разброс разлёта частей при поломке: скорость вбок и вращение умножаются
## на случайное число от SPREAD_MIN до SPREAD_MAX, скорость вверх — от LIFT_MIN до LIFT_MAX
const PIECE_SPREAD_MIN: float = 0.8
const PIECE_SPREAD_MAX: float = 1.2
const PIECE_LIFT_MIN: float = 0.9
const PIECE_LIFT_MAX: float = 1.1

## Скорость — доля от скорости героя (Tempo.HERO_SPEED).
## Меньше 1: героя не догоняет, его можно обогнать и перепрыгнуть
@export var speed_ratio: float = 0.6
## Куда едет в начале
@export_enum("Влево:-1", "Вправо:1") var start_direction: int = -1
## Сам встаёт на землю под собой, если она не дальше этого (0 — не искать)
@export var floor_snap_distance: float = 200.0
## Если правая граница больше левой, самокат разворачивается внутри своего участка.
@export var patrol_min_x: float = 0.0
@export var patrol_max_x: float = 0.0

@export_group("Анимация")
## Радиус колёс, пикселей: по нему колёса крутятся точно под скорость
@export var wheel_radius: float = 3.0
## Наклон при развороте (задирает нос), градусов
@export var turn_tilt_degrees: float = 12.0
## Скорость разлёта половинок при поломке: x — вбок, y — вверх (минус), пикселей в секунду
@export var break_velocity: Vector2 = Vector2(60.0, -150.0)
## Скорость разлёта колёс: отскакивают выше и дальше половинок
@export var wheel_velocity: Vector2 = Vector2(100.0, -220.0)
## Вращение половинок при поломке, радиан в секунду
@export var break_spin: float = 6.0
## Вращение колёс при поломке, радиан в секунду
@export var wheel_spin: float = 15.0

# Скорость, пикселей в секунду (считается в _ready из speed_ratio)
var speed: float = 0.0
# 1 — едем вправо, -1 — влево
var direction: float = -1.0
# Уже встал на землю (это делается один раз, в первом физическом кадре)
var snapped_to_floor: bool = false

# Части сломанного самоката, их скорости и вращение (по одному на часть)
var _pieces: Array[Node2D] = []
var _piece_velocities: Array[Vector2] = []
var _piece_spins: Array[float] = []

@onready var body: Node2D = $Body
@onready var wall_ray: RayCast2D = $Body/WallRay
@onready var _floor_ray: RayCast2D = $Body/FloorRay
@onready var pose: Pose = $Body/Pose
@onready var back_half: Node2D = $Body/Pose/Placeholder/BackHalf
@onready var front_half: Node2D = $Body/Pose/Placeholder/FrontHalf
@onready var back_wheel: Node2D = $Body/Pose/Placeholder/BackWheel
@onready var front_wheel: Node2D = $Body/Pose/Placeholder/FrontWheel
@onready var deck_back: Polygon2D = $Body/Pose/Placeholder/BackHalf/DeckBack
@onready var deck_front: Polygon2D = $Body/Pose/Placeholder/FrontHalf/DeckFront
@onready var deck_sticker: Polygon2D = $Body/Pose/Placeholder/BackHalf/Sticker


func _ready() -> void:
	direction = start_direction
	body.scale.x = direction
	speed = speed_ratio * Tempo.HERO_SPEED
	deck_back.color = UiTokens.SCOOTER_YELLOW
	deck_front.color = UiTokens.SCOOTER_PURPLE
	deck_sticker.color = UiTokens.SCOOTER_PURPLE


## Колёса крутятся: за оборот самокат проезжает длину колеса
func _process(delta: float) -> void:
	if dead:
		return
	pose.play(&"ride")
	var angle: float = speed * delta / wheel_radius
	back_wheel.rotation += angle
	front_wheel.rotation += angle


## Едет по земле, на краю или у стены разворачивается (Enemy зовёт каждый физический кадр)
func move(delta: float) -> void:
	if not snapped_to_floor:
		snapped_to_floor = true
		FloorSnap.snap(self, $CollisionShape2D.shape.size.y / 2.0, floor_snap_distance)

	position.x += direction * speed * delta
	if patrol_max_x > patrol_min_x and ((direction < 0 and position.x <= patrol_min_x)
			or (direction > 0 and position.x >= patrol_max_x)):
		position.x = clampf(position.x, patrol_min_x, patrol_max_x)
		turn_around()
		return

	# Лучи обновляем сразу: после разворота они смотрят в другую сторону
	wall_ray.force_raycast_update()
	_floor_ray.force_raycast_update()
	# Стена (или турист) впереди — героя не считаем, в него самокат врезается
	var wall_ahead: bool = wall_ray.is_colliding() and not wall_ray.get_collider() is Player
	# Под передним колесом нет земли — край или открытый люк
	var edge_ahead: bool = not _floor_ray.is_colliding()
	if wall_ahead or edge_ahead:
		turn_around()


## Развернуться: меняем направление и отражаем картинку вместе с лучами
func turn_around() -> void:
	direction = -direction
	body.scale.x = direction
	pose.kick(-deg_to_rad(turn_tilt_degrees))


## Поломка: половинки и колёса уходят из картинки в корень самоката и разлетаются.
## Назад от хода — задняя половинка и колесо, вперёд — передние. Самокат сам стоит на месте
func start_death_animation() -> void:
	# Половинки — из заглушки; если видны кадры Антона, на время поломки показываем её
	pose.placeholder.visible = true
	_add_piece(back_half, break_velocity, break_spin)
	_add_piece(front_half, break_velocity, break_spin)
	_add_piece(back_wheel, wheel_velocity, wheel_spin)
	_add_piece(front_wheel, wheel_velocity, wheel_spin)
	body.visible = false


## Части падают и крутятся; все упали за экран — удаляемся
func fall(delta: float) -> void:
	stars.rotation += stars_speed * delta
	var all_fallen: bool = true
	for i in _pieces.size():
		_piece_velocities[i].y += death_gravity * delta
		_pieces[i].position += _piece_velocities[i] * delta
		_pieces[i].rotation += _piece_spins[i] * delta
		if _pieces[i].position.y < death_fall_distance:
			all_fallen = false
	if all_fallen:
		queue_free()


## Часть отлетает в свою сторону (задние — назад, передние — вперёд) и крутится туда же
func _add_piece(piece: Node2D, velocity: Vector2, spin: float) -> void:
	var side: float = signf(piece.global_position.x - global_position.x)
	piece.reparent(self)
	_pieces.append(piece)
	var spread: float = randf_range(PIECE_SPREAD_MIN, PIECE_SPREAD_MAX)
	_piece_velocities.append(Vector2(velocity.x * side * spread, velocity.y * randf_range(PIECE_LIFT_MIN, PIECE_LIFT_MAX)))
	_piece_spins.append(spin * side * spread)
