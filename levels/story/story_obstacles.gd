extends Node2D

## Низкие препятствия на основном маршруте. Один узел отвечает за рисунок и коллизии.
enum Kind { SNOW, STREET, CASE, MAINTENANCE }

const STATION_LUGGAGE: Array = [Kind.CASE, 105, 171, 237, 365]

const PROPS = preload("res://levels/story/story_route_props.gd")
const OUTLINE := Color("293139")

var kind: Kind
var bounds: Array[Rect2] = []


static func add_to(parent: Node2D, layout: Array, floor_at: Callable) -> void:
	if layout.is_empty():
		return
	var row: Node2D = new()
	row.name = "RouteObstacles"
	row.kind = layout[0]
	for index: int in range(1, layout.size()):
		var x: float = layout[index]
		var width: float = 23.0 + float(index % 3) * 6.0
		var height: float = 14.0 + float(index % 3) * 4.0
		var baseline: float = maxf(floor_at.call(x), floor_at.call(x + width))
		row._add_obstacle(Rect2(x, baseline - height, width, height + 1.0))
	parent.add_child(row)


func _add_obstacle(rect: Rect2) -> void:
	bounds.append(rect)
	var body := StaticBody2D.new()
	body.add_to_group(&"story_route_obstacle")
	body.collision_mask = 0
	body.position = rect.get_center()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collider.shape = shape
	body.add_child(collider)
	add_child(body)


func _draw() -> void:
	for index: int in bounds.size():
		var rect: Rect2 = bounds[index]
		match kind:
			Kind.SNOW:
				if index % 2 == 0 and rect.size.y >= 19.0:
					PROPS.dumpsters(self, rect, rect.end.y)
				else:
					_crate(rect, Color("718c99"), Color("e5ebed"))
			Kind.STREET:
				_crate(rect, Color("9c603c"), Color("f4ba61"))
			Kind.CASE:
				var tint := Color("6b4a49") if index % 2 == 0 else Color("4f6474")
				_crate(rect, tint, tint.lightened(0.35))
				draw_rect(Rect2(rect.get_center().x - 4, rect.position.y - 3, 8, 4), OUTLINE, false)
			Kind.MAINTENANCE:
				match index % 3:
					0:
						_crate(rect, Color("546879"), Color("c5a054"))
					1:
						var lid := Rect2(rect.position, Vector2(rect.size.x, 4.0))
						draw_rect(rect, Color("66746f"))
						draw_rect(lid, Color("a4b3a6"))
						draw_rect(Rect2(rect.get_center().x - 5, rect.position.y + 6, 10, 4), OUTLINE)
					2:
						_crate(rect, Color("836a54"), Color("c2a78c"))


func _crate(rect: Rect2, tint: Color, edge: Color) -> void:
	draw_rect(rect, OUTLINE)
	draw_rect(rect.grow(-1), tint)
	draw_rect(Rect2(rect.position + Vector2(1, 1), Vector2(rect.size.x - 2, 3)), edge)
	for offset: float in [6.0, rect.size.x - 8.0]:
		draw_rect(Rect2(rect.position + Vector2(offset, 4), Vector2(2, rect.size.y - 7)), tint.darkened(0.27))
