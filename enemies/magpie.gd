extends Enemy

# Сорока: висит на месте, а когда герой рядом — пикирует на него и возвращается.
# Прыжок сверху её побеждает, даже во время пике (это умеет любой Enemy).

## Если герой ближе этого расстояния — сорока пикирует
@export var detect_radius: float = 90.0
## Скорость пикирования, пикселей в секунду
@export var dive_speed: float = 200.0
## Скорость возвращения на место
@export var return_speed: float = 80.0
## Сколько секунд отдыхает на месте после возвращения
@export var rest_time: float = 1.0
## На сколько пикселей покачивается, пока висит
@export var hover_height: float = 3.0

enum State { HOVER, DIVE, RETURN }

var state: State = State.HOVER
# Точка, где сорока висит
var home: Vector2
# Куда пикирует: где герой будет к концу пике
var target: Vector2
# Сколько ещё отдыхать до следующего пике
var rest_timer: float = 0.0
var time: float = 0.0

@onready var body: Node2D = $Body


func _ready() -> void:
	home = position


func move(delta: float) -> void:
	match state:
		State.HOVER:
			time += delta
			position.y = home.y + sin(time * 3.0) * hover_height
			rest_timer -= delta
			var player: Player = get_tree().get_first_node_in_group("player") as Player
			if rest_timer <= 0.0 and player != null:
				if global_position.distance_to(player.global_position) < detect_radius:
					# Цель выбираем один раз: за героем не доворачиваем
					target = aim_at(player)
					state = State.DIVE
		State.DIVE:
			if fly_to(target, dive_speed, delta):
				state = State.RETURN
		State.RETURN:
			if fly_to(home, return_speed, delta):
				rest_timer = rest_time
				state = State.HOVER


## Куда пикировать: туда, где окажется герой, пока сорока летит,
## иначе бегущего не догнать. Упреждаем только по x: от пике спасает прыжок
func aim_at(player: Player) -> Vector2:
	var aim: Vector2 = player.global_position
	# Время полёта зависит от того, куда летим, поэтому уточняем пару раз
	for i in 2:
		var flight_time: float = global_position.distance_to(aim) / dive_speed
		aim.x = player.global_position.x + player.velocity.x * flight_time
	return position + (aim - global_position)


## Лететь к точке. Возвращает true, когда долетели
func fly_to(point: Vector2, fly_speed: float, delta: float) -> bool:
	# Смотрим в сторону полёта
	if point.x > position.x:
		body.scale.x = 1.0
	elif point.x < position.x:
		body.scale.x = -1.0
	position = position.move_toward(point, fly_speed * delta)
	return position == point
