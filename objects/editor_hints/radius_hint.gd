@tool
extends EditorHint

## Сорока: круг, в котором она замечает героя и пикирует на него


## Рисует в редакторе круг, в котором сорока замечает героя
func draw_hint() -> void:
	var radius: float = parent_value("detect_radius", 0.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, color, 1.0)
