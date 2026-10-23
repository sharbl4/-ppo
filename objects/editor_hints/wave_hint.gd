@tool
extends EditorHint

# Ворона: прямоугольник полёта ±patrol_distance × ±wave_amplitude и волна внутри


func draw_hint() -> void:
	var distance: float = parent_value("patrol_distance", 0.0)
	var amplitude: float = parent_value("wave_amplitude", 0.0)
	var wave_speed: float = parent_value("wave_speed", 3.0)
	var speed: float = maxf(parent_value("speed", 60.0), 1.0)
	draw_rect(Rect2(-distance, -amplitude, distance * 2.0, amplitude * 2.0), color, false, 1.0)
	# Волна: по x летим со скоростью speed, по y — синус с частотой wave_speed
	var points: PackedVector2Array = []
	var x: float = -distance
	while x <= distance:
		points.append(Vector2(x, sin(x / speed * wave_speed) * amplitude))
		x += 4.0
	if points.size() > 1:
		draw_polyline(points, Color(color, color.a * 0.5), 1.0)
