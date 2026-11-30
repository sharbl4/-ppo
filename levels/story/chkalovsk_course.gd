extends Node2D

## Пять зимних платформенных переходов первой главы. Геометрия и рисунок имеют
## одни координаты; маршрут допускает прохождение без покупок и бонусов.
signal checkpoint_reached(at: Vector2)
signal token_collected(id: String)

const ART: GDScript = preload("res://levels/story/chkalovsk_view.gd")
const PROPS = preload("res://levels/story/story_route_props.gd")
const COIN: PackedScene = preload("res://objects/pickups/token.tscn")
const PIGEON: PackedScene = preload("res://characters/enemies/pigeon/pigeon.tscn")
const SCOOTER: PackedScene = preload("res://characters/enemies/scooter/scooter.tscn")
const WIDTH: float = 1728.0
const FLOOR: float = 296.0
const ENTRY: float = 72.0
const EXIT: float = 1656.0
const STEAM = preload("res://levels/story/neftyaniki_street_trap.gd")
const AUDIO = preload("res://levels/story/chapter_audio.gd")
const EXIT_LABELS: Array[String] = ["КОСМИЧЕСКИЙ →", "ГАРАЖИ →", "ЧАСТНЫЙ СЕКТОР →", "ДВОР Б. ВАЛИ →", "КОСМОС · 73 →"]
const CHECKPOINTS: Array[float] = [864.0, 880.0, 1080.0, 928.0, 912.0]
const SCENERY_SPACING: float = 320.0
const CHIMNEY_HOUSES: Array[int] = [0, 1, 3, 4]
const AMBIENT_STEP: float = 1.0 / 18.0
const FALL_DEPTH: float = 112.0
const TITLES: Array[String] = ["Осминина · проходные дворы", "Гаражная стройка",
	"За кофейней · теплотрасса", "Частный сектор · заборы", "К остановке · ремонт дороги"]
const GOALS: Array[String] = ["Через дворы к Космическому проспекту →",
	"Через стройку к гаражным рядам →", "По трубам к синему забору →",
	"По настилам во двор бабы Вали →", "Через ремонт к автобусу № 73 →"]
# Границы открытых траншей. Над длинными провалами стоят промежуточные опоры.
const GAPS: Array = [
	[Vector2(1040, 1104)],
	[Vector2(544, 832), Vector2(1408, 1472)],
	[Vector2(384, 448), Vector2(960, 1024)],
	[Vector2(800, 864), Vector2(1360, 1424)],
	[Vector2(480, 544), Vector2(1008, 1248)],
]
enum Prop { SNOW, BIN, RECYCLING, BENCH, CANOPY, TIRES, TRESTLE, GARAGE, PIPE, LOGS, SHED, BARRIER, VAN, EARTH, DETOUR }

