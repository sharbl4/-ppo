extends Enemy

## Сорока: висит на месте, а когда герой рядом — пикирует на него и возвращается.
## Прыжок сверху её побеждает, даже во время пике (это умеет любой Enemy).

enum State { HOVER, DIVE, RETURN }

## Если герой ближе этого расстояния — сорока пикирует
@export var detect_radius: float = 90.0
## Скорость пикирования — доля от скорости героя (Tempo.HERO_SPEED).
## Больше 1: пике быстрее героя и читается как атака
@export var dive_speed_ratio: float = 1.2
## Скорость возвращения на место — доля от скорости героя
@export var return_speed_ratio: float = 0.6
## Сколько секунд отдыхает на месте после возвращения
@export var rest_time: float = 0.8
## На сколько пикселей покачивается, пока висит
@export var hover_height: float = 3.0
## Как часто покачивается в зависании (больше — чаще)
@export var hover_speed: float = 3.0

@export_group("Анимация")
## Скорость взмахов крыльями
@export var flap_speed: float = 12.0
## В пике крыло прижато: его высота (1 — раскрыто полностью)
@export var dive_wing_scale: float = 0.35
## В пике крыло отведено назад, градусов
@export var dive_wing_angle: float = 30.0
## Наибольший наклон клювом вниз в пике, градусов
@export var dive_tilt_max: float = 50.0
## Как быстро меняется наклон (больше — резче)
@export var tilt_speed: float = 10.0

var state: State = State.HOVER
# Куда пикирует: где герой будет к концу пике
var target: Vector2
var time: float = 0.0

# Скорости пике и возврата, пикселей в секунду (считаются в _ready)
var _dive_speed: float = 0.0
var _return_speed: float = 0.0
# Точка, где сорока висит
var _home: Vector2
# Сколько ещё отдыхать до следующего пике
var _rest_timer: float = 0.0
# Время для взмахов (идёт всегда, а не только пока висит)
var _flap_time: float = 0.0

@onready var body: Node2D = $Body
@onready var pose: Pose = $Body/Pose
@onready var wing: Node2D = $Body/Pose/Placeholder/Wing


func _ready() -> void:
	_home = position
	_dive_speed = dive_speed_ratio * Tempo.HERO_SPEED
	_return_speed = return_speed_ratio * Tempo.HERO_SPEED


## Висит и возвращается — машет крыльями; в пике — крылья прижаты, клюв вниз
func _process(delta: float) -> void:
	if dead:
		return
	_flap_time += delta
	var tilt: float = 0.0
	if state == State.DIVE:
		pose.play(&"dive")
		wing.scale.y = dive_wing_scale
		wing.rotation = -deg_to_rad(dive_wing_angle)
		# Наклон по направлению пике (картинка уже отражена в сторону полёта)
		var dir: Vector2 = target - position
		tilt = clampf(atan2(dir.y, absf(dir.x)), 0.0, deg_to_rad(dive_tilt_max))
	else:
		pose.play(&"fly")
		wing.scale.y = cos(_flap_time * flap_speed)
		wing.rotation = 0.0
	pose.tilt = lerp_angle(pose.tilt, tilt, 1.0 - exp(-tilt_speed * delta))


## Висит, пикирует на героя или возвращается — смотря по состоянию (Enemy зовёт каждый физический кадр)
func move(delta: float) -> void:
	match state:
		State.HOVER:
			time += delta
			position.y = _home.y + sin(time * hover_speed) * hover_height
			_rest_timer -= delta
			var player: Player = get_tree().get_first_node_in_group("player") as Player
			if _rest_timer <= 0.0 and player != null:
				if global_position.distance_to(player.global_position) < detect_radius:
					# Цель выбираем один раз: за героем не доворачиваем
					target = _aim_at(player)
					state = State.DIVE
		State.DIVE:
			if _fly_to(target, _dive_speed, delta):
				state = State.RETURN
		State.RETURN:
			if _fly_to(_home, _return_speed, delta):
				_rest_timer = rest_time
				state = State.HOVER


## Куда пикировать: туда, где окажется герой, пока сорока летит,
## иначе бегущего не догнать. Упреждаем только по x: от пике спасает прыжок
func _aim_at(player: Player) -> Vector2:
	var aim: Vector2 = player.global_position
	# Время полёта зависит от того, куда летим, поэтому уточняем пару раз
	for i in 2:
		var flight_time: float = global_position.distance_to(aim) / _dive_speed
		aim.x = player.global_position.x + player.velocity.x * flight_time
	return position + (aim - global_position)


## Лететь к точке. Возвращает true, когда долетели
func _fly_to(point: Vector2, fly_speed: float, delta: float) -> bool:
	# Смотрим в сторону полёта
	if point.x > position.x:
		body.scale.x = 1.0
	elif point.x < position.x:
		body.scale.x = -1.0
	position = position.move_toward(point, fly_speed * delta)
	return position == point
