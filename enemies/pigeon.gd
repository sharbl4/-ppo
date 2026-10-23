extends Area2D

# Голубь: ходит туда-обратно и отнимает у героя жизнь при касании

## Скорость ходьбы, пикселей в секунду
@export var speed: float = 40.0
## На сколько пикселей уходит в каждую сторону от точки старта
@export var patrol_distance: float = 48.0
## Случайный разброс скорости: 0.3 — это ±30%
@export var speed_spread: float = 0.3

# 1 — идём вправо, -1 — влево
var direction: float = 1.0
# Середина патруля — там, где голубя поставили в уровне
var start_x: float

@onready var body: Node2D = $Body
@onready var wall_ray: RayCast2D = $Body/WallRay


func _ready() -> void:
	start_x = position.x
	# Чтобы голуби ходили по-разному: своя скорость, направление и точка старта
	speed *= randf_range(1.0 - speed_spread, 1.0 + speed_spread)
	direction = [-1.0, 1.0].pick_random()
	body.scale.x = direction
	position.x = start_x + randf_range(-patrol_distance, patrol_distance)


func _physics_process(delta: float) -> void:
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

	# Проверяем каждый кадр, чтобы урон прошёл и после неуязвимости
	for other in get_overlapping_bodies():
		if other is Player:
			other.hit_by_enemy(global_position.x)


## Развернуться: меняем направление и отражаем картинку вместе с лучом
func turn_around() -> void:
	direction = -direction
	body.scale.x = direction