# Размеры предметов задают видимый край прыжка. Для пологого снега коллизия следует профилю.
const BLOCKS: Array = [
	[[Rect2(188,274,108,22), Prop.SNOW], [Rect2(416,267,64,29), Prop.BIN],
	 [Rect2(480,238,96,58), Prop.BIN], [Rect2(672,269,48,27), Prop.BENCH],
	 [Rect2(778,282,64,14), Prop.SNOW], [Rect2(1220,270,92,26), Prop.SNOW],
	 [Rect2(1312,238,96,58), Prop.RECYCLING]],
	[[Rect2(208,264,64,32), Prop.TIRES], [Rect2(608,264,64,12), Prop.TRESTLE],
	 [Rect2(736,232,64,12), Prop.TRESTLE], [Rect2(950,272,90,24), Prop.SNOW],
	 [Rect2(1040,237,64,59), Prop.TIRES], [Rect2(1104,203,96,93), Prop.GARAGE]],
	[[Rect2(190,274,94,22), Prop.SNOW], [Rect2(592,264,64,32), Prop.PIPE],
	 [Rect2(656,232,96,64), Prop.PIPE], [Rect2(1136,264,64,32), Prop.PIPE],
	 [Rect2(1200,232,96,64), Prop.PIPE], [Rect2(1392,264,64,32), Prop.BIN]],
	[[Rect2(216,274,96,22), Prop.SNOW], [Rect2(432,264,48,32), Prop.LOGS],
	 [Rect2(480,232,48,64), Prop.LOGS], [Rect2(528,200,80,96), Prop.SHED],
	 [Rect2(952,272,88,24), Prop.SNOW], [Rect2(1040,237,64,59), Prop.LOGS],
	 [Rect2(1104,205,96,91), Prop.SHED], [Rect2(1480,275,94,21), Prop.SNOW]],
	[[Rect2(194,270,94,26), Prop.SNOW], [Rect2(608,264,48,32), Prop.BARRIER],
	 [Rect2(656,232,96,64), Prop.VAN], [Rect2(1056,264,64,12), Prop.EARTH],
	 [Rect2(1184,232,64,12), Prop.EARTH], [Rect2(1340,274,100,22), Prop.SNOW],
	 [Rect2(1440,236,64,60), Prop.BIN]],
]
const UPPER: Array = [
	[[Rect2(587,208,84,12), Prop.CANOPY], [Rect2(698,177,92,12), Prop.CANOPY],
	 [Rect2(835,205,86,12), Prop.CANOPY]],
	[[Rect2(288,232,80,12), Prop.TRESTLE], [Rect2(400,200,80,12), Prop.TRESTLE]],
	[[Rect2(1296,200,80,12), Prop.PIPE], [Rect2(1408,168,80,12), Prop.PIPE]],
	[[Rect2(608,168,64,12), Prop.CANOPY], [Rect2(752,200,96,12), Prop.CANOPY]],
	[[Rect2(768,200,64,12), Prop.CANOPY], [Rect2(880,168,80,12), Prop.DETOUR]],
]
const ENEMIES: Array = [
	[Vector2(936,286)],
	[Vector2(467,286), Vector2(1300,286)],
	[Vector2(1576,286)],
	[Vector2(362,286), Vector2(1284,286)],
	[Vector2(1552,286)],
]
const BACKDROP_TOP: int = -25
const BACKDROP_BOTTOM: int = 375
const BACKDROP_PATH: String = "res://assets/sprites/performance/passage-%d.png"

var route: int = 0
var baking: bool = false
var backdrop_texture: Texture2D
var hero: Player
var collected: Dictionary = {}
var checkpoint_active: bool = false
var _smoke_layer: Node2D
var _ambient_clock: float = 0.0
var _smoke_phase: float = 0.0


func _ready() -> void:
	if baking:
		return
	name = "PlatformCourse"
	z_index = -1
	var left: float = 0.0
	for gap: Vector2 in GAPS[route]:
		_add_body(Rect2(left, FLOOR, gap.x - left, 180))
		left = gap.y
	_add_body(Rect2(left, FLOOR, WIDTH - left, 180))
	for entry: Array in BLOCKS[route]:
		_add_prop(entry[0], entry[1])
	for index: int in UPPER[route].size():
		var surface: Rect2 = UPPER[route][index][0]
		_add_body(surface, true)
		_add_coin("roof_%d" % index, Vector2(surface.get_center().x, surface.position.y - 18.0))
	# Нижние жетоны отмечают начало подъёма и ещё одну опору после него.
	var blocks: Array = BLOCKS[route]
	for index: int in [0, 1, blocks.size() - 2]:
		var surface: Rect2 = blocks[index][0]
		_add_coin("prop_%d" % index, Vector2(surface.get_center().x, surface.position.y - 18.0))
	for index: int in ENEMIES[route].size():
		var motorized: bool = route in [2, 4] or (route == 3 and index == 1)
		var enemy: Area2D = (SCOOTER if motorized else PIGEON).instantiate()
		enemy.position = ENEMIES[route][index]
		enemy.set("speed_ratio", 0.26 if index == 0 else 0.4)
		if not motorized:
			enemy.set("patrol_distance", 20.0)
			enemy.set("speed_spread", 0.0)
		add_child(enemy)
		# Начальная позиция известна игроку; патруль не появляется случайно у края ямы.
		if not motorized:
			enemy.position.x = ENEMIES[route][index].x
			enemy.set("direction", 1.0)
			enemy.get_node("Body").scale.x = 1.0
	# Самокат ограничен своим участком тротуара, далеко от точки восстановления.
	if route >= 2:
		var at: Vector2 = ENEMIES[route][-1]
		_add_body(Rect2(at.x - 64, FLOOR - 16, 8, 16))
		_add_body(Rect2(at.x + 64, FLOOR - 16, 8, 16))
	if route == 2:
		var vent: STEAM = STEAM.new()
		vent.name = "SteamVent"
		vent.hero = hero
		vent.kind = STEAM.Kind.STEAM
		vent.warning_sound = AUDIO.clip(&"doors")
		vent.position = Vector2(882, FLOOR)
		add_child(vent)
		vent.z_as_relative = false
	if route == 3:
		_smoke_layer = Node2D.new()
		_smoke_layer.draw.connect(_draw_chimneys)
		add_child(_smoke_layer)
	Settings.graphics_changed.connect(_apply_graphics)
	_apply_graphics()
	queue_redraw()


