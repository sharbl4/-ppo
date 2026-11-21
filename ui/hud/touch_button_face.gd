class_name TouchButtonFace
extends Node2D

## Рисует кнопку прыжка поверх TouchScreenButton и повторяет её в подсказках.
const SIZE: float = UiTokens.TOUCH_JUMP_SIZE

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
	var radius: float = side * 0.46
	if action == &"move_left" or action == &"move_right":
		var direction: float = -1.0 if action == &"move_left" else 1.0
		TouchStick.draw_stick(canvas, center, radius, Vector2(direction * radius * 0.5, 0), is_pressed)
		return
	var face: Color = UiTokens.PRIMARY if is_pressed else UiTokens.BLUE_DARK
	canvas.draw_circle(center + Vector2(0, side * 0.035), radius, UiTokens.INK, true, -1.0, true)
	canvas.draw_circle(center, radius, face, true, -1.0, true)
	canvas.draw_arc(center, radius - side * 0.045, 0.0, TAU, 40, UiTokens.BLUE_LIGHT,
		maxf(1.0, side * 0.028), true)
	var width: float = maxf(1.0, side * 0.065)
	var tip: Vector2 = center - Vector2(0, side * 0.16)
	var foot: Vector2 = center + Vector2(0, side * 0.18)
	canvas.draw_line(tip, foot, UiTokens.WHITE, width, true)
	canvas.draw_polyline(PackedVector2Array([
		center - Vector2(side * 0.15, side * 0.015), tip,
		center + Vector2(side * 0.15, -side * 0.015)]), UiTokens.WHITE, width, true)


func _set_pressed(down: bool) -> void:
	pressed = down
	modulate.a = 1.0 if down else UiTokens.TOUCH_IDLE_ALPHA
	queue_redraw()
	if UiMotion.reduced():
		if _tween != null:
			_tween.kill()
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
