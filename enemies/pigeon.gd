extends Enemy

# Голубь: ходит туда-обратно и отнимает у героя жизнь при касании.
# Если прыгнуть ему на голову — погибает (это умеет любой Enemy).

## Скорость ходьбы, пикселей в секунду
@export var speed: float = 40.0
## На сколько пикселей уходит в каждую сторону от точки старта
@export var patrol_distance: float = 48.0
## Случайный разброс скорости: 0.3 — это ±30%
@export var speed_spread: float = 0.3
## Сам встаёт на землю под собой, если она не дальше этого (0 — не искать)
@export var floor_snap_distance: float = 200.0

# 1 — идём вправо, -1 — влево
var direction: float = 1.0
# Середина патруля — там, где голубя поставили в уровне
var start_x: float
# Уже встал на землю (это делается один раз, в первом физическом кадре)
var snapped_to_floor: bool = false

@onready var body: Node2D = $Body
@onready var wall_ray: RayCast2D = $Body/WallRay


func _ready() -> void:
	start_x = position.x
	# Чтобы голуби ходили по-разному: своя скорость, направление и точка старта
	speed *= randf_range(1.0 - speed_spread, 1.0 + speed_spread)
	direction = [-1.0, 1.0].pick_random()
	body.scale.x = direction
	position.x = start_x + randf_range(-patrol_distance, patrol_distance)


func move(delta: float) -> void:
	if not snapped_to_floor:
		snapped_to_floor = true
		snap_to_floor()

	position.x += direction * speed * delta

	# Дошли до края патруля — разворачиваемся
	if position.x > start_x + patrol_distance:
		position.x = start_x + patrol_distance
		turn_around()
	elif position.x < start_x - patrol_distance:
		position.x = start_x - patrol_distance
		turn_around()
	# Упёрлись в стену (героя не считаем)
	elif wall_ray.is_colliding() and not wall_ray.get_collider() is Player:
		turn_around()


## Развернуться: меняем направление и отражаем картинку вместе с лучом
func turn_around() -> void:
	direction = -direction
	body.scale.x = direction


## Опуститься на землю под собой (делается в первом физическом кадре)
func snap_to_floor() -> void:
	FloorSnap.snap(self, $CollisionShape2D.shape.size.y / 2.0, floor_snap_distance)