func _add_prop(bounds: Rect2, kind: Prop) -> void:
	if kind != Prop.SNOW and kind != Prop.EARTH:
		_add_body(bounds)
		return
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_mask = 0
	var collider: CollisionPolygon2D = CollisionPolygon2D.new()
	collider.polygon = PROPS.snow_top(bounds) if kind == Prop.SNOW else _road_island_outline(bounds)
	body.add_child(collider)
	add_child(body)


func _add_body(bounds: Rect2, one_way: bool = false) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.position = bounds.get_center()
	body.collision_mask = 0
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = bounds.size
	var collider: CollisionShape2D = CollisionShape2D.new()
	collider.shape = shape
	collider.one_way_collision = one_way
	body.add_child(collider)
	add_child(body)


func _add_coin(id: String, at: Vector2) -> void:
	var key: String = "%d_%s" % [route, id]
	if collected.has(key):
		return
	var coin: Area2D = COIN.instantiate()
	coin.position = at
	coin.picked_up.connect(_collected.bind(key))
	add_child(coin)


func _collected(key: String) -> void:
	collected[key] = true
	token_collected.emit(key)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(hero):
		return
	if not checkpoint_active and hero.is_on_floor() and hero.position.x >= CHECKPOINTS[route]:
		checkpoint_active = true
		checkpoint_reached.emit(Vector2(CHECKPOINTS[route], FLOOR - 12.2))
		queue_redraw()
	if hero.position.y > FLOOR + FALL_DEPTH:
		hero.call("hurt")


func _draw() -> void:
	if backdrop_texture == null:
		_draw_static()
	if not baking:
		_draw_checkpoint()


func _draw_static() -> void:
	_draw_surroundings()
	for gap: Vector2 in GAPS[route]:
		var span: float = gap.y - gap.x
		draw_rect(Rect2(gap.x, FLOOR, span, 200), Color("27343c"))
		# Обрыв открыт посередине: обломки и крепления видны только по краям.
		for side: int in [1, -1]:
			var edge: float = gap.x if side == 1 else gap.y
			draw_colored_polygon(PackedVector2Array([Vector2(edge,FLOOR),
				Vector2(edge+side*6,FLOOR+8), Vector2(edge+side*13,FLOOR+32),
				Vector2(edge+side*8,FLOOR+52), Vector2(edge+side*19,FLOOR+99),
				Vector2(edge,FLOOR+139)]), Color("52606a"))
			for chip: int in range(20,130,17):
				draw_rect(Rect2(edge+side*(4+chip%13)-2,FLOOR+chip,4,3), Color("6b767d"))
		if route == 2:
			draw_line(Vector2(gap.x,FLOOR + 44), Vector2(gap.y,FLOOR + 44), ART.SHADE, 14)
			draw_line(Vector2(gap.x,FLOOR + 40), Vector2(gap.y,FLOOR + 40), ART.ICE, 3)
		elif route == 1 or route == 4:
			for x: float in [gap.x - 18, gap.y + 12]:
				_bollard(x, FLOOR)
		else:
			for edge: float in [gap.x + 5, gap.y - 13]:
				draw_rect(Rect2(edge,FLOOR+8,8,5), ART.ICE)
	for entry: Array in BLOCKS[route] + UPPER[route]:
		_draw_surface(entry[0], entry[1])
	# Указатель стоит только у выхода и называет реальное место следующей сцены.
	_sign(EXIT - 16, EXIT_LABELS[route], ART.BLUE)
	for index: int in 2:
		if route >= 2:
			var at: Vector2 = ENEMIES[route][-1]
			_bollard(at.x + (-60 if index == 0 else 68), FLOOR)


