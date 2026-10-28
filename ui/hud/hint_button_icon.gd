extends Control

## Маленькая копия сенсорной кнопки для плашки подсказки: рисует её TouchButtonFace
## (тот же круг и стрелка в палитре). Зажатая кнопка (подсказка «держи») — как нажатая.

## Размер значка (сенсорная кнопка — 56, значок вдвое меньше)
const SIZE: float = 28.0

## Какая кнопка: move_left, move_right или jump
var action: StringName = &"jump"
## Нарисовать нажатой
var pressed: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	TouchButtonFace.draw_face(self, Vector2(SIZE, SIZE) / 2.0, SIZE, action, pressed)
