@tool
extends EditorHint

## Зона подсказки: прямоугольник вправо и вверх от точки и текст подсказки сверху

const FONT_SIZE: int = 8


## Рисует в редакторе зону подсказки и её текст
func draw_hint() -> void:
	var size: Vector2 = parent_value("size", Vector2.ZERO)
	var rect: Rect2 = Rect2(Vector2(0.0, -size.y), size)
	draw_rect(rect, Color(color, 0.12), true)
	draw_rect(rect, color, false, 1.0)
	# Скрипт зоны в редакторе не работает — текст берём из полей и таблицы
	var text: String = parent_value("text", "")
	if text == "":
		text = HintZone.PRESETS.get(parent_value("preset", 0), [""])[0]
	# Длинный текст переносим по ширине зоны
	draw_multiline_string(ThemeDB.fallback_font, Vector2(2.0, -size.y + FONT_SIZE + 2.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 4.0, FONT_SIZE, -1, color)
