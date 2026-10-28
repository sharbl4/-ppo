extends Control

## Маленькая копия сенсорной кнопки (как в touch_controls.tscn) для плашки подсказки:
## круг и стрелка. Зажатая кнопка (подсказка «держи») — круг ярче, как при нажатии.

## Размер значка (сенсорная кнопка — 56, значок вдвое меньше)
const SIZE: float = 28.0
## Стрелки кнопок в квадрате 56×56 — те же, что в touch_controls.tscn
const ARROWS: Dictionary = {
	&"move_left": [Vector2(20, 28), Vector2(34, 18), Vector2(34, 38)],
	&"move_right": [Vector2(36, 28), Vector2(22, 18), Vector2(22, 38)],
	&"jump": [Vector2(28, 19), Vector2(18, 35), Vector2(38, 35)],
}

## Какая кнопка: move_left, move_right или jump
var action: StringName = &"jump"
## Нарисовать нажатой
var pressed: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var scale_to_icon: float = SIZE / 56.0
	# Круг: как текстура кнопки (обычная 0.35, нажатая 0.6)
	var alpha: float = 0.6 if pressed else 0.35
	draw_circle(Vector2(SIZE, SIZE) / 2.0, SIZE / 2.0 * 0.9, Color(1.0, 1.0, 1.0, alpha))
	# Зажатая — ещё и кольцо вокруг, чтобы отличалась от простого нажатия
	if pressed:
		draw_arc(Vector2(SIZE, SIZE) / 2.0, SIZE / 2.0 - 0.5, 0.0, TAU, 24, Color.WHITE, 1.0)
	var points: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in ARROWS[action]:
		points.append(point * scale_to_icon)
	draw_colored_polygon(points, Color(1.0, 1.0, 1.0, 0.7))
