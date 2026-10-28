class_name SafeAreaMargin
extends MarginContainer

## Контейнер содержимого экрана внутри безопасной области: свой прямоугольник (offsets)
## сдвигает от заданного в сцене на отступы выреза (SafeArea) и пересчитывает при
## повороте и изменении окна. Отступы темы (margin_*) не трогает — их ставит экран.
## Фон (MenuBackground и т. п.) сюда не класть: он остаётся во весь экран.

# Offsets из сцены: слева, сверху, справа, снизу
var _base_offsets: Vector4


func _ready() -> void:
	_base_offsets = Vector4(offset_left, offset_top, offset_right, offset_bottom)
	SafeArea.watch(self, _apply_safe_area)


func _apply_safe_area() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	offset_left = _base_offsets.x + insets.x
	offset_top = _base_offsets.y + insets.y
	offset_right = _base_offsets.z - insets.z
	offset_bottom = _base_offsets.w - insets.w
