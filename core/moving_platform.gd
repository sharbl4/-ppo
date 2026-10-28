extends AnimatableBody2D

## Движущаяся платформа (транспорт): ездит туда-обратно между стартом и смещением.
## Точка начала — середина крыши. Виды транспорта — наследованные сцены
## с картинкой в Visual (нарисованы мордой вправо).

## Куда едет от точки старта. Ноль — стоит на месте
@export var offset: Vector2 = Vector2(96.0, 0.0)
## Средняя скорость — доля от скорости героя (Tempo.HERO_SPEED). Едет по синусу:
## в середине пути в π/2 раза быстрее средней. Не больше 0.63 — иначе в середине
## быстрее героя, и прыжок с крыши (герой забирает скорость платформы) летит
## дальше обычного. check_level предупредит
@export var speed_ratio: float = 0.6
## Сколько секунд стоит на каждом конце
@export var pause_time: float = 0.15

# Сколько секунд едет в одну сторону (считается по длине пути и скорости)
var travel_time: float = 0.0

@onready var _visual: Node2D = $Visual


func _ready() -> void:
	# По группе герой узнаёт, что едет на транспорте (подсказка «ride»)
	add_to_group("transport")
	if offset == Vector2.ZERO:
		return
	var start: Vector2 = position
	travel_time = offset.length() / maxf(speed_ratio * Tempo.HERO_SPEED, 1.0)
	var tween: Tween = create_tween().set_loops()
	# Двигаем в физическом кадре, чтобы герой ехал вместе с платформой
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	# Туда: разворачиваемся мордой по ходу и едем
	tween.tween_callback(_face.bind(offset.x))
	tween.tween_property(self, "position", start + offset, travel_time)
	tween.tween_interval(pause_time)
	# Обратно
	tween.tween_callback(_face.bind(-offset.x))
	tween.tween_property(self, "position", start, travel_time)
	tween.tween_interval(pause_time)


## Повернуть картинку мордой в сторону движения по x
func _face(move_x: float) -> void:
	if move_x > 0.0:
		_visual.scale.x = 1.0
	elif move_x < 0.0:
		_visual.scale.x = -1.0
