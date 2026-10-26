extends Enemy

# Самокат из кикшеринга: быстро едет по земле, на краю или у стены разворачивается.
# Железный, поэтому прыжком сверху не убивается: герой отскакивает, как от птицы,
# но без очков и без урона. Сбоку — урон, как от любого врага.

## Скорость — доля от скорости героя (Tempo.HERO_SPEED).
## Меньше 1: героя не догоняет, его можно обогнать и перепрыгнуть
@export var speed_ratio: float = 0.6
## Куда едет в начале
@export_enum("Влево:-1", "Вправо:1") var start_direction: int = -1
## Сам встаёт на землю под собой, если она не дальше этого (0 — не искать)
@export var floor_snap_distance: float = 200.0

@export_group("Анимация")
## Радиус колёс, пикселей: по нему колёса крутятся точно под скорость
@export var wheel_radius: float = 3.0
## Наклон при развороте (задирает нос), градусов
@export var turn_tilt_degrees: float = 12.0

# Скорость, пикселей в секунду (считается в _ready из speed_ratio)
var speed: float = 0.0
# 1 — едем вправо, -1 — влево
var direction: float = -1.0
# Уже встал на землю (это делается один раз, в первом физическом кадре)
var snapped_to_floor: bool = false
# Герой отскочил и ещё касается самоката: удар сбоку в это время не считаем,
# иначе на взлёте после отскока он сразу получил бы урон
var bounced: bool = false

@onready var body: Node2D = $Body
@onready var wall_ray: RayCast2D = $Body/WallRay
@onready var floor_ray: RayCast2D = $Body/FloorRay
@onready var pose: Pose = $Body/Pose
@onready var back_wheel: Node2D = $Body/Pose/Placeholder/BackWheel
@onready var front_wheel: Node2D = $Body/Pose/Placeholder/FrontWheel


func _ready() -> void:
	direction = start_direction
	body.scale.x = direction
	speed = speed_ratio * Tempo.HERO_SPEED


func move(delta: float) -> void:
	if not snapped_to_floor:
		snapped_to_floor = true
		FloorSnap.snap(self, $CollisionShape2D.shape.size.y / 2.0, floor_snap_distance)

	position.x += direction * speed * delta

	# Лучи обновляем сразу: после разворота они смотрят в другую сторону
	wall_ray.force_raycast_update()
	floor_ray.force_raycast_update()
	# Стена (или турист) впереди — героя не считаем, в него самокат врезается
	var wall_ahead: bool = wall_ray.is_colliding() and not wall_ray.get_collider() is Player
	# Под передним колесом нет земли — край или открытый люк
	var edge_ahead: bool = not floor_ray.is_colliding()
	if wall_ahead or edge_ahead:
		turn_around()


## Колёса крутятся: за оборот самокат проезжает длину колеса
func _process(delta: float) -> void:
	pose.play(&"ride")
	var angle: float = speed * delta / wheel_radius
	back_wheel.rotation += angle
	front_wheel.rotation += angle


## Развернуться: меняем направление и отражаем картинку вместе с лучами
func turn_around() -> void:
	direction = -direction
	body.scale.x = direction
	pose.kick(-deg_to_rad(turn_tilt_degrees))


## Как у всех врагов, но запоминаем, что героя больше нет рядом
func check_player_touch() -> void:
	var touching: bool = false
	for other in get_overlapping_bodies():
		if other is Player:
			touching = true
			touch_player(other)
	if not touching:
		bounced = false


## Сверху: только отскок, самокат цел
func on_stomp(player: Player) -> void:
	player.bounce()
	Sfx.play(&"scooter_bounce")
	bounced = true


## Сбоку: урон, если герой не отскакивает от нас прямо сейчас
func on_side_touch(player: Player) -> void:
	if bounced:
		return
	super(player)
