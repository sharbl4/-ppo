class_name TouchStick
extends Control

## Закрепляет стик за одним пальцем. Вверх — прыжок, вниз — приседание.

const STICK_ATLAS_PATH: String = "res://assets/ui/touch-stick.png"
const STICK_TILE: Vector2 = Vector2(256, 256)
const CENTER: Vector2 = Vector2.ONE * UiTokens.TOUCH_HEIGHT / 2.0
const TRAVEL: float = UiTokens.TOUCH_STICK_TRAVEL
const DEAD_ZONE: float = UiTokens.TOUCH_STICK_DEAD_ZONE
const LEFT: StringName = &"move_left"
const RIGHT: StringName = &"move_right"
const JUMP: StringName = &"touch_jump"
const CROUCH: StringName = &"crouch"
const VERTICAL_PRESS: float = 12.0
const VERTICAL_RELEASE: float = 7.0

var _finger: int = -1
var _offset: Vector2 = Vector2.ZERO
var _action: StringName = &""
var _vertical_action: StringName = &""

@onready var _stick_atlas: Texture2D = load(STICK_ATLAS_PATH) if OS.has_feature("aurora_armv7") else null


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
	# Диагональ даёт полный разбег, иначе прыжок со стика был бы короче клавиатурного.
	var horizontal: float = minf(absf(offset.x), TRAVEL)
	var strength: float = clampf((horizontal - DEAD_ZONE) / (TRAVEL * 0.70 - DEAD_ZONE), 0.0, 1.0)
	var direction: StringName = &""
	if strength > 0.0:
		direction = LEFT if _offset.x < 0.0 else RIGHT
	if direction != _action:
		if not _action.is_empty():
			Input.action_release(_action)
		_action = direction
	if not _action.is_empty():
		Input.action_press(_action, strength)
	var vertical: StringName = JUMP if offset.y < 0.0 else CROUCH
	var threshold: float = VERTICAL_RELEASE if vertical == _vertical_action else VERTICAL_PRESS
	# Удержание не срывается из-за дрожания около порога. Почти боковой жест — бег.
	var slope: float = 0.36 if vertical == _vertical_action else 0.52
	if absf(_offset.y) < threshold or absf(offset.y) < horizontal * slope:
		vertical = &""
	if vertical != _vertical_action:
		if not _vertical_action.is_empty():
			Input.action_release(_vertical_action)
		_vertical_action = vertical
		if not _vertical_action.is_empty():
			Input.action_press(_vertical_action)
	queue_redraw()


## Отпустить захваченный палец при смене экрана, паузе или перестановке кнопок.
func reset() -> void:
	_finger = -1
	_update_stick(Vector2.ZERO)


func vertical_axis() -> float:
	return signf(_offset.y) * clampf((absf(_offset.y) - DEAD_ZONE) / (TRAVEL - DEAD_ZONE), 0.0, 1.0)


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
	draw_plate(canvas, center, radius)
	draw_knob(canvas, center + offset, radius, active)


static func draw_plate(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	canvas.draw_circle(center, radius, UiTokens.OVERLAY, true, -1.0, true)
	canvas.draw_arc(center, radius - 1.5, 0.0, TAU, 48, UiTokens.BORDER, 1.5, true)
	canvas.draw_arc(center, radius * 0.77, 0.0, TAU, 40, UiTokens.BLUE_DARK, 1.0, true)
	for direction: float in [-1.0, 1.0]:
		for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			var tip: Vector2 = center + axis * direction * radius * 0.82
			var tail: Vector2 = tip - axis * direction * radius * 0.14
			var wing: Vector2 = axis.orthogonal() * radius * 0.11
			canvas.draw_polyline(PackedVector2Array([tail - wing, tip, tail + wing]),
				UiTokens.SURFACE, maxf(radius * 0.045, 1.0), true)


static func draw_knob(canvas: CanvasItem, knob: Vector2, radius: float, active: bool) -> void:
	canvas.draw_circle(knob + Vector2(0, 2), radius * 0.40, UiTokens.INK, true, -1.0, true)
	canvas.draw_circle(knob, radius * 0.40, UiTokens.BLUE_LIGHT if active else UiTokens.SURFACE,
		true, -1.0, true)
	canvas.draw_arc(knob, radius * 0.29, 0.0, TAU, 24, UiTokens.IRTYSH_BLUE, 1.0, true)


func _draw() -> void:
	if _stick_atlas == null:
		draw_stick(self, CENTER, CENTER.x - 2.0, _offset, _finger != -1)
		return
	var size := Vector2.ONE * UiTokens.TOUCH_HEIGHT
	if _finger == -1:
		draw_texture_rect_region(_stick_atlas, Rect2(Vector2.ZERO, size),
			Rect2(Vector2(STICK_TILE.x, 0), STICK_TILE))
	else:
		draw_texture_rect_region(_stick_atlas, Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, STICK_TILE))
		draw_texture_rect_region(_stick_atlas, Rect2(_offset, size),
			Rect2(Vector2(STICK_TILE.x * 2.0, 0), STICK_TILE))
