@tool
extends EditorHint

## Яма: настоящий размер (size), потому что форма коллизии меняется только в игре


## Рисует в редакторе настоящий размер ямы
func draw_hint() -> void:
	var size: Vector2 = parent_value("size", Vector2.ZERO)
	draw_rect(Rect2(-size / 2.0, size), Color(color, 0.25), true)
	draw_rect(Rect2(-size / 2.0, size), color, false, 1.0)
