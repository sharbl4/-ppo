extends Enemy

# Голубь: ходит туда-обратно и отнимает у героя жизнь при касании.
# Если прыгнуть ему на голову — погибает.

## Скорость ходьбы, пикселей в секунду
@export var speed: float = 40.0
## На сколько пикселей уходит в каждую сторону от точки старта
@export var patrol_distance: float = 48.0
## Случайный разброс скорости: 0.3 — это ±30%
@export var speed_spread: float = 0.3
## Сколько очков за прыжок на голубя
@export var stomp_score: int = 3

# 1 — идём вправо, -1 — влево
var direction: float = 1.0
# Середина патруля — там, где голубя поставили в уровне
var start_x: float
# Голубь уже побеждён и сплющивается
var dead: bool = false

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
	if dead:
		return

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

	check_player_touch()


## Развернуться: меняем направление и отражаем картинку вместе с лучом
func turn_around() -> void:
	direction = -direction
	body.scale.x = direction


## Сначала проверяем прыжок сверху, и только потом — урон
func touch_player(player: Player) -> void:
	if dead:
		return
	if is_stomped_by(player):
		die(player)
	else:
		player.hit_by_enemy(global_position.x)


## Герой падает сверху: летит вниз и его низ выше середины голубя
func is_stomped_by(player: Player) -> bool:
	if player.velocity.y <= 0.0:
		return false
	# Касание замечается с опозданием на кадр, поэтому берём,
	# где был низ героя кадр назад
	var delta: float = get_physics_process_delta_time()
	var previous_bottom: float = player.bottom_y() - player.velocity.y * delta
	return previous_bottom < global_position.y


## Голубь побеждён: очки, отскок героя, сплющиться и исчезнуть
func die(player: Player) -> void:
	dead = true
	# Коллизию выключаем сразу, флаг dead не даст урона в этом же кадре
	$CollisionShape2D.set_deferred("disabled", true)
	GameState.add_score(stomp_score)
	player.bounce()

	var tween: Tween = create_tween()
	tween.tween_property(body, "scale", Vector2(1.4 * direction, 0.3), 0.15)
	tween.tween_callback(queue_free)