func _draw_checkpoint() -> void:
	var flag: Color = ART.GOLD if checkpoint_active else ART.ICE
	draw_line(Vector2(CHECKPOINTS[route], FLOOR), Vector2(CHECKPOINTS[route], FLOOR - 58), ART.INK, 3)
	draw_colored_polygon(PackedVector2Array([Vector2(CHECKPOINTS[route],FLOOR - 58),
		Vector2(CHECKPOINTS[route] + 28,FLOOR - 49), Vector2(CHECKPOINTS[route],FLOOR - 39)]), flag)

func _draw_surface(surface: Rect2, kind: Prop) -> void:
	var x: float = surface.position.x
	var y: float = surface.position.y
	var w: float = surface.size.x
	var h: float = surface.size.y
	match kind:
		Prop.SNOW:
			PROPS.snowbank(self, surface)
		Prop.BIN:
			PROPS.dumpsters(self, surface, FLOOR, 2 if w > 72 else 1)
		Prop.RECYCLING:
			_draw_recycling_shelter(surface)
		Prop.BENCH:
			PROPS.bench(self, surface, FLOOR)
		Prop.CANOPY:
			_draw_canopy(surface)
		Prop.TIRES:
			PROPS.tires(self, surface)
		Prop.TRESTLE:
			_draw_trestle(surface, Color("91735c"), ART.BLUE)
		Prop.GARAGE, Prop.SHED:
			_draw_outbuilding(surface, kind == Prop.GARAGE)
		Prop.PIPE:
			# Труба на бетонном основании, верхняя кромка покрыта инеем.
			if h > 20:
				draw_rect(Rect2(x+5,y+11,w-10,h-11), ART.GLASS)
				draw_rect(Rect2(x+12,y+20,w-24,h-20), Color("71848a"))
			draw_rect(Rect2(x,y,w,minf(h,20)), Color("5b858d"))
			draw_rect(Rect2(x,y+2,w,3), ART.ICE)
			draw_rect(Rect2(x,y+9,w,3), ART.GLASS)
			for flange: float in [x+8, x+w-12]:
				draw_rect(Rect2(flange,y,4,minf(h,21)), Color("99725d"))
				draw_rect(Rect2(flange+1,y+3,2,2), ART.SNOW)
		Prop.LOGS:
			draw_rect(surface, Color("6b5044"))
			draw_rect(Rect2(x+3,y+4,w-6,h-4), Color("91705b"))
			for row: int in range(10, int(h), 11):
				for log: int in range(7 + (row % 2) * 4, int(w) - 4, 11):
					var end: Vector2 = Vector2(x + log, y + row)
					draw_circle(end, 4, Color("ad8b70"))
					draw_circle(end + Vector2.ONE, 1.4, Color("745947"))
			draw_rect(Rect2(x,y,w,4), ART.SNOW)
		Prop.BARRIER:
			draw_rect(surface, Color("6c7c81"))
			draw_rect(Rect2(x+4,y+5,w-8,h-10), ART.WALL)
			draw_rect(Rect2(x,y,w,3), ART.ICE)
			for stripe: int in range(7, int(w)-12, 18):
				draw_line(Vector2(x+stripe,y+19), Vector2(x+stripe+9,y+7), ART.GOLD, 4)
		Prop.VAN:
			PROPS.van(self, surface, FLOOR, Color("8d7658"))
		Prop.EARTH:
			_draw_road_island(surface)
		Prop.DETOUR:
			_draw_detour(surface)


