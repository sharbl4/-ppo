@tool
extends EditorHint

## Транспорт: путь до offset и «призрак» коллизии в конечной точке


## Рисует в редакторе путь транспорта
func draw_hint() -> void:
	var offset: Vector2 = parent_value("offset", Vector2.ZERO)
	var shape_node: Node = get_parent().get_node_or_null("CollisionShape2D")
	var rect: Rect2 = Rect2(-24, 0, 48, 20)
	if shape_node != null and shape_node.shape is RectangleShape2D:
		var size: Vector2 = shape_node.shape.size
		rect = Rect2(shape_node.position - size / 2.0, size)
	if offset == Vector2.ZERO:
		return
	draw_dashed(Vector2.ZERO, offset)
	draw_rect(Rect2(rect.position + offset, rect.size), color, false, 1.0)
