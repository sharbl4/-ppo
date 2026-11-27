extends Node2D

## Необязательный верхний маршрут над обычным тротуаром или коридором.
enum Style { PLANTERS, DELIVERY, LAB, CONTAINERS, KIOSK, LOADING, SERVICE, COURTYARD }

const COIN: PackedScene = preload("res://objects/pickups/token.tscn")
const PROPS = preload("res://levels/story/story_route_props.gd")
const FLOOR: float = 296.0
const DECKS: Dictionary[Style, Array] = {
	Style.PLANTERS: [Rect2(196, 274, 92, 7), Rect2(319, 248, 70, 7), Rect2(430, 215, 108, 7)],
	Style.DELIVERY: [Rect2(519, 267, 54, 7), Rect2(441, 236, 62, 7), Rect2(318, 200, 104, 7)],
	Style.LAB: [Rect2(116, 265, 82, 7), Rect2(191, 231, 33, 7), Rect2(255, 199, 73, 7)],
	Style.CONTAINERS: [Rect2(0, 265, 58, 7), Rect2(77, 233, 56, 7), Rect2(155, 201, 74, 7)],
	Style.KIOSK: [Rect2(170, 264, 51, 7), Rect2(91, 231, 57, 7), Rect2(0, 197, 70, 7)],
	Style.LOADING: [Rect2(174, 276, 54, 7), Rect2(116, 239, 38, 7),
		Rect2(66, 258, 36, 7), Rect2(0, 222, 52, 7)],
	Style.SERVICE: [Rect2(0, 268, 44, 7), Rect2(62, 236, 49, 7),
		Rect2(123, 204, 65, 7), Rect2(200, 232, 35, 7)],
	Style.COURTYARD: [Rect2(0, 275, 51, 7), Rect2(78, 243, 52, 7), Rect2(165, 209, 64, 7)],
}

var style: Style
var section: int
var collected: Dictionary


func _ready() -> void:
	z_index = -1
	var decks: Array = DECKS[style]
	for index: int in decks.size():
		var deck: Rect2 = decks[index]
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
		var key := "deck/%d/%d/%d/%d" % [section, style, int(position.x), index]
		_add_coin(self, Vector2(deck.get_center().x, deck.position.y - 18), collected, key)


## Each spot gives the x coordinate and the pickup's height above the local pavement.
static func add_walk_tokens(parent: Node2D, spots: Array, collected: Dictionary,
		section_id: int, floor_at: Callable) -> void:
	for spot: Vector2 in spots:
		var at := Vector2(spot.x, float(floor_at.call(spot.x)) - spot.y)
		_add_coin(parent, at, collected, "walk/%d/%d" % [section_id, int(spot.x)])


static func _add_coin(parent: Node2D, at: Vector2, collected_tokens: Dictionary, key: String) -> void:
	if collected_tokens.has(key):
		return
	var coin: Area2D = COIN.instantiate()
	coin.position = at
	coin.z_as_relative = false
	coin.z_index = 1
	# A street swap rebuilds its pickups and teleports the player in the same frame.
	coin.monitoring = false
	coin.picked_up.connect(func() -> void: collected_tokens[key] = true)
	parent.add_child(coin)
	coin.get_tree().physics_frame.connect(coin.set_deferred.bind(&"monitoring", true), CONNECT_ONE_SHOT)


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
		Style.CONTAINERS:
			PROPS.dumpsters(self, decks[0], FLOOR)
			_draw_stand(decks[1], Color("658086"))
			_draw_awning(decks[2], Color("3e6677"), Color("8eabb7"))
		Style.KIOSK:
			_draw_stand(decks[0], Color("866e58"))
			_draw_stand(decks[1], Color("667c6e"))
			_draw_awning(decks[2], Color("865e55"), Color("c69b7e"))
		Style.LOADING:
			_draw_crate(decks[0], FLOOR)
			_draw_stand(decks[1], Color("6d7a7f"))
			PROPS.dumpsters(self, decks[2], FLOOR)
			_draw_awning(decks[3], Color("815744"), Color("bf936e"))
		Style.SERVICE:
			PROPS.dumpsters(self, decks[0], FLOOR)
			PROPS.van(self, decks[1], FLOOR, Color("78888a"))
			_draw_awning(decks[2], Color("436c80"), Color("a1b7bf"))
			_draw_stand(decks[3], Color("687a76"))
		Style.COURTYARD:
			PROPS.bench(self, decks[0], FLOOR)
			_draw_planter(decks[1], Color("67796a"))
			_draw_awning(decks[2], Color("78684e"), Color("b6ad86"))


func _draw_stand(deck: Rect2, steel: Color) -> void:
	var x := deck.position.x
	var y := deck.position.y
	var w := deck.size.x
	var lower_shelf := minf(y + 26.0, FLOOR - 8.0)
	for post: float in [x + 5, x + w - 9]:
		draw_rect(Rect2(post, y + 6, 4, FLOOR - y - 6), steel.darkened(0.34))
		draw_rect(Rect2(post - 2, FLOOR - 2, 8, 2), steel.darkened(0.48))
	draw_line(Vector2(x + 7, FLOOR - 5), Vector2(x + w - 7, y + 9), steel.darkened(0.24), 2)
	draw_rect(Rect2(x + 4, lower_shelf, w - 8, 4), steel.darkened(0.2))
	draw_rect(deck, steel)
	draw_rect(Rect2(x + 1, y, w - 2, 2), Color("dadfe0"))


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
