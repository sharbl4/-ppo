class_name TouchStick
extends Control

## Закрепляет стик за одним пальцем и передаёт горизонтальное усилие в InputMap.

const CENTER: Vector2 = Vector2.ONE * UiTokens.TOUCH_HEIGHT / 2.0
const TRAVEL: float = UiTokens.TOUCH_STICK_TRAVEL
const DEAD_ZONE: float = UiTokens.TOUCH_STICK_DEAD_ZONE
const LEFT: StringName = &"move_left"
const RIGHT: StringName = &"move_right"

var _finger: int = -1
var _offset: Vector2 = Vector2.ZERO
var _action: StringName = &""


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.index == _finger and (not event.pressed or event.canceled):
			reset()
		elif _finger == -1 and event.pressed and not event.canceled:
			var offset: Vector2 = _local_offset(event.position)
			if offset.length() > CENTER.x:
				return
			_finger = event.index
			_update_stick(offset)
		else:
			return
	elif event is InputEventScreenDrag and event.index == _finger:
		_update_stick(_local_offset(event.position))
	else:
		return
	get_viewport().set_input_as_handled()


func _local_offset(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * point - CENTER


func _update_stick(offset: Vector2) -> void:
	_offset = offset.limit_length(TRAVEL)
	var strength: float = clampf((absf(_offset.x) - DEAD_ZONE) / (TRAVEL - DEAD_ZONE), 0.0, 1.0)
	var direction: StringName = &""
	if strength > 0.0:
		direction = LEFT if _offset.x < 0.0 else RIGHT
	if direction != _action:
		if not _action.is_empty():
			Input.action_release(_action)
		_action = direction
	if not _action.is_empty():
		Input.action_press(_action, strength)
	queue_redraw()


## Отпустить захваченный палец при смене экрана, паузе или перестановке кнопок.
func reset() -> void:
	_finger = -1
	_update_stick(Vector2.ZERO)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			reset()
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				reset()


func _exit_tree() -> void:
	reset()


## Общий рисунок стика на HUD и в обучающих подсказках.
static func draw_stick(canvas: CanvasItem, center: Vector2, radius: float,
		offset: Vector2, active: bool) -> void:
	canvas.draw_circle(center, radius, UiTokens.OVERLAY, true, -1.0, true)
	canvas.draw_arc(center, radius - 1.5, 0.0, TAU, 48, UiTokens.BORDER, 1.5, true)
	canvas.draw_arc(center, radius * 0.77, 0.0, TAU, 40, UiTokens.BLUE_DARK, 1.0, true)
	for direction: float in [-1.0, 1.0]:
		var tip: Vector2 = center + Vector2(direction * radius * 0.82, 0)
		var inset: Vector2 = Vector2(-direction * radius * 0.12, radius * 0.10)
		canvas.draw_polyline(PackedVector2Array([tip + Vector2(inset.x, -inset.y), tip,
			tip + inset]), UiTokens.SURFACE, maxf(radius * 0.045, 1.0), true)
	var knob: Vector2 = center + offset
	canvas.draw_circle(knob + Vector2(0, 2), radius * 0.40, UiTokens.INK, true, -1.0, true)
	canvas.draw_circle(knob, radius * 0.40, UiTokens.BLUE_LIGHT if active else UiTokens.SURFACE,
		true, -1.0, true)
	canvas.draw_arc(knob, radius * 0.29, 0.0, TAU, 24, UiTokens.IRTYSH_BLUE, 1.0, true)


func _draw() -> void:
	draw_stick(self, CENTER, CENTER.x - 2.0, _offset, _finger != -1)
