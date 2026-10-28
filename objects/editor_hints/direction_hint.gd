@tool
extends EditorHint

## Самокат: стрелка, куда он поедет в начале (start_direction)

## Длина стрелки, пикселей
@export var length: float = 28.0


## Рисует в редакторе, куда едет объект
func draw_hint() -> void:
	var side: float = parent_value("start_direction", 1)
	var tip: Vector2 = Vector2(length * side, 0)
	draw_dashed(Vector2.ZERO, tip)
	draw_line(tip, tip + Vector2(-5 * side, -4), color, 1.0)
	draw_line(tip, tip + Vector2(-5 * side, 4), color, 1.0)
