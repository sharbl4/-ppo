extends ScrollContainer

# Observe the press before a button inside the list consumes it. A tap still
# reaches that button; a drag cancels the pending click at the usual threshold.
var _pressed := false
var _dragging := false
var _origin := Vector2.ZERO
var _start_scroll := Vector2.ZERO


func _ready() -> void:
	scroll_deadzone = UiTokens.DRAG_THRESHOLD
	visibility_changed.connect(_reset_if_hidden)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = _can_start(event.position, event.device == InputEvent.DEVICE_ID_EMULATION)
			_origin = get_global_transform_with_canvas().affine_inverse() * event.position
			_start_scroll = Vector2(scroll_horizontal, scroll_vertical)
		else:
			_finish()
	elif event is InputEventMouseMotion and _pressed:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var shift: Vector2 = point - _origin
		if not _dragging and shift.length() >= UiTokens.DRAG_THRESHOLD:
			_dragging = true
			propagate_notification(NOTIFICATION_SCROLL_BEGIN)
			scroll_started.emit()
		if _dragging:
			get_viewport().set_input_as_handled()
			if horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				scroll_horizontal = roundi(_start_scroll.x - shift.x)
			if vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				scroll_vertical = roundi(_start_scroll.y - shift.y)


func _can_start(point: Vector2, from_touch: bool) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * point
	if not Rect2(Vector2.ZERO, size).has_point(local):
		return false
	var horizontal := get_h_scroll_bar()
	var vertical := get_v_scroll_bar()
	if horizontal.max_value <= horizontal.page and vertical.max_value <= vertical.page:
		return false
	if from_touch:
		# The emulated press can arrive before Godot updates the hovered control.
		var overlay := Overlay.top(get_tree())
		if overlay != null and not overlay.is_ancestor_of(self):
			return false
		for control: Control in [horizontal, vertical]:
			if _contains(control, point):
				return false
		for child: Control in find_children("*", "Control", true, false):
			if (child is ScrollContainer or child is Range or child is LineEdit or child is TextEdit) \
					and _contains(child, point):
				return false
		return true
	var hovered := get_viewport().gui_get_hovered_control()
	while hovered != null and hovered != self:
		if hovered is ScrollContainer or hovered is Range or hovered is LineEdit or hovered is TextEdit:
			return false
		hovered = hovered.get_parent_control()
	return hovered == self


func _contains(control: Control, point: Vector2) -> bool:
	return control.is_visible_in_tree() and Rect2(Vector2.ZERO, control.size).has_point(
			control.get_global_transform_with_canvas().affine_inverse() * point)


func _finish() -> void:
	_pressed = false
	if _dragging:
		_dragging = false
		propagate_notification(NOTIFICATION_SCROLL_END)
		scroll_ended.emit()


func _reset_if_hidden() -> void:
	if not is_visible_in_tree():
		_finish()