func _draw_outbuilding(surface: Rect2, metal: bool) -> void:
	var foot: float = surface.end.y
	var x: float = surface.position.x
	var y: float = surface.position.y
	var w: float = surface.size.x
	var paint: Color = Color("5b7379") if metal else Color("7e6555")
	draw_rect(surface, paint.darkened(0.27))
	draw_rect(Rect2(x+7,y+9,w-14,foot-y-9), paint)
	for slat: int in range(10,int(w)-8,8):
		draw_rect(Rect2(x+slat,y+12,1,foot-y-12), paint.darkened(0.23))
	draw_rect(Rect2(x+w*0.5-2,y+10,4,foot-y-10), paint.darkened(0.33))
	draw_rect(Rect2(x+w*0.5+4,y+40,7,3), ART.INK)
	draw_rect(Rect2(x,y,w,6), ART.SNOW)
	draw_rect(Rect2(x,y+6,w,3), ART.GLASS)
	if metal:
		draw_rect(Rect2(x+12,y+18,23,10), ART.WALL)
		draw_string(ART.FONT,Vector2(x+16,y+26),"17",HORIZONTAL_ALIGNMENT_LEFT,-1,7,ART.INK)
	else:
		draw_rect(Rect2(x+11,y+22,17,20), ART.ICE)
		draw_rect(Rect2(x+13,y+25,13,14), ART.GLASS)


func _draw_recycling_shelter(surface: Rect2) -> void:
	var x: float = surface.position.x
	var y: float = surface.position.y
	var w: float = surface.size.x
	draw_rect(Rect2(x+3,y+6,w-6,FLOOR-y-6), Color("596b6d"))
	for slat: int in range(9,int(w)-5,9):
		draw_rect(Rect2(x+slat,y+8,1,FLOOR-y-8), Color("758083"))
	PROPS.dumpsters(self, Rect2(x + 9, FLOOR - 30, w - 18, 30), FLOOR, 2)
	for post: float in [x+3,x+w-7]:
		draw_rect(Rect2(post,y+6,4,FLOOR-y-6), ART.GLASS)
	draw_rect(Rect2(x,y,w,8), ART.GLASS)
	draw_rect(Rect2(x,y,w,3), ART.SNOW)


func _draw_detour(surface: Rect2) -> void:
	var x: float = surface.position.x
	var y: float = surface.position.y
	var w: float = surface.size.x
	for post: float in [x+8,x+w-8]:
		draw_rect(Rect2(post-3,y+13,6,FLOOR-y-13), Color("687c85"))
		draw_rect(Rect2(post-7,FLOOR-6,14,6), ART.GLASS)
	draw_rect(Rect2(x,y,w,22), Color("a68752"))
	draw_rect(Rect2(x+3,y+3,w-6,16), Color("dfc17c"))
	draw_rect(Rect2(x,y,w,2), ART.SNOW)
	draw_string(ART.FONT,Vector2(x+8,y+15),"ОБЪЕЗД",HORIZONTAL_ALIGNMENT_LEFT,-1,9,ART.INK)
	var arrow: Vector2 = Vector2(x+w-20,y+11)
	draw_line(arrow+Vector2(-7,0),arrow+Vector2(6,0),ART.INK,2)
	draw_polyline(PackedVector2Array([arrow+Vector2(2,-4),arrow+Vector2(6,0),
		arrow+Vector2(2,4)]),ART.INK,2)


func _road_island_outline(surface: Rect2) -> PackedVector2Array:
	var x: float = surface.position.x
	var y: float = surface.position.y
	var w: float = surface.size.x
	var depth: float = FLOOR + FALL_DEPTH + 16.0
	return PackedVector2Array([Vector2(x,y), Vector2(x+w,y), Vector2(x+w-7,y+29),
		Vector2(x+w+3,depth), Vector2(x-9,depth), Vector2(x+8,y+27)])


