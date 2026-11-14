class_name TouchButtonFace
extends Node2D

## Лицо сенсорной кнопки: снеговой круг с синей обводкой и графитовой стрелкой;
## нажата — круг красный, стрелка снеговая, кнопка сжимается до PRESS_SCALE и пружинит
## обратно («Меньше анимаций» — без сжатия). В покое полупрозрачна (TOUCH_IDLE_ALPHA). Ставится ребёнком TouchScreenButton:
## текстуры и зона касания кнопки остаются как были, лицо только рисует (текстуру
## кнопки прячет self_modulate). draw_face() рисует то же в значке подсказки.

## Сторона квадрата кнопки, px (как текстура кнопки)
const SIZE: float = 56.0
## Круг — такая доля половины кнопки
const DISC_SHARE: float = 0.9
## Стрелки кнопок в квадрате SIZE×SIZE
const ARROWS: Dictionary = {
	&"move_left": [Vector2(20, 28), Vector2(34, 18), Vector2(34, 38)],
	&"move_right": [Vector2(36, 28), Vector2(22, 18), Vector2(22, 38)],
	&"jump": [Vector2(28, 19), Vector2(18, 35), Vector2(38, 35)],
}

## Нажата сейчас
var pressed: bool = false

var _button: TouchScreenButton
var _tween: Tween


func _ready() -> void:
	_button = get_parent() as TouchScreenButton
	_button.self_modulate.a = 0.0
	position = Vector2.ONE * SIZE / 2.0
	modulate.a = UiTokens.TOUCH_IDLE_ALPHA
	_button.pressed.connect(_set_pressed.bind(true))
	_button.released.connect(_set_pressed.bind(false))


## Нарисовать кнопку action на canvas: центр center, сторона side
static func draw_face(canvas: CanvasItem, center: Vector2, side: float, action: StringName,
		is_pressed: bool) -> void:
	var radius: float = side / 2.0 * DISC_SHARE
	var outline: float = maxf(side / SIZE * UiTokens.OUTLINE, 1.0)
	canvas.draw_circle(center, radius, UiTokens.PRIMARY if is_pressed else UiTokens.SURFACE, true, -1.0, true)
	canvas.draw_circle(center, radius - outline / 2.0, UiTokens.PRIMARY_DARK if is_pressed else UiTokens.IRTYSH_BLUE,
			false, outline, true)
	var points: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in ARROWS[action]:
		points.append(center + (point - Vector2.ONE * SIZE / 2.0) * side / SIZE)
	canvas.draw_colored_polygon(points, UiTokens.SURFACE if is_pressed else UiTokens.INK)


func _set_pressed(down: bool) -> void:
	pressed = down
	modulate.a = 1.0 if down else UiTokens.TOUCH_IDLE_ALPHA
	queue_redraw()
	if UiMotion.reduced():
		scale = Vector2.ONE
		return
	_tween = UiMotion.restart(self, _tween)
	if down:
		UiMotion.ease_property(_tween, self, ^"scale", Vector2.ONE * UiTokens.PRESS_SCALE,
				UiTokens.DURATION_FAST, UiTokens.EASE_APPEAR)
	else:
		UiMotion.spring_property(_tween, self, ^"scale", Vector2.ONE)


func _draw() -> void:
	draw_face(self, Vector2.ZERO, SIZE, _button.action, pressed)
