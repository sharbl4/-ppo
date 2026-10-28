@tool
extends EditorHint

## Ворона: прямоугольник полёта ±patrol_distance × ±wave_amplitude и волна внутри


## Рисует в редакторе волну полёта вороны
func draw_hint() -> void:
	var distance: float = parent_value("patrol_distance", 0.0)
	var amplitude: float = parent_value("wave_amplitude", 0.0)
	var wave_length: float = maxf(parent_value("wave_length", 128.0), 1.0)
	draw_rect(Rect2(-distance, -amplitude, distance * 2.0, amplitude * 2.0), color, false, 1.0)
	# Волна: одна волна вверх-вниз на каждые wave_length пикселей полёта
	var points: PackedVector2Array = []
	var x: float = -distance
	while x <= distance:
		points.append(Vector2(x, sin(x / wave_length * TAU) * amplitude))
		x += 4.0
	if points.size() > 1:
		draw_polyline(points, Color(color, color.a * 0.5), 1.0)
