extends AnimatableBody2D

# Движущаяся платформа (маршрутка): ездит туда-обратно между стартом и смещением

## Куда едет от точки старта
@export var offset: Vector2 = Vector2(96.0, 0.0)
## Сколько секунд едет в одну сторону
@export var travel_time: float = 2.0
## Сколько секунд стоит на каждом конце
@export var pause_time: float = 0.5


func _ready() -> void:
	var start: Vector2 = position
	var tween: Tween = create_tween().set_loops()
	# Двигаем в физическом кадре, чтобы герой ехал вместе с платформой
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "position", start + offset, travel_time)
	tween.tween_interval(pause_time)
	tween.tween_property(self, "position", start, travel_time)
	tween.tween_interval(pause_time)