func _draw_road_island(surface: Rect2) -> void:
	var x: float = surface.position.x
	var y: float = surface.position.y
	var w: float = surface.size.x
	draw_colored_polygon(_road_island_outline(surface), Color("665b54"))
	draw_rect(Rect2(x,y,w,9), Color("56656d"))
	draw_rect(Rect2(x,y,w,2), ART.ICE)
	for chip: int in range(9,int(w)-9,14):
		draw_rect(Rect2(x+chip,y+13+chip%15,5,3), Color("89796b"))
	draw_rect(Rect2(x+w*0.31,y+4,w*0.32,2), ART.GOLD.darkened(0.15))


func _draw_trestle(surface: Rect2, deck: Color, paint: Color) -> void:
	var x: float = surface.position.x
	var y: float = surface.position.y
	var w: float = surface.size.x
	var foot: float = FLOOR - 3
	if surface.end.y <= FLOOR and surface.end.y > FLOOR - 80 and surface.size.y > 12:
		foot = surface.end.y
	for gap: Vector2 in GAPS[route]:
		if gap.x < surface.get_center().x and surface.get_center().x < gap.y:
			foot = FLOOR + 104.0
			break
	var left: Vector2 = Vector2(x+5,y+8)
	var right: Vector2 = Vector2(x+w-5,y+8)
	draw_line(left, Vector2(left.x,foot), ART.GLASS, 5)
	draw_line(right, Vector2(right.x,foot), ART.GLASS, 5)
	draw_line(left, Vector2(right.x,foot), deck.darkened(0.3), 3)
	draw_line(right, Vector2(left.x,foot), deck.darkened(0.3), 3)
	draw_rect(Rect2(x,y,w,10), deck)
	draw_rect(Rect2(x,y,w,2), ART.SNOW)
	draw_rect(Rect2(x,y+7,w,3), paint)
	for bolt: int in range(6,int(w)-2,14):
		draw_rect(Rect2(x+bolt,y+4,2,2), ART.INK)


func _draw_canopy(surface: Rect2) -> void:
	var x: float = surface.position.x
	var y: float = surface.position.y
	var w: float = surface.size.x
	draw_line(Vector2(x+7,y+8), Vector2(x+7,FLOOR), ART.GLASS, 3)
	draw_line(Vector2(x+w-7,y+8), Vector2(x+w-7,FLOOR), ART.GLASS, 3)
	draw_rect(surface, ART.BLUE.darkened(0.16))
	for rib: int in range(5,int(w)-2,9):
		draw_line(Vector2(x+rib,y+3), Vector2(x+rib-3,y+10), ART.GLASS, 2)
	draw_rect(Rect2(x,y,w,3), ART.SNOW)



func _apply_graphics() -> void:
	backdrop_texture = null
	if not Settings.background_animations and Settings.decorative_effects == 0:
		var path: String = BACKDROP_PATH % route
		if ResourceLoader.exists(path, "Texture2D"):
			backdrop_texture = load(path)
	queue_redraw()
	_apply_smoke_settings()


func _apply_smoke_settings() -> void:
	if _smoke_layer == null:
		set_process(false)
		return
	_smoke_layer.visible = Settings.decorative_effects > 0
	set_process(_smoke_layer.visible and Settings.background_animations)
	if not Settings.background_animations:
		_smoke_phase = 0.0
		_smoke_layer.queue_redraw()


func _process(delta: float) -> void:
	_ambient_clock += delta
	var phase: float = ART.ambient_time(floorf(_ambient_clock / AMBIENT_STEP) * AMBIENT_STEP)
	if phase != _smoke_phase:
		_smoke_phase = phase
		_smoke_layer.queue_redraw()


