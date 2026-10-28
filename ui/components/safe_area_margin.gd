extends MarginContainer

## Safe-area обёртка: прибавляет системные отступы к исходным offset контейнера.
## Растянутые фоновые слои не оборачивать — они остаются полноэкранными.

var _base_offsets: Vector4


func _ready() -> void:
	_base_offsets = Vector4(offset_left, offset_top, offset_right, offset_bottom)
	var viewport: Viewport = get_viewport()
	if not viewport.size_changed.is_connected(_apply_safe_area):
		viewport.size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	offset_left = _base_offsets.x + insets.x
	offset_top = _base_offsets.y + insets.y
	offset_right = _base_offsets.z - insets.z
	offset_bottom = _base_offsets.w - insets.w
