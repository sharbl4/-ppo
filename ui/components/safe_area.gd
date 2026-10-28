class_name SafeArea
extends RefCounted

## Безопасная область дисплея, переведённая из координат окна в логические координаты viewport.


## Отступы слева, сверху, справа и снизу в viewport px; API платформы недоступен — нули
static func viewport_insets(viewport: Viewport) -> Vector4:
	if viewport == null or DisplayServer.get_name() == "headless":
		return Vector4.ZERO
	var window_size: Vector2i = DisplayServer.window_get_size()
	if window_size.x <= 0 or window_size.y <= 0:
		return Vector4.ZERO
	var window_rect: Rect2i = Rect2i(DisplayServer.window_get_position(), window_size)
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	return insets_for_rect(safe_rect, window_rect, viewport.get_visible_rect().size)


## Рассчитать безопасные отступы; вынесено отдельно для тестирования вырезов без устройства
static func insets_for_rect(safe_rect: Rect2i, window_rect: Rect2i,
		logical_size: Vector2) -> Vector4:
	if window_rect.size.x <= 0 or window_rect.size.y <= 0 \
			or logical_size.x <= 0.0 or logical_size.y <= 0.0:
		return Vector4.ZERO
	var left: int = maxi(window_rect.position.x, safe_rect.position.x)
	var top: int = maxi(window_rect.position.y, safe_rect.position.y)
	var right: int = mini(window_rect.end.x, safe_rect.end.x)
	var bottom: int = mini(window_rect.end.y, safe_rect.end.y)
	if right <= left or bottom <= top:
		return Vector4.ZERO
	var scale_x: float = logical_size.x / float(window_rect.size.x)
	var scale_y: float = logical_size.y / float(window_rect.size.y)
	return Vector4(
			(left - window_rect.position.x) * scale_x,
			(top - window_rect.position.y) * scale_y,
			(window_rect.end.x - right) * scale_x,
			(window_rect.end.y - bottom) * scale_y)