func _draw_chimneys() -> void:
	for index: int in CHIMNEY_HOUSES:
		var mouth: Vector2 = Vector2(index * SCENERY_SPACING + 172.0, _house_roof(index) - 69.0)
		ART.draw_stack_smoke(_smoke_layer, mouth, _smoke_phase, 0.90)


func _house_roof(index: int) -> float:
	return 151.0 + (index % 3) * 9.0


func _draw_surroundings() -> void:
	if route == 0 or route == 4:
		_draw_apartment_row()
		_draw_overhead_line()
		return
	for index: int in 6:
		var x: float = index * SCENERY_SPACING + 16.0
		if route == 1:
			# Гаражи и строительные леса продолжают район за кинотеатром.
			draw_rect(Rect2(x,143,286,120),ART.WALL)
			draw_rect(Rect2(x - 6,138,298,7),ART.SNOW)
			for door: int in 2:
				var frame: Rect2 = Rect2(x + 10 + door * 142,169,124,94)
				var steel: Color = [Color("3e5d67"), Color("58666f"), Color("786863")][(index + door) % 3]
				draw_rect(frame,steel)
				draw_rect(Rect2(frame.position + Vector2(8,9),Vector2(17,7)),ART.WALL)
				draw_rect(Rect2(frame.get_center() + Vector2(5,6),Vector2(7,3)),ART.GOLD)
				for stripe: int in 9:
					draw_line(frame.position + Vector2(stripe * 14,0),frame.position + Vector2(stripe * 14,94),ART.SHADE,1)
				draw_rect(Rect2(frame.get_center().x - 1,173,2,84),ART.INK)
		elif route == 2:
			draw_rect(Rect2(x,156,290,104),ART.WALL.darkened(0.2))
			draw_rect(Rect2(x,153,290,5),ART.SNOW)
			for pipe: int in 2:
				draw_line(Vector2(x,204 + pipe * 22),Vector2(x + 320,204 + pipe * 22),ART.SHADE,12)
				draw_line(Vector2(x,201 + pipe * 22),Vector2(x + 320,201 + pipe * 22),ART.ICE,2)
			draw_line(Vector2(x + 48,193),Vector2(x + 48,250),ART.INK,3)
		else:
			# Дома разной высоты, свет только в отдельных окнах.
			var roof: float = _house_roof(index)
			var house: Color = [Color("876c59"), Color("687f7e"), Color("776961")][index % 3]
			draw_rect(Rect2(x+149,roof-67,14,40), house.darkened(0.22))
			draw_rect(Rect2(x+146,roof-69,20,4), ART.ICE)
			draw_rect(Rect2(x+28,roof,190,246-roof), house)
			for slat: int in range(int(roof)+7,247,8):
				draw_rect(Rect2(x+29,slat,188,1), house.darkened(0.15))
			draw_colored_polygon(PackedVector2Array([Vector2(x+13,roof+2),
				Vector2(x+126,roof-55),Vector2(x+235,roof+2)]),house.darkened(0.3))
			draw_line(Vector2(x+13,roof),Vector2(x+126,roof-55),ART.SNOW,6)
			draw_line(Vector2(x+126,roof-55),Vector2(x+235,roof),ART.SNOW,6)
			for pane: int in 2:
				var sill: Vector2 = Vector2(x+77+pane*64,roof+21)
				draw_rect(Rect2(sill, Vector2(36,38)), ART.ICE)
				var light: Color = Color("b5a27f") if (index+pane)%3 == 0 else ART.GLASS
				draw_rect(Rect2(sill+Vector2(4,4),Vector2(28,29)),light)
				draw_rect(Rect2(sill+Vector2(17,4),Vector2(2,29)),ART.WALL)
				draw_rect(Rect2(sill+Vector2(4,17),Vector2(28,2)),ART.WALL)
			draw_rect(Rect2(x,244,320,34),ART.BLUE)
			for plank: int in 20:
				draw_line(Vector2(x + plank * 16,244),Vector2(x + plank * 16,278),ART.GLASS,1)
	_draw_overhead_line()


