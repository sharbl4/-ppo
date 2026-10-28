@tool
extends EditorHint

## Голубь: линия патруля ±patrol_distance с засечками на концах


## Рисует в редакторе, докуда ходит объект
func draw_hint() -> void:
	var distance: float = parent_value("patrol_distance", 0.0)
	draw_dashed(Vector2(-distance, 0), Vector2(distance, 0))
	draw_line(Vector2(-distance, -6), Vector2(-distance, 6), color, 1.0)
	draw_line(Vector2(distance, -6), Vector2(distance, 6), color, 1.0)
