class_name TouchButtonFace
extends Node2D

## Рисует A/B на HUD и стик в подсказках.
const SIZE: float = UiTokens.TOUCH_ACTION_SIZE

## Нажата сейчас
var pressed: bool = false

var _button: TouchScreenButton
var _tween: Tween


func _ready() -> void:
	_button = get_parent() as TouchScreenButton
	_button.self_modulate.a = 0.0
	modulate.a = UiTokens.TOUCH_IDLE_ALPHA
	_button.pressed.connect(_set_pressed.bind(true))
	_button.released.connect(_set_pressed.bind(false))


## Нарисовать кнопку action на canvas: центр center, сторона side
static func draw_face(canvas: CanvasItem, center: Vector2, side: float, action: StringName,
		is_pressed: bool) -> void:
	var radius: float = side * 0.46
	var direction: Vector2 = Vector2.ZERO
	match action:
		&"move_left": direction = Vector2.LEFT
		&"move_right": direction = Vector2.RIGHT
		&"jump": direction = Vector2.UP
		&"crouch": direction = Vector2.DOWN
	if direction != Vector2.ZERO:
		TouchStick.draw_stick(canvas, center, radius, direction * radius * 0.46, is_pressed)
		return
	var face: Color = UiTokens.PRIMARY if is_pressed else UiTokens.BLUE_DARK
	canvas.draw_circle(center + Vector2(0, side * 0.035), radius, UiTokens.INK, true, -1.0, true)
	canvas.draw_circle(center, radius, face, true, -1.0, true)
	canvas.draw_arc(center, radius - side * 0.045, 0.0, TAU, 40, UiTokens.BLUE_LIGHT,
		maxf(1.0, side * 0.028), true)
	var letter: String = "A" if action == &"action_a" else "B"
	var font: Font = ThemeDB.fallback_font
	var font_size: int = roundi(side * 0.52)
	var width: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	canvas.draw_string(font, center + Vector2(-width * 0.5, side * 0.18), letter,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiTokens.WHITE)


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