func _draw_apartment_row() -> void:
	# Длинные пятиэтажки Осминина. Масштаб единый по обеим осям.
	for index: int in 5:
		var facade: Texture2D = ART.BLOCK if index % 2 == 0 else ART.LONG_BLOCK
		var size: Vector2 = facade.get_size() * [0.76, 0.66, 0.77, 0.65, 0.76][index]
		var x: float = [-86.0, 277.0, 739.0, 1117.0, 1573.0][index]
		var base: float = [252.0, 245.0, 250.0, 245.0, 254.0][index]
		draw_texture_rect(facade, Rect2(Vector2(x, base - size.y), size), false, Color(0.89, 0.92, 0.94))


func _draw_overhead_line() -> void:
	const FIRST_POLE: float = -14.0
	const WIRE_Y: float = 124.0
	const SPANS: int = 7
	const STEPS: int = 12
	# Все пролёты входят в одну ломаную, а её края выходят за границы камеры.
	var wire := PackedVector2Array()
	for span: int in range(-1, SPANS):
		var left: float = FIRST_POLE + span * SCENERY_SPACING
		for step: int in STEPS:
			var u: float = float(step) / STEPS
			wire.append(Vector2(left + u * SCENERY_SPACING, WIRE_Y + roundf(32.0 * u * (1.0 - u))))
	wire.append(Vector2(FIRST_POLE + SPANS * SCENERY_SPACING, WIRE_Y))
	draw_polyline(wire, ART.INK, 1)
	for index: int in SPANS:
		var x: float = FIRST_POLE + index * SCENERY_SPACING
		var lamp: bool = index % 2 == 1
		var top: float = 118.0 if lamp else WIRE_Y - 4.0
		var metal: Color = ART.GLASS if lamp else Color("6c7d83")
		draw_rect(Rect2(x - 2, top, 4, 270 - top), metal)
		draw_rect(Rect2(x - 3, WIRE_Y - 2, 6, 4), ART.GLASS)
		if lamp:
			draw_rect(Rect2(x, 118, 28, 3), ART.GLASS)
			draw_rect(Rect2(x + 21, 120, 10, 4), ART.GOLD)


func _draw_courtyard_details() -> void:
	# Детская площадка стоит за тротуаром, её стойки видны между домами.
	var rail: Color = Color("668d90")
	var wood: Color = Color("a47c76")
	var ground: float = FLOOR - 13.0
	for x: float in [327.0, 385.0]:
		draw_line(Vector2(x,ground-41), Vector2(x-9,ground), rail, 3)
		draw_line(Vector2(x,ground-41), Vector2(x+9,ground), rail, 3)
	draw_line(Vector2(323,ground-42), Vector2(389,ground-42), rail, 3)
	for chain: float in [344.0, 365.0]:
		draw_line(Vector2(chain,ground-41), Vector2(chain,ground-13), ART.SHADE)
	draw_rect(Rect2(341,ground-13,28,3), wood)
	draw_line(Vector2(1121,ground-1), Vector2(1198,ground-1), wood, 3)
	draw_line(Vector2(1126,ground+5), Vector2(1193,ground+5), rail, 2)
	for spot: int in [1128,1190]:
		draw_rect(Rect2(spot,ground-2,3,9), rail)
		draw_rect(Rect2(spot+2,ground-4,26 if spot == 1128 else 8,2), ART.SNOW)


func _bollard(x: float, y: float) -> void:
	draw_rect(Rect2(x - 3,y - 20,6,20), ART.RED)
	draw_rect(Rect2(x - 3,y - 15,6,5), ART.SNOW)


func _sign(x: float, text: String, color: Color) -> void:
	draw_line(Vector2(x,FLOOR), Vector2(x,FLOOR - 72), ART.INK, 3)
	var width: float = ART.FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x + 16
	draw_rect(Rect2(x - width * 0.5,FLOOR - 88,width,22), color)
	draw_string(ART.FONT,Vector2(x - width * 0.5 + 8,FLOOR - 73),text,
		HORIZONTAL_ALIGNMENT_LEFT,-1,10,ART.SNOW)
