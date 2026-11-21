extends Node2D

## Необязательный верхний маршрут над обычным тротуаром или коридором.
enum Style { PLANTERS, DELIVERY, LAB }

const COIN: PackedScene = preload("res://objects/pickups/token.tscn")
const FLOOR: float = 296.0
const DECKS: Dictionary[Style, Array] = {
	Style.PLANTERS: [Rect2(196, 274, 92, 7), Rect2(319, 248, 70, 7), Rect2(430, 215, 108, 7)],
	Style.DELIVERY: [Rect2(519, 267, 54, 7), Rect2(441, 236, 62, 7), Rect2(318, 200, 104, 7)],
	Style.LAB: [Rect2(116, 265, 82, 7), Rect2(191, 231, 33, 7), Rect2(255, 199, 73, 7)],
}

var style: Style
var collected: Dictionary[Style, bool]


func _ready() -> void:
	z_index = -1
	for deck: Rect2 in DECKS[style]:
		var body: StaticBody2D = StaticBody2D.new()
		body.collision_mask = 0
		body.position = deck.get_center()
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = deck.size
		var collider: CollisionShape2D = CollisionShape2D.new()
		collider.shape = shape
		collider.one_way_collision = true
		body.add_child(collider)
		add_child(body)
	if not collected.has(style):
		var top: Rect2 = DECKS[style][-1]
		var coin: Area2D = COIN.instantiate()
		coin.position = Vector2(top.get_center().x, top.position.y - 19)
		coin.picked_up.connect(_mark_collected)
		add_child(coin)


func _mark_collected() -> void:
	collected[style] = true


func _draw() -> void:
	var decks: Array = DECKS[style]
	match style:
		Style.PLANTERS:
			_draw_planter(decks[0], Color("7a8788"))
			_draw_planter(decks[1], Color("637e75"))
			_draw_awning(decks[2], Color("396784"), Color("879fae"))
		Style.DELIVERY:
			_draw_crate(decks[0], FLOOR)
			_draw_crate(decks[1], FLOOR)
			_draw_awning(decks[2], Color("85564b"), Color("d5ad8c"))
		Style.LAB:
			# Первые две опоры уже нарисованы в интерьере как столешницы.
			_draw_shelf(decks[2])


func _draw_planter(deck: Rect2, rim: Color) -> void:
	var x: float = deck.position.x
	var y: float = deck.position.y
	var w: float = deck.size.x
	draw_colored_polygon(PackedVector2Array([Vector2(x+3,y+4), Vector2(x+w-3,y+4),
		Vector2(x+w-11,FLOOR), Vector2(x+11,FLOOR)]), rim.darkened(0.26))
	for strip: int in range(8, int(w)-8, 10):
		draw_rect(Rect2(x+strip,y+8,3,FLOOR-y-10), rim)
	draw_rect(deck, rim)
	draw_rect(Rect2(x,y,w,3), Color("e8edf0"))
	for stem: int in range(14, int(w)-9, 18):
		draw_line(Vector2(x+stem,y), Vector2(x+stem+3,y-9), Color("799185"), 2)


func _draw_crate(deck: Rect2, base: float) -> void:
	var x: float = deck.position.x
	var y: float = deck.position.y
	var w: float = deck.size.x
	draw_rect(Rect2(x,y,w,base-y), Color("94795f"))
	draw_rect(Rect2(x+4,y+5,w-8,base-y-10), Color("ae9479"))
	draw_line(Vector2(x+5,base-5), Vector2(x+w-6,y+7), Color("77604c"), 5)
	draw_rect(Rect2(x,y,w,3), Color("d9c8aa"))
	draw_rect(Rect2(x+w-21,y+9,10,7), Color("d3be98"))


func _draw_awning(deck: Rect2, cloth: Color, trim: Color) -> void:
	var x: float = deck.position.x
	var y: float = deck.position.y
	var w: float = deck.size.x
	for post: float in [x+7, x+w-8]:
		draw_rect(Rect2(post,y+5,3,FLOOR-y-5), cloth.darkened(0.35))
		draw_line(Vector2(post,y+20), Vector2(post+(9 if post<x+w/2 else -9),y+8), trim, 2)
	draw_rect(deck, cloth)
	for stripe: int in range(2,int(w)-6,12):
		draw_rect(Rect2(x+stripe,y+1,6,6), trim)
	draw_rect(Rect2(x,y,w,2), Color("e8edf0"))


func _draw_shelf(deck: Rect2) -> void:
	draw_rect(deck, Color("8a765e"))
	draw_rect(Rect2(deck.position, Vector2(deck.size.x, 2)), Color("c2aa88"))
	for local_x: float in [6.0, deck.size.x-9]:
		var corner: Vector2 = deck.position + Vector2(local_x,deck.size.y)
		draw_colored_polygon(PackedVector2Array([corner,corner+Vector2(8,0),
			corner+Vector2(0,11)]), Color("68736d"))
