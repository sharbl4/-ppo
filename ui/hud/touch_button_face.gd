class_name TouchButtonFace
extends Node2D

## Рисует A, B и отдельную кнопку прыжка на HUD.
const SIZE: float = UiTokens.TOUCH_ACTION_SIZE
const ICONS: Dictionary[StringName, Texture2D] = {
	&"action_a": preload("res://assets/ui/icons/action-a.svg"),
	&"action_b": preload("res://assets/ui/icons/action-b.svg"),
	&"jump": preload("res://assets/ui/icons/touch-jump.svg"),
}

var _button: TouchScreenButton
var _tween: Tween


func _ready() -> void:
	_button = get_parent() as TouchScreenButton
	_button.self_modulate.a = 0.0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	modulate.a = UiTokens.TOUCH_IDLE_ALPHA
	_button.pressed.connect(_set_pressed.bind(true))
	_button.released.connect(_set_pressed.bind(false))


func _set_pressed(down: bool) -> void:
	modulate.a = 1.0 if down else UiTokens.TOUCH_IDLE_ALPHA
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
	var icon: Texture2D = ICONS[_button.action]
	var icon_size: Vector2 = Vector2.ONE * SIZE * (0.89 if _button.action == &"jump" else 1.0)
	draw_texture_rect(icon, Rect2(-icon_size * 0.5, icon_size), false)
