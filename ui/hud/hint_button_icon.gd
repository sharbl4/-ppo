extends Control

## Стик в плашке подсказки. При удержании подсвечиваем рукоятку.

## Размер значка (сенсорная кнопка — 56, значок вдвое меньше)
const SIZE: float = 28.0
const DIRECTIONS: Dictionary[StringName, Vector2] = {
	&"move_left": Vector2.LEFT,
	&"move_right": Vector2.RIGHT,
	&"jump": Vector2.UP,
	&"crouch": Vector2.DOWN,
}

## Какая кнопка: move_left, move_right или jump
var action: StringName = &"jump"
## Нарисовать нажатой
var pressed: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var radius: float = SIZE * 0.46
	var offset: Vector2 = DIRECTIONS[action] * radius * 0.46
	TouchStick.draw_stick(self, Vector2.ONE * SIZE * 0.5, radius, offset, pressed)
