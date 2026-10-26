extends Enemy

# Ворона: летает туда-обратно по волнистой линии (синусоиде).
# Прыжок сверху её побеждает (это умеет любой Enemy).

## Скорость полёта по горизонтали, пикселей в секунду
@export var speed: float = 60.0
## На сколько пикселей улетает в каждую сторону от точки старта
@export var patrol_distance: float = 70.0
## Высота волны, пикселей вверх и вниз
@export var wave_amplitude: float = 14.0
## Частота волны (чем больше, тем чаще)
@export var wave_speed: float = 3.0

@export_group("Анимация")
## Скорость взмахов крыльями
@export var flap_speed: float = 12.0

# 1 — летим вправо, -1 — влево
var direction: float = 1.0
var start_position: Vector2
# Своё время у каждой вороны, чтобы они летали не синхронно
var time: float = 0.0

@onready var body: Node2D = $Body
@onready var pose: Pose = $Body/Pose
@onready var wing: Node2D = $Body/Pose/Placeholder/Wing


func _ready() -> void:
	start_position = position
	time = randf() * TAU


func move(delta: float) -> void:
	time += delta
	position.x += direction * speed * delta
	position.y = start_position.y + sin(time * wave_speed) * wave_amplitude

	# Долетели до края — разворачиваемся
	if position.x > start_position.x + patrol_distance:
		position.x = start_position.x + patrol_distance
		turn_around()
	elif position.x < start_position.x - patrol_distance:
		position.x = start_position.x - patrol_distance
		turn_around()


## Машет крыльями: крыло «складывается» вниз и раскрывается вверх
func _process(_delta: float) -> void:
	if dead:
		return
	pose.play(&"fly")
	wing.scale.y = cos(time * flap_speed)


## Развернуться и отразить картинку
func turn_around() -> void:
	direction = -direction
	body.scale.x = direction
