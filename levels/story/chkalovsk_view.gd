extends Node2D

const F: int = 296
const SNOW: Color = Color("e8edf0")
const PALE: Color = Color("f4f4ec")
const ICE: Color = Color("bacbd6")
const BLUE: Color = Color("397b9b")
const SHADE: Color = Color("8296a5")
const INK: Color = Color("252a30")
const GLASS: Color = Color("355460")
const WALL: Color = Color("9ba9af")
const GOLD: Color = Color("d3a64a")
const RED: Color = Color("b83232")
const WOOD: Color = Color("806353")
const FONT: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const BLOCK: Texture2D = preload("res://assets/sprites/chkalovsk/osminina_5.svg")
const LONG_BLOCK: Texture2D = preload("res://assets/sprites/chkalovsk/osminina_7.svg")
const ROCKET: Texture2D = preload("res://assets/sprites/chkalovsk/kosmos_3m.svg")
const CINEMA: Texture2D = preload("res://assets/sprites/chkalovsk/kosmos_cinema.svg")
const LETOV: Texture2D = preload("res://assets/sprites/chkalovsk/letov_wall.svg")
const BUS: Texture2D = preload("res://assets/sprites/chkalovsk/bus_73.svg")
const HERO: Texture2D = preload("res://assets/sprites/characters/hero/student/idle.png")
const BUS_WINDOW_PATH := "res://assets/sprites/performance/bus-window-city.png"

var chapter: Node
var chapter_two: bool = false
var street_decor_only := false
var district_decor_view := Rect2()
var district_decor_clock := 0.0
var baking_background := false
var baking_passage := false
var baking_bus_window := false
var bus73_bake := ""
static var _bus73_assets: Dictionary[String, Texture2D] = {}
var _bus73_mode := OS.get_environment("OMSK_BUS73_BACKGROUND")
static var _bus_window_city: Texture2D
var route_background: Texture2D
var route_background_path := ""
var _prepared_path := ""
var _prepared_texture: Texture2D
var _seated_skin: Texture2D
var _seated_legs: Array[Color] = []
var _palette: Array[Color] = [Color("9aabb5"), Color("a9b7be"), Color("8c9fab")]


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	Settings.graphics_changed.connect(queue_redraw)


func _prepared_background() -> Texture2D:
	if baking_background or Settings.background_animations or Settings.decorative_effects != 0:
		return null
	var scene: String = chapter.scene_file_path.get_file().get_basename()
	if scene == "chapter_03" and chapter.place == chapter.Place.FLOOR4 and chapter.exam_passed:
		return null
	var path := "res://assets/sprites/performance/%s-%02d.png" % [scene, chapter.place]
	if route_background_path == path:
		return route_background
	if _prepared_path != path:
		_prepared_path = path
		_prepared_texture = load(path) if ResourceLoader.exists(path, "Texture2D") else null
	return _prepared_texture


func _draw_prepared_background() -> bool:
	var texture := _prepared_background()
	if texture == null:
		return false
	var scene: String = chapter.scene_file_path.get_file().get_basename()
	var top: int = {"chapter_01": -25, "chapter_02": -30, "chapter_03": -30}.get(scene, 0)
	if scene == "chapter_01" and chapter.place == chapter.Place.KOSMOS:
		top = -90
	_draw_background_texture(texture, top)
	return true


func _draw_background_texture(texture: Texture2D, top: int = 0) -> void:
	draw_texture(texture, Vector2(0, top))
	var size := texture.get_size()
	var camera: Camera2D = chapter.camera
	var left := minf(0, camera.limit_left)
	var right := maxf(size.x, camera.limit_right)
	var extra_sky := maxf(0, top - camera.limit_top)
	var extra_floor := maxf(0, camera.limit_bottom - top - size.y)
	_extend_background_vertically(texture, Rect2(0, top, size.x, size.y), 0, size.x, extra_sky, extra_floor)
	# Only narrow rooms need side padding. Extend the room's clear colours
	# without dragging a column of windows and props across the empty area.
	if left < 0:
		_draw_background_margin(texture, Rect2(left, top - extra_sky, -left,
			size.y + extra_sky + extra_floor), 0)
	if right > size.x:
		_draw_background_margin(texture, Rect2(size.x, top - extra_sky, right - size.x,
			size.y + extra_sky + extra_floor), int(size.x) - 1)


func _draw_background_margin(texture: Texture2D, margin: Rect2, edge_x: int) -> void:
	var floor_y := clampf(F, margin.position.y, margin.end.y)
	draw_texture_rect_region(texture, Rect2(margin.position, Vector2(margin.size.x, floor_y - margin.position.y)),
		Rect2(edge_x, 0, 1, 1))
	draw_texture_rect_region(texture, Rect2(margin.position.x, floor_y, margin.size.x, margin.end.y - floor_y),
		Rect2(edge_x, int(texture.get_height()) - 1, 1, 1))

func _extend_background_vertically(texture: Texture2D, area: Rect2, source_x: float, source_width: float,
		extra_sky: float, extra_floor: float) -> void:
	if extra_sky > 0:
		draw_texture_rect_region(texture, Rect2(area.position.x, area.position.y - extra_sky, area.size.x, extra_sky),
			Rect2(source_x, 0, source_width, 1))
	if extra_floor > 0:
		draw_texture_rect_region(texture, Rect2(area.position.x, area.end.y, area.size.x, extra_floor),
			Rect2(source_x, area.size.y - 1, source_width, 1))


func _draw() -> void:
	if not bus73_bake.is_empty():
		_draw_bus73_bake()
		return
	if baking_bus_window:
		_window_view(0, 0, 217, 74, -16, 0.0)
		return
	if chapter_two:
		draw_bus(true, true, chapter.window_time)
		return
	var stage: int = chapter.place
	if street_decor_only:
		_draw_street_decor(stage)
		return
	var w: int = chapter.WIDTHS[stage]
	var t: float = chapter._clock
	if stage == chapter.Place.BUS:
		draw_bus(chapter.hero_turned, chapter.reflection_turned, t)
		return
	if stage == chapter.Place.ROOM:
		_room(t)
		return
	if stage == chapter.Place.CAFE:
		_coffee()
		return
	if stage == chapter.Place.PASSAGE:
		var course: Node2D = chapter._course
		if is_instance_valid(course) and course.backdrop_texture != null:
			_draw_background_texture(course.backdrop_texture, course.BACKDROP_TOP)
			return
		if baking_passage:
			_winter(w, stage, 0.0)
			_sky_flock(w, 0.0, stage, 0.0, 79.0)
			return
	var sky_time: float = ambient_time(t)
	var prepared := _draw_prepared_background()
	if not prepared:
		_winter(w, stage, sky_time)
	var baked_foreground := stage in [chapter.Place.COURT, chapter.Place.GARAGES]
	if baking_background:
		if baked_foreground:
			_sky_flock(w, sky_time, stage, 0.0, 79.0)
		match stage:
			chapter.Place.COURT: _court_background(sky_time)
			chapter.Place.GARAGES: _garages_background()
			chapter.Place.VALYA: _valya_background()
		return
	if not prepared or not baked_foreground:
		_sky_flock(w, sky_time, stage, chapter.camera.get_screen_center_position().x, 79.0)
	match stage:
		chapter.Place.COURT:
			if not prepared:
				_court_background(sky_time)
			_court_actors(t)
		chapter.Place.KOSMOS: _kosmos()
		chapter.Place.GARAGES:
			if not prepared:
				_garages_background()
			_garages_pursuer()
		chapter.Place.PRIVATE: _private(t, sky_time)
		chapter.Place.VALYA:
			if not prepared:
				_valya_background()
			_valya(t, sky_time)
		chapter.Place.STOP: _bus_stop()
		chapter.Place.LETOV: _letov(w)
		chapter.Place.DEAD_END: _dead_end()
	if not chapter._shot.is_empty():
		var shot: Vector2 = chapter.snowball_position()
		draw_circle(shot, 5, SHADE)
		draw_circle(shot - Vector2(0, 1), 4, PALE)


func _draw_street_decor(stage: int) -> void:
	var time := ambient_time(district_decor_clock)
	if stage == chapter.Place.KOSMOS:
		var width: int = chapter.WIDTHS[stage]
		var car_x := fposmod(time * 43.0 + 180.0, width + 136) - 68.0
		if car_x >= district_decor_view.position.x - 80.0 and car_x <= district_decor_view.end.x + 80.0:
			_street_car(car_x, 260, Color("667b88"), 1)
		if district_decor_view.end.x > 449.0 and district_decor_view.position.x < 718.0:
			_winter_walker(479, 688, 258, time, 0.61, Color("746354"))
	elif stage == chapter.Place.STOP:
		if district_decor_view.end.x > 144.0 and district_decor_view.position.x < 397.0:
			_winter_walker(174, 367, 272, time, 0.3, Color("5f6873"))


func box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


## Extend walls, sky and floors through the camera's extra framing area.
func band(top: float, bottom: float, color: Color) -> void:
	var left: float = chapter.camera.limit_left - 2
	var right: float = chapter.camera.limit_right + 2
	box(left, top, right - left, bottom - top, color)


func backdrop(color: Color) -> void:
	band(chapter.camera.limit_top - 2, chapter.camera.limit_bottom + 2, color)


func floor_band(top: float, bottom: float, color: Color) -> void:
	band(top, maxf(bottom, chapter.camera.limit_bottom + 2), color)


func line(points: Array[Vector2], color: Color, width: float = 1) -> void:
	draw_polyline(PackedVector2Array(points), color, width)


func polygon(points: Array[Vector2], color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func sign_text(text: String, area: Rect2, size_px: int, color: Color = SNOW) -> void:
	var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size_px).x
	var baseline: float = area.get_center().y + (FONT.get_ascent(size_px) - FONT.get_descent(size_px)) * 0.5
	var origin: Vector2 = Vector2(roundf(area.get_center().x - width * 0.5), roundf(baseline))
	draw_string(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _wayfinding(text: String, center_x: float, y: float) -> void:
	var w: float = ceilf(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9).x) + 24
	var x: float = roundf(center_x - w * 0.5)
	box(x, y, w, 18, INK)
	box(x + 1, y + 1, w - 2, 15, Color("285975"))
	box(x + 1, y + 1, w - 2, 1, Color("85aec1"))
	sign_text(text, Rect2(x + 3, y + 1, w - 20, 15), 9)
	var ax: float = x + w - 8
	box(ax - 1, y + 4, 2, 5, GOLD)
	polygon([Vector2(ax - 4, y + 8), Vector2(ax + 4, y + 8), Vector2(ax, y + 12)], GOLD)


func _branch_sign(label: String, x: float, y: float = 228) -> void:
	box(x - 2, y + 16, 4, 274 - y, Color("52636b"))
	box(x - 10, 289, 20, 3, ICE)
	_wayfinding(label, x, y)


func sprite(asset: Texture2D, x: float, bottom_y: float, factor: float = 1) -> void:
	var dimensions: Vector2 = asset.get_size() * factor
	draw_texture_rect(asset, Rect2(Vector2(x, bottom_y - dimensions.y), dimensions), false)


## Общая фаза фоновых эффектов. При уменьшении движения остаётся неподвижный кадр.
static func ambient_time(time: float) -> float:
	return time if Settings.background_animations and not UiMotion.reduced() else 0.0


func _winter_clouds(w: int, time: float, height: float = 47.0) -> void:
	var tint: Color = Color(0.88, 0.93, 0.97, 0.28)
	const SPACING: int = 315
	var count: int = ceili((w + 360.0) / SPACING)
	var span: float = float(count * SPACING)
	for index: int in count:
		var x: float = roundf(fposmod(index * SPACING + time * 6.5, span)) - 200.0
		var y: float = height + (index * 37) % 31
		polygon([Vector2(x,y+7), Vector2(x+30,y+5), Vector2(x+61,y+5),
			Vector2(x+79,y), Vector2(x+128,y+1), Vector2(x+155,y+6),
			Vector2(x+198,y+8), Vector2(x+147,y+11), Vector2(x+37,y+11)], tint)
		box(x+39, y+16, 63 + (index % 3) * 19, 2, Color(0.88, 0.93, 0.97, 0.15))


func _sky_flock(w: int, time: float, seed: int, camera_x: float, height: float = 61.0) -> void:
	var span: float = w + 290.0
	var start: float = time * 30.0 + (seed % 5) * 54.0 + 203.0
	var base: float = height + (seed % 3) * 9 + sin(time * 0.95 + seed) * 5.0
	var shade: Color = Color(0.22, 0.31, 0.35, 0.58)
	for index: int in 4:
		var x: float = fposmod(start - index * 13.0, span) - 125.0
		if absf(x - camera_x) > 800.0:
			continue
		var wing: float = roundf(sin(time * 9.0 - index * 1.4) * 2.0)
		var p: Vector2 = Vector2(roundf(x), roundf(base + [0.0, 5.0, -2.0, 9.0][index]))
		line([p + Vector2(-4, -wing), p, p + Vector2(3, -wing)], shade)


## Шлейф поднимается от устья трубы, расширяется и постепенно рассеивается.
static func draw_stack_smoke(target: CanvasItem, mouth: Vector2, time: float, size: float = 1.0) -> void:
	if not Settings.background_animations or Settings.decorative_effects == 0:
		return
	for index: int in 6:
		var age: float = fposmod(time * 0.19 + index / 6.0 + mouth.x * 0.003, 1.0)
		var drift: float = 12.0 * age + 68.0 * age * age
		var center: Vector2 = (mouth + Vector2(drift, -48.0 * age) * size).round()
		var width: float = roundf((7.0 + age * 31.0) * size)
		var height: float = maxf(3.0, roundf((4.0 + age * 9.0) * size))
		var alpha: float = sin(age * PI) * (0.42 - age * 0.15)
		var edge: Vector2 = (center - Vector2(width * 0.5, height)).round()
		var shoulder: float = maxf(1.0, roundf(width * 0.16))
		var tint: Color = Color(0.81, 0.87, 0.90, alpha)
		target.draw_rect(Rect2(edge + Vector2(0, 2), Vector2(width, height - 2)), tint)
		target.draw_rect(Rect2(edge + Vector2(shoulder, 0), Vector2(width - shoulder * 2.0, 2)), tint)
		target.draw_rect(Rect2(edge + Vector2(shoulder, height), Vector2(width - shoulder * 3.0, 2)),
			Color(0.89, 0.93, 0.95, alpha * 0.62))


func _winter(w: int, stage: int, sky_time: float) -> void:
	backdrop(Color("94afc4"))
	_winter_clouds(w, sky_time)
	band(142, 222, Color("afc4d1"))
	band(222, 262, ICE)
	var industrial_backdrop: bool = stage >= 3 and not (stage == chapter.Place.PASSAGE and chapter.course_id in [0, 4])
	for i: int in range(24):
		var x: int = i * 68
		var h: int = 31 + (i * 73) % 53
		if stage == 7:
			h = 15 + (i * 31) % 32
		box(x + 7, 218 - h, 48 + (i * 19) % 39, h, _palette[i % 3])
		box(x + 7, 218 - h, 48 + (i * 19) % 39, 2, SNOW.darkened(0.14))
		if industrial_backdrop and i % 5 == 2:
			box(x + 21, 103, 7, 112, Color("7d8d99"))
			box(x + 21, 121, 7, 9, Color("997f80"))
	band(262, 279, SNOW)
	band(279, F, Color("c1ccd0"))
	band(F, F + 6, SHADE)
	band(F + 6, maxf(F + 18, chapter.camera.limit_bottom + 2), Color("56656c"))
	band(F + 6, F + 18, Color("7a8d99"))
	for i: int in range(0, w, 22):
		var x: int = (i * 53) % w
		box(x, 277 + i % 18, 4 + i % 6, 1, Color("9aadb9"))
		box(i, 297, 16, 2, ICE)
		box(i, 320 + i % 25, 8, 1, Color("6e7c83"))


func _room(t: float) -> void:
	backdrop(Color("beb2a1"))
	band(70, 108, Color("aa9d8f"))
	band(106, 283, Color("cfc1aa"))
	for i: int in 25:
		box(i * 26, 111, 1, 172, Color("c5b5a0"))
	band(282, F, WOOD)
	band(F, maxf(F + 1, chapter.camera.limit_bottom + 2), Color("795e53"))
	for i: int in 20:
		line([Vector2(i * 38, 296), Vector2(i * 44 - 42, 395)], Color("624d47"), 1)
	box(88, 128, 138, 89, Color("797973"))
	box(93, 133, 128, 76, Color("a4bacb"))
	for wing: int in 2:
		var x: int = 97 + wing * 66
		box(x, 167, 54, 42, Color("a8a39a"))
		for story: int in 5:
			for pane: int in 5:
				box(x + 2 + pane * 10, 170 + story * 8, 6, 4, GLASS.lightened(0.15))
	box(156, 132, 4, 81, PALE)
	box(90, 161, 134, 4, PALE)
	box(82, 211, 150, 7, PALE)
	polygon([Vector2(83, 129), Vector2(107, 129), Vector2(112, 201), Vector2(88, 211)], Color("a76465"))
	polygon([Vector2(209, 128), Vector2(228, 129), Vector2(225, 211), Vector2(209, 198)], Color("a76465"))
	if chapter.pigeon_arrived:
		draw_circle(Vector2(185, 203), 9, SHADE)
		draw_circle(Vector2(191, 196), 4, GLASS)
		box(193, 196, 4, 2, GOLD)
		box(179, 205, 10, 2, GLASS)
	elif t > 0.35:
		var x: float = fposmod(t * 53, 95.0) + 106
		line([Vector2(x - 7, 151), Vector2(x, 154), Vector2(x + 6, 149)], SHADE)
	box(18, 248, 148, 44, WOOD)
	box(20, 247, 142, 7, Color("615653"))
	box(24, 255, 131, 25, BLUE.darkened(0.1))
	box(32, 252, 47, 16, PALE)
	box(24, 283, 141, 7, GLASS)
	box(237, 244, 25, 36, WOOD)
	box(232, 273, 44, 7, WOOD)
	box(234, 279, 4, 17, INK)
	box(267, 279, 4, 17, INK)
	if not chapter.backpack:
		box(242, 251, 18, 23, RED)
		box(243, 252, 5, 18, RED.darkened(0.25))
		box(247, 248, 9, 4, INK)
		box(250, 266, 9, 5, GOLD)
	box(304, 266, 97, 8, WOOD)
	box(310, 271, 4, 25, INK)
	box(394, 271, 4, 25, INK)
	box(333, 263, 26, 4, SNOW)
	box(338, 264, 7, 1, BLUE)
	box(472, 255, 45, 6, WOOD)
	if not chapter.keys_taken:
		_key(496, 251, false)
	_door(545, 183, 58, false)
	box(563, 176, 24, 4, GOLD)
	if chapter._ambience.playing:
		for i: int in 4:
			var x: float = 105 + i * 23 + fposmod(t * 14, 15)
			box(x, 192 + i % 2 * 5, 12, 1, PALE)


func _tree(x: float, y: float, h: float) -> void:
	line([Vector2(x, y), Vector2(x - 1, y - h * 0.54), Vector2(x + 3, y - h)], Color("74777a"), 3)
	for i: int in 4:
		var yy: float = y - h * (0.29 + i * 0.14)
		var side: int = -1 if i % 2 == 0 else 1
		line([Vector2(x, yy), Vector2(x + side * 14, yy - 14), Vector2(x + side * (20 + i), yy - 32)], Color("7b8284"), 2)
		line([Vector2(x + side * 9, yy - 9), Vector2(x + side * 23, yy - 16)], Color("92989a"))
	box(x - 4, y - 3, 8, 3, PALE)


func _drift(x: float, y: float, w: float, h: float) -> void:
	polygon([Vector2(x, y), Vector2(x + w * 0.14, y - h * 0.52), Vector2(x + w * 0.29, y - h),
		Vector2(x + w * 0.75, y - h), Vector2(x + w, y)], SHADE)
	polygon([Vector2(x + 2, y - 4), Vector2(x + w * 0.24, y - h * 0.86), Vector2(x + w * 0.38, y - h),
		Vector2(x + w * 0.75, y - h), Vector2(x + w - 4, y - 3)], PALE)


func _court_background(sky_time: float) -> void:
	sprite(BLOCK, 22, 277, 1.04)
	sprite(LONG_BLOCK, 500, 274, 0.74)
	_tree(161, 278, 121)
	_tree(424, 281, 109)
	_tree(922, 280, 116)
	_winter_walker(112, 302, 279, sky_time, 0.12, Color("6e666f"))
	_winter_walker(526, 642, 279, sky_time, 0.40, Color("546369"))
	_car()
	_drift(464, F, 74, 18)
	_drift(627, F, 135, 30)
	line([Vector2(640, 278), Vector2(667, 248), Vector2(709, 248), Vector2(758, 293)], BLUE, 4)
	line([Vector2(677, 250), Vector2(677, 276)], SHADE, 3)


func _court_actors(t: float) -> void:
	var q: float = chapter.penguin_cycle(t)
	if q < 2.15:
		var sliding: float = smoothstep(0.0, 2.15, q)
		_penguin(689 + sliding * 67, 265 + sliding * 29, 1, t, 1)
		_penguin(773, 295, 0, 0, -1)
	elif q < 2.7:
		var collect: float = smoothstep(2.15, 2.7, q)
		_penguin(756 - collect * 5, 295, 0, t, -1)
		_penguin(773 - collect * 13, 295, 0, t, -1)
		box(747 + collect * 15, 293, 17, 2, WOOD)
	else:
		var climb: float = clampf((q - 2.7) / 3.4, 0, 1)
		var walk_home: float = smoothstep(2.7, 6.6, q)
		_penguin(751 + walk_home * 22, 295, 0, t, 1)
		_penguin(760 - climb * 71, 295 - climb * 30, 2, t, -1)
	_person(803, F, WOOD, GOLD, 0, 0)
	line([Vector2(816, 271), Vector2(826, 294)], WOOD, 3)
	box(822, 290, 12, 6, WALL)


func _car() -> void:
	draw_set_transform(chapter.COURTYARD_CAR_ORIGIN)
	draw_colored_polygon(chapter.COURTYARD_CAR_HULL, BLUE)
	polygon([Vector2(23, -27), Vector2(29, -33), Vector2(55, -33), Vector2(64, -26)], GLASS)
	polygon([Vector2(22, -32), Vector2(27, -38), Vector2(55, -38), Vector2(64, -31),
		Vector2(54, -35), Vector2(28, -35)], SNOW)
	draw_circle(Vector2(19, -9), 9, INK)
	draw_circle(Vector2(66, -9), 9, INK)
	draw_circle(Vector2(19, -9), 4, SHADE)
	draw_circle(Vector2(66, -9), 4, SHADE)
	box(79, -21, 5, 3, GOLD)
	draw_set_transform(Vector2.ZERO)


func _penguin(x: float, y: float, mode: int, t: float, facing: int) -> void:
	var bob: float = 0.0 if mode == 1 else roundf(absf(sin(t * 8)))
	if mode == 1:
		line([Vector2(x - 11, y - 4), Vector2(x + 12, y)], WOOD, 3)
	elif mode == 2:
		line([Vector2(x + 6, y - 8), Vector2(x + 13, y - 2)], WOOD, 1)
		box(x + 11, y - 1, 15, 2, WOOD)
	draw_circle(Vector2(x, y - 10 - bob), 7, INK)
	draw_circle(Vector2(x + facing * 2, y - 7 - bob), 4, SNOW)
	draw_circle(Vector2(x + facing * 3, y - 16 - bob), 5, INK)
	box(x + facing * 7 - 2, y - 17 - bob, 4, 2, GOLD)
	box(x + facing * 4, y - 18 - bob, 1, 1, SNOW)
	box(x - 6 + roundf(sin(t * 8)) * (0 if mode == 1 else 3), y - 3, 6, 2, GOLD)


func _kosmos() -> void:
	var left: int = chapter.camera.limit_left - 2
	var right: int = chapter.camera.limit_right + 2
	band(268, 282, GLASS.lightened(0.12))
	band(282, 285, SHADE)
	band(285, F, Color("c1ccd0"))
	band(F, F + 6, SHADE)
	band(F + 6, F + 18, Color("7a8d99"))
	band(F + 18, chapter.camera.limit_bottom + 2, Color("56656c"))
	for x: int in range(floori(left / 39.0) * 39 + 4, right, 39):
		box(x, 273, 18, 1, SNOW)
	for x: int in range(floori(left / 22.0) * 22, right, 22):
		box(x, 297, 16, 2, ICE)
		box(x + 9, 287 + posmod(x, 8), 4 + posmod(x, 5), 1, Color("9aadb9"))
		box(x, 323 + posmod(x, 24), 8, 1, Color("6e7c83"))
		box(x + 3, 380 + posmod(x, 39), 7, 1, Color("62737a"))
	for x: int in range(floori(left / 96.0) * 96, right, 96):
		box(x, 359, 38, 2, Color("83939a"))
		box(x, 361, 38, 1, Color("667981"))
	sprite(LONG_BLOCK, 429, 239, 0.72)
	sprite(CINEMA, 24, 265, 0.94)
	_tree(602, 268, 94)
	_tree(864, 273, 108)
	sprite(ROCKET, 269, 298)
	for i: int in 7:
		var glyph: String = "КОСМОС".substr(i, 1) if i < 6 else "3М"
		var offset: float = FONT.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x * 0.5
		draw_string(FONT, Vector2(roundf(373 - offset), 103 + i * 7), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("264763"))
	sign_text("КОСМОС", Rect2(131, 174, 112, 18), 17, Color("8fc2df"))
	box(139, 166, 3, 7, Color("53626b"))
	box(232, 166, 3, 11, Color("53626b"))
	box(132, 153, 110, 15, Color("e1dfd2"))
	sign_text("DNS", Rect2(135, 153, 27, 15), 13, Color("a8382c"))
	sign_text("ЦИФРОВАЯ И", Rect2(167, 154, 71, 6), 6, Color("a8382c"))
	sign_text("БЫТОВАЯ ТЕХНИКА", Rect2(167, 160, 71, 6), 6, Color("a8382c"))
	_branch_sign("Стена Летова", chapter.WALL_ENTRANCE)
	if chapter._busy and absf(chapter.player.position.x - 370) < 58:
		line([Vector2(371, 249), Vector2(366, 232), Vector2(373, 238)], GOLD, 2)


func _person(x: float, y: float, coat: Color, hat: Color, step: float = 0, pose: int = 0) -> void:
	var leg_y: float = y - (8 if pose == 1 else 14)
	line([Vector2(x - 4, leg_y), Vector2(x - 5 + step, y - 1)], INK, 5)
	line([Vector2(x + 4, leg_y), Vector2(x + 5 - step, y - 1)], GLASS, 5)
	box(x - 9, leg_y - 19, 18, 18, coat)
	box(x - 4, leg_y - 19, 3, 17, coat.lightened(0.2))
	box(x - 6, leg_y - 27, 12, 9, Color("ce9e85"))
	box(x - 7, leg_y - 31, 14, 6, hat)
	box(x + 2, leg_y - 24, 2, 1, INK)
	line([Vector2(x - 7, leg_y - 17), Vector2(x - 12, leg_y - 10)], coat, 4)
	line([Vector2(x + 7, leg_y - 17), Vector2(x + 12, leg_y - 8)], coat, 4)


func _winter_walker(left: float, right: float, base: float, t: float, offset: float, coat: Color) -> void:
	const SCALE: float = 0.63
	const STRIDE: float = 22.0
	const TURN: float = 8.0
	t = ambient_time(t)
	var length: float = right - left
	var distance: float = fposmod(t * 25.0 + length * offset * 2.0, length * 2.0)
	var along: float = pingpong(distance, length)
	var edge: float = minf(along, length - along)
	var turn: float = clampf(edge / TURN, 0.0, 1.0)
	# Замедление у разворота без скачка скорости при выходе на прямую.
	var eased: float = edge * turn * (2.0 - turn)
	var x: float = left + (eased if along < length * 0.5 else length - eased)
	var facing: float = 1.0 if distance < length else -1.0
	var traveled: float = x - left if facing > 0.0 else length * 2.0 - (x - left)
	var phase: float = fposmod(traveled / (STRIDE * SCALE), 1.0)
	var stride: float = smoothstep(0.0, 4.0, eased) if Settings.background_animations and not UiMotion.reduced() else 0.0
	var bob: float = roundf(absf(cos(phase * TAU)) * stride * 2.0)
	draw_set_transform(Vector2(roundf(x), base), 0.0, Vector2(SCALE * facing, SCALE))
	box(-10, -1, 21, 2, Color(0.27, 0.34, 0.36, 0.30))
	for leg: int in 2:
		var step: float = fposmod(phase + 0.5 * (1 - leg), 1.0)
		var swing: float = maxf(0.0, step * 2.0 - 1.0)
		var foot_x: float = (5.5 - STRIDE * step + STRIDE * swing) * stride + (leg * 2 - 1) * 2
		var foot_y: float = -2.0 - sin(swing * PI) * 5.0 * stride
		var trousers: Color = INK if leg == 0 else GLASS
		line([Vector2(leg * 2 - 1, -15 - bob), Vector2(foot_x * 0.55 + 2, (foot_y - 15 - bob) * 0.5),
			Vector2(foot_x, foot_y)], trousers, 5)
		box(foot_x - 2, foot_y, 7, 2, trousers.darkened(0.24))
	var arm: float = roundf(cos(phase * TAU) * 5.0 * stride)
	line([Vector2(2, -30 - bob), Vector2(arm + 3, -17 - bob)], coat.darkened(0.24), 4)
	box(-8, -34 - bob, 15, 19, coat)
	box(4, -33 - bob, 3, 17, coat.lightened(0.16))
	box(-6, -43 - bob, 12, 10, Color("ce9e85"))
	box(6, -39 - bob, 2, 3, Color("ce9e85"))
	box(3, -40 - bob, 2, 1, INK)
	box(-7, -46 - bob, 14, 6, INK)
	box(-7, -35 - bob, 14, 3, coat.lightened(0.23))
	var hand: Vector2 = Vector2(-arm - 3, -17 - bob)
	line([Vector2(-4, -31 - bob), Vector2(hand.x - 1, hand.y - 5), hand], coat.lightened(0.08), 5)
	box(hand.x - 1, hand.y, 3, 3, INK)
	box(hand.x - 3, hand.y + 3, 8, 9, Color("a49576").lerp(coat, offset))
	draw_set_transform(Vector2.ZERO)


func _street_car(x: float, base: float, coat: Color, facing: float) -> void:
	draw_set_transform(Vector2(roundf(x), base), 0.0, Vector2(facing, 1.0))
	box(-23, -1, 47, 3, Color(0.15, 0.20, 0.24, 0.27))
	polygon([Vector2(-24, -3), Vector2(-24, -11), Vector2(-15, -13), Vector2(-8, -19),
		Vector2(9, -19), Vector2(17, -12), Vector2(26, -9), Vector2(26, -3)], coat)
	polygon([Vector2(-13, -12), Vector2(-6, -17), Vector2(8, -17), Vector2(13, -12)], Color("9cb1b8"))
	box(1, -17, 1, 5, coat)
	box(-23, -9, 4, 2, Color("ac4c50"))
	box(22, -8, 4, 2, Color("efdcaf"))
	for wheel: int in [-15, 17]:
		draw_circle(Vector2(wheel, -3), 4.0, INK)
		draw_circle(Vector2(wheel, -3), 1.6, Color("9ca7a7"))
	draw_set_transform(Vector2.ZERO)


func _garage(x: float, y: float, tint: Color) -> void:
	polygon([Vector2(x, y), Vector2(x, y - 58), Vector2(x + 76, y - 65),
		Vector2(x + 99, y - 56), Vector2(x + 99, y)], SHADE)
	box(x + 4, y - 53, 77, 53, tint)
	polygon([Vector2(x, y - 56), Vector2(x + 74, y - 65), Vector2(x + 99, y - 58),
		Vector2(x + 94, y - 53), Vector2(x, y - 51)], SNOW)
	for i: int in 7:
		box(x + i * 10 + 6, y - 51, 1, 51, tint.darkened(0.25))
	box(x + 38, y - 52, 3, 52, INK)
	box(x + 37, y - 25, 7, 3, SHADE)


func _garages_background() -> void:
	sprite(LONG_BLOCK, 36, 280, 0.9)
	_tree(389, 276, 113)
	_bench(266, F)
	var colors: Array[Color] = [Color("7d565a"), Color("6f7975"), Color("617987"), Color("65565b")]
	for i: int in 8:
		_garage(406 + i * 99, 288, colors[i % 4])
	_drift(438, F, 96, 22)
	_drift(664, F, 79, 29)
	_drift(956, F, 49, 18)
	_fence(1093, 199, 94, false)
	_fence(1233, 199, 47, false)
	_branch_sign("Гаражный тупик", chapter.ALLEY_ENTRANCE)


func _garages_pursuer() -> void:
	var pos: Vector2 = chapter.vityok.position if chapter.chase or chapter._countdown_left > 0.0 else Vector2(284.0, F - 3)
	var stride: float = sin(chapter.vityok.stride * 0.10) * 5 if chapter.chase else 0
	if chapter.chase and not chapter.vityok.is_on_floor():
		stride = 3
	_person(pos.x, pos.y, Color("504b66"), INK, stride, 0 if chapter.chase else 1)


func _bench(x: float, y: float) -> void:
	box(x - 24, y - 27, 45, 12, WOOD)
	box(x - 26, y - 14, 51, 5, WOOD.darkened(0.15))
	box(x - 22, y - 9, 4, 9, INK)
	box(x + 18, y - 9, 4, 9, INK)


func _coffee() -> void:
	backdrop(Color("b9b3a2"))
	band(181, 290, Color("8e7567"))
	band(290, chapter.camera.limit_bottom + 2, Color("66524a"))
	for i: int in 23:
		box(i * 28, 184, 1, 106, Color("765f56"))
	box(32, 135, 130, 93, WOOD)
	_window_view(38, 141, 118, 80, 126, 1.0)
	box(96, 141, 3, 80, WOOD)
	box(33, 220, 128, 5, SNOW)
	box(232, 135, 222, 39, INK)
	sign_text("В ЛЮБОЕ ВРЕМЯ", Rect2(232, 135, 222, 39), 19, GOLD)
	_person(393, F - 16, GLASS, RED)
	_person(227, F, Color("504b66"), INK)
	box(286, 263, 177, 33, WOOD)
	box(278, 255, 187, 9, Color("64524b"))
	for i: int in 3:
		box(377 + i * 17, 249, 9, 6, PALE)
	if not chapter.coffee_token:
		draw_circle(Vector2(339, 251), 5, GOLD)
		sign_text("М", Rect2(334, 246, 10, 10), 7, INK)
	_door(546, 193, 59, true)
	box(529, 169, 93, 18, INK)
	sign_text("Выход во двор", Rect2(529, 169, 93, 18), 10)


func _door(x: float, y: float, w: float, cold: bool) -> void:
	box(x - 3, y - 3, w + 6, F - y + 3, INK)
	box(x, y, w, F - y, BLUE.darkened(0.28) if cold else WOOD.darkened(0.18))
	box(x + 6, y + 7, w - 12, F - y - 16, BLUE.darkened(0.14) if cold else WOOD)
	box(x + w - 12, (F + y) * 0.5, 6, 3, GOLD)


func _fence(x: float, y: float, w: float, blue: bool) -> void:
	var paint: Color = BLUE if blue else WOOD
	box(x, y, w, F - y, paint)
	for i: int in range(int(w / 7)):
		box(x + i * 7, y + i % 3, 1, F - y - i % 3, paint.darkened(0.28))
	box(x, y - 2, w, 3, SNOW)
	box(x, y + 21, w, 2, paint.lightened(0.17))


func _house(x: float, y: float, tint: Color) -> void:
	box(x + 10, y - 74, 150, 74, tint)
	polygon([Vector2(x, y - 71), Vector2(x + 55, y - 119), Vector2(x + 119, y - 119),
		Vector2(x + 169, y - 72)], INK)
	polygon([Vector2(x + 1, y - 74), Vector2(x + 54, y - 122), Vector2(x + 120, y - 122),
		Vector2(x + 169, y - 74), Vector2(x + 109, y - 75), Vector2(x + 62, y - 103)], SNOW)
	box(x + 103, y - 138, 12, 29, SHADE)
	for i: int in 3:
		var a: float = x + 29 + i * 44
		box(a, y - 51, 24, 29, SNOW)
		box(a + 3, y - 48, 18, 21, GLASS)
		box(a + 12, y - 50, 2, 25, SNOW)
		box(a + 2, y - 38, 20, 2, SNOW)


func _private(t: float, sky_time: float) -> void:
	_house(33, 275, Color("888a74"))
	draw_stack_smoke(self, Vector2(142, 137), sky_time)
	draw_stack_smoke(self, Vector2(572, 141), sky_time, 0.87)
	_house(463, 279, Color("91716c"))
	_house(716, 277, Color("a89981"))
	_fence(3, 230, 193, true)
	_fence(273, 216, 612, true)
	_fence(917, 216, 75, true)
	_person(219, F, BLUE.darkened(0.15), GOLD)
	var toss: float = fposmod(t, 4.0)
	if toss < 0.72 and not chapter.bucket_hit:
		draw_circle(Vector2(230 + toss * 74, 256 - sin(toss / 0.72 * PI) * 26), 3, SNOW)
	if toss > 0.72 and toss < 1.3 and not chapter.bucket_hit:
		for i: int in 4:
			draw_circle(Vector2(221 + i * 3, 238 + (toss - 0.7) * (18 + i * 3)), 2, SNOW)
	_target(376, 275 if not chapter.bucket_hit else 291, 12, 15, SHADE, not chapter.bucket_hit)
	_target(554, 258 if not chapter.tin_hit else 291, 8, 11, GOLD, not chapter.tin_hit)
	_snowpile(782)
	_ice_gate(898, chapter.ice_hit)


func _target(x: float, y: float, w: float, h: float, tint: Color, active: bool) -> void:
	box(x - w / 2, y - h / 2, w, h, tint.darkened(0.18))
	box(x - w / 2, y - h / 2, w, 3, tint.lightened(0.23))
	if active:
		line([Vector2(x - 4, y - h - 6), Vector2(x, y - h - 2), Vector2(x + 4, y - h - 6)], GOLD, 2)


func _snowpile(x: float) -> void:
	for i: int in 6:
		draw_circle(Vector2(x + (i % 3) * 7 - 7, F - 5 - (i / 3.0) * 4), 4, SHADE)
		draw_circle(Vector2(x + (i % 3) * 7 - 7, F - 6 - (i / 3.0) * 4), 3, PALE)


func _ice_gate(x: float, opened: bool) -> void:
	box(x - 8, 207, 6, 89, INK)
	box(x + 18, 208, 5, 88, INK)
	if opened:
		polygon([Vector2(x - 2, 214), Vector2(x + 16, 222), Vector2(x + 16, 282), Vector2(x - 2, 290)], BLUE.darkened(0.28))
	else:
		box(x - 2, 215, 20, 77, BLUE.darkened(0.22))
		box(x + 1, 243, 17, 6, ICE)
		box(x + 6, 245, 6, 8, PALE)


func _valya_background() -> void:
	_house(89, 283, Color("a18876"))
	_house(613, 278, Color("8f9b8b"))
	_fence(3, 216, 792, false)
	_fence(841, 208, 55, true)
	_tree(280, 255, 111)
	_tree(703, 255, 98)
	for i: int in 9:
		_log(368 + i % 3 * 11, 281 - floorf(i / 3.0) * 8)
	box(696, 278, 20, 18, WOOD)
	box(696, 276, 20, 4, GOLD.darkened(0.31))


func _valya(t: float, sky_time: float) -> void:
	draw_stack_smoke(self, Vector2(198, 145), sky_time, 1.13)
	_person(747 if chapter.battle < chapter.Battle.PIES else 789, F,
		Color("834e5c"), Color("bd736e"), 0)
	_ice_gate(815, chapter.boss_ice_hit)
	for x: float in chapter._logs:
		_log(x, F - 7)
	if chapter.battle == chapter.Battle.LOGS and not chapter.carrying_log and chapter.returned_logs == 0:
		_log(318, 287)
	if chapter.battle == chapter.Battle.LOGS and not chapter.carrying_log and chapter.returned_logs == 1:
		_log(511, 287)
	if chapter.carrying_log:
		_log(chapter.player.position.x + chapter.player.facing * 10, chapter.player.position.y + 2)
	if chapter.battle == chapter.Battle.AXE:
		_snowpile(576)
		line([Vector2(704, 276), Vector2(717, 245 + sin(t * 11) * 4)], GOLD.darkened(0.2), 3)
		box(700, 270, 12, 5, SHADE)
	if chapter.battle >= chapter.Battle.PIES:
		box(620, 273, 54, 6, WOOD)
		box(624, 276, 4, 20, INK)
		box(661, 276, 4, 20, INK)
		if not chapter.pie_eaten:
			box(638, 267, 16, 6, GOLD)
			line([Vector2(644, 265), Vector2(642, 260), Vector2(644, 255)], SNOW)


func _log(x: float, y: float) -> void:
	box(x - 6, y - 5, 13, 10, WOOD.darkened(0.14))
	draw_circle(Vector2(x + 6, y), 5, GOLD.darkened(0.23))
	draw_circle(Vector2(x + 6, y), 2, WOOD)


func _letov(w: int) -> void:
	sprite(LETOV, 28, 278)
	box(0, 282, w, 5, PALE)
	for i: int in range(w / 47):
		box(10 + i * 47, 278 + i % 3, 21, 3, ICE)
	# The snow path and the foreground tracks follow the front of the wall.
	box(0, 319, w, 29, Color("6f7880"))
	box(0, 319, w, 3, ICE)
	for x: int in range(0, w, 18):
		box(x, 324, 5, 20, Color("59646d"))
		box(x, 325, 3, 17, Color("8e9493"))
	box(0, 327, w, 3, Color("424c55"))
	box(0, 339, w, 3, Color("424c55"))
	box(0, 327, w, 1, Color("aebbc2"))
	box(0, 339, w, 1, Color("aebbc2"))
	box(386, 284, 16, 8, INK)
	box(389, 286, 10, 4, PALE)
	_key(515, 287, true)
	_branch_sign("К проспекту", chapter.BRANCH_EXIT, 245)
	_branch_sign("К проспекту", chapter.WALL_FAR_EXIT)


func _dead_end() -> void:
	_garage(45, 278, WOOD)
	_garage(145, 278, GLASS)
	_garage(246, 278, Color("7e5858"))
	_fence(435, 181, 116, false)
	_drift(356, F, 115, 14)
	_branch_sign("К гаражам", chapter.BRANCH_EXIT, 218)
	line([Vector2(380, 286), Vector2(390, 281)], SHADE, 2)
	line([Vector2(379, 287), Vector2(376, 288)], INK)
	line([Vector2(391, 292), Vector2(401, 290)], SHADE, 2)
	line([Vector2(391, 292), Vector2(386, 293)], INK)


func _key(x: float, y: float, broken: bool) -> void:
	draw_arc(Vector2(x - 4, y), 3, 0, TAU, 8, GOLD, 2)
	box(x, y - 1, 4 if broken else 9, 2, GOLD)
	box(x + 7, y + (2 if broken else 0), 2, 3, GOLD)


func _bus_stop() -> void:
	sprite(CINEMA, 15, 250, 0.64)
	sprite(ROCKET, 28, 256, 0.62)
	sign_text("КОСМОС", Rect2(112, 193, 87, 15), 11, Color("8fc2df"))
	box(0, 261, 900, 22, Color("63747e"))
	box(0, 280, 900, 4, ICE)
	for i: int in 22:
		box(i * 43, 269, 18, 1, SNOW)
	_tree(212, 247, 87)
	_tree(405, 238, 74)
	_fence(10, 205, 150, false)
	box(396, 202, 128, 6, SHADE)
	polygon([Vector2(395, 207), Vector2(426, 199), Vector2(533, 212), Vector2(525, 217),
		Vector2(397, 211)], SNOW)
	polygon([Vector2(401, 211), Vector2(443, 219), Vector2(443, 288), Vector2(401, 286)], WALL)
	box(443, 219, 79, 67, GLASS.darkened(0.14))
	box(452, 225, 63, 60, Color("727c7b"))
	box(520, 218, 4, 68, GLASS)
	box(406, 222, 12, 9, SNOW)
	for i: int in 9:
		box(404 + i * 4, 236 + (i * 13) % 39, 3, 2, Color("806e67"))
	_stop_sign(327, 174)
	sprite(BUS, 542, 286)
	sign_text("73", Rect2(558, 198, 23, 11), 9, GOLD)
	box(690, 281, 26, 8, SHADE)
	box(687, 288, 31, 8, ICE)


func _stop_sign(x: float, y: float) -> void:
	box(x + 56, y + 21, 4, 280 - y - 21, INK)
	box(x + 55, 280, 6, 5, ICE)
	box(x, y, 164, 25, INK)
	box(x + 1, y + 1, 162, 23, SNOW)
	box(x + 2, y + 2, 160, 21, Color("285975"))
	box(x + 25, y + 4, 1, 17, Color("85aec1"))
	# Bus pictogram beside the name, all on the same horizontal sign.
	box(x + 8, y + 6, 12, 11, SNOW)
	box(x + 10, y + 8, 8, 4, Color("285975"))
	box(x + 10, y + 14, 2, 1, Color("285975"))
	box(x + 16, y + 14, 2, 1, Color("285975"))
	box(x + 9, y + 17, 2, 2, SNOW)
	box(x + 17, y + 17, 2, 2, SNOW)
	sign_text(chapter.STOP_NAME, Rect2(x + 29, y + 2, 129, 21), 12)


# The pane clips both portions of the period at the seam.
func _bus73_window(x: float, y: float, travel: float, tint: float, use_diagnostics: bool = true) -> void:
	if use_diagnostics and _bus73_mode == "off":
		box(x, y, 140, 74, Color("a2bbc9"))
		return
	var strip := _bus73_asset("street", use_diagnostics)
	if strip == null:
		_window_view(x, y, 140, 74, travel, tint)
		return
	_draw_periodic_strip(strip, Rect2(x, y, 140, 74), travel)
	box(x, y, 140, 74, Color(0.17, 0.32, 0.39, 0.10 * tint))
	box(x + 3, y + 3, 134, 2, Color(0.85, 0.94, 0.99, 0.23))


func _draw_periodic_strip(strip: Texture2D, window: Rect2, travel: float) -> void:
	var period := float(strip.get_width())
	var source_x := fposmod(floorf(travel), period)
	var origin := window.position
	while origin.x < window.end.x:
		var width := minf(window.end.x - origin.x, period - source_x)
		var size := Vector2(width, window.size.y)
		draw_texture_rect_region(strip, Rect2(origin, size), Rect2(Vector2(source_x, 0), size))
		origin.x += width
		source_x = 0.0

func _bus73_asset(layer: String, use_diagnostics: bool = true) -> Texture2D:
	if use_diagnostics and _bus73_mode == "legacy":
		return null
	if not _bus73_assets.has(layer):
		var path := "res://assets/sprites/performance/bus73-%s.png" % layer
		_bus73_assets[layer] = load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
	return _bus73_assets[layer]


func _draw_bus73_bake() -> void:
	match bus73_bake:
		"street":
			box(0, 0, 156, 74, Color("a2bbc9"))
			box(0, 74 * 0.71, 156, 74 * 0.29, Color("beced4"))
			for i: int in 7:
				var x := i * 31 % 156 - 16
				var roof := 74.0 * (0.28 + i % 4 * 0.055)
				for shift: int in [-156, 0, 156]:
					var left := x + shift
					box(left, roof, 24, 74 * 0.82 - roof, Color("859ca6").lightened(i % 3 * 0.047))
					box(left, roof, 24, 2, SNOW)
					for row: int in 4:
						for column: int in 4:
							box(left + 4 + column * 5, roof + 5 + row * 6, 2, 3, Color("526c79"))
			box(0, 67, 156, 7, Color("d6e1e5"))
		"cabin": _bus_73_cabin(0.0, false)
		"frame":
			box(0, 0, 148, 4, INK)
			box(0, 78, 148, 4, INK)
			box(0, 4, 4, 74, INK)
			box(144, 4, 4, 74, INK)
			box(58, 2, 3, 77, GLASS)
			box(4, 5, 140, 2, Color(0.9, 0.96, 1, 0.22))
			box(123, 10, 4, 2, Color("6a6f67"))


func _window_view(x: float, y: float, w: float, h: float, travel: float, tint: float) -> void:
	if not Settings.background_animations and is_equal_approx(h, 74.0) and not baking_bus_window:
		if _bus_window_city == null and ResourceLoader.exists(BUS_WINDOW_PATH):
			_bus_window_city = load(BUS_WINDOW_PATH)
		if _bus_window_city != null:
			var period := float(_bus_window_city.get_width())
			var start := fposmod(floorf(travel), period)
			var first := minf(w, period - start)
			draw_texture_rect_region(_bus_window_city, Rect2(x, y, first, h), Rect2(start, 0, first, h))
			if first < w:
				draw_texture_rect_region(_bus_window_city, Rect2(x + first, y, w - first, h),
					Rect2(0, 0, w - first, h))
			box(x, y, w, h, Color(0.17, 0.32, 0.39, 0.10 * tint))
			box(x + 3, y + 3, w - 6, 2, Color(0.85, 0.94, 0.99, 0.23))
			return
	box(x, y, w, h, Color("a2bbc9"))
	box(x, y + h * 0.71, w, h * 0.29, Color("beced4"))
	for i: int in 7:
		var local_x: float = fposmod(i * 31.0 - travel, w + 16) - 16.0
		var visible_left: float = maxf(local_x, 0)
		var visible_right: float = minf(w, local_x + 24)
		if visible_right <= visible_left:
			continue
		var roof: float = y + h * (0.28 + i % 4 * 0.055)
		box(x + visible_left, roof, visible_right - visible_left, y + h * 0.82 - roof,
			Color("859ca6").lightened(i % 3 * 0.047))
		box(x + visible_left, roof, visible_right - visible_left, 2, SNOW)
		for row: int in 4:
			for column: int in 4:
				var pane: float = local_x + 4 + column * 5
				if pane >= 0 and pane + 2 < w:
					box(x + pane, roof + 5 + row * 6, 2, 3, Color("526c79"))
	box(x, y + h - 7, w, 7, Color("d6e1e5"))
	box(x, y, w, h, Color(0.17, 0.32, 0.39, 0.10 * tint))
	if not baking_bus_window:
		box(x + 3, y + 3, w - 6, 2, Color(0.85, 0.94, 0.99, 0.23))


func _paz_shell() -> void:
	backdrop(Color("aaa99e"))
	band(79, 111, Color("d9d7ca"))
	band(109, 222, Color("c5c2b1"))
	band(222, 275, Color("99988c"))
	band(272, chapter.camera.limit_bottom + 2, Color("4f5354"))
	band(272, 275, Color("777c76"))
	band(299, 301, Color("666e6d"))
	for x: int in range(7, 635, 13):
		box(x, 277, 1, 14, Color("545a5b"))
		box(x, 306, 1, 58, Color("545a5b"))
	for x: int in [60, 247, 435]:
		box(x, 89, 102, 10, Color("b9b7a9"))
		box(x + 4, 92, 63, 4, Color("eeeadb"))
		box(x + 73, 92, 19, 2, Color("999d94"))
	box(124, 104, 414, 3, Color("a47e38"))
	box(124, 103, 414, 1, Color("e4bd62"))
	for x: int in [148, 223, 347, 420, 514]:
		line([Vector2(x, 106), Vector2(x + 2, 119), Vector2(x + 10, 119),
			Vector2(x + 12, 106)], Color("bd954b"), 2)
	box(13, 124, 35, 124, Color("a7aaa0"))
	box(16, 130, 25, 44, Color("3a4850"))
	box(18, 132, 21, 40, Color("859ca1"))
	box(19, 197, 23, 14, Color("874a3f"))
	sign_text("АПТЕЧКА", Rect2(19, 197, 23, 14), 4)
	box(23, 215, 12, 46, GLASS)
	box(26, 219, 6, 27, Color("a84239"))
	box(505, 227, 46, 23, Color("32373a"))
	for x: int in range(510, 548, 5):
		box(x, 232, 2, 12, Color("71736b"))


func _paz_rail(x: int) -> void:
	box(x - 1, 113, 4, 177, Color("a98139"))
	box(x, 114, 1, 172, Color("e5bb65"))
	box(x - 3, 112, 8, 3, Color("d3c8a8"))
	box(x - 2, 287, 6, 3, Color("737470"))


func _paz_seat(x: float, drop: float = 0.0) -> void:
	box(x - 19, 290, 37, 4, Color("404547"))
	box(x - 11, 271 + drop, 3, 21 - drop, Color("adb8b5"))
	box(x + 12, 270 + drop, 3, 22 - drop, Color("adb8b5"))
	box(x - 11, 286, 25, 2, Color("8b9490"))
	box(x - 16, 264 + drop, 34, 8, Color("614539"))
	box(x - 14, 264 + drop, 31, 3, Color("a57b63"))
	box(x + 7, 232 + drop, 12, 35, Color("674739"))
	box(x + 9, 234 + drop, 9, 30, Color("845d4c"))
	box(x + 7, 228 + drop, 13, 5, INK)


func _paz_door(open_amount: float) -> void:
	box(561, 123, 70, 148, Color("363e41"))
	box(565, 127, 62, 141, Color("708a92"))
	if open_amount > 0.0:
		box(565, 204, 62, 64, Color("b6c2c4"))
		box(565, 239, 62, 8, ICE)
		box(565, 259, 62, 5, Color("687d82"))
	var panel: float = roundf(30.0 - 24.0 * open_amount)
	for x: float in [565.0, 627.0 - panel]:
		box(x, 127, panel, 141, Color("878b7f"))
		box(x + 2, 135, panel - 4, 66, Color("425758"))
		if panel > 6:
			box(x + 3, 137, panel - 6, 61, Color("a6bdc4"))
		box(x + panel - 2, 127, 2, 141, Color("394246"))
	box(561, 267, 70, 4, Color("c3a756"))
	box(565, 271, 62, 5, Color("343d42"))
	box(568, 276, 56, 2, Color("c3a756"))
	box(555, 206, 8, 11, INK)
	box(557, 208, 4, 5, Color("6ba986") if open_amount > 0.99 else RED)
	box(567, 115, 58, 8, Color("ded7be"))
	sign_text("ВЫХОД", Rect2(567, 115, 58, 8), 5, INK)


func _seated_hero(x: float, feet: float, facing: float, stand: float = 0.0) -> void:
	var skin := _hero_idle_frame()
	if skin != _seated_skin:
		_seated_skin = skin
		var pixels := skin.get_image()
		_seated_legs = [pixels.get_pixel(13, 26), pixels.get_pixel(18, 26), pixels.get_pixel(16, 30)]
	var lift: float = smoothstep(0.0, 1.0, stand)
	var anchor: Vector2 = Vector2(roundf(x - facing * 2.0 * (1.0 - lift)), roundf(feet))
	var hip: Vector2 = anchor + Vector2(0, lerpf(-23.0, -10.0, lift))
	var knee: Vector2 = anchor + Vector2(lerpf(-10.0, facing * 2.0, lift), lerpf(-20.0, -6.0, lift))
	var ankle: Vector2 = anchor + Vector2(lerpf(-11.0, facing, lift), lerpf(-3.0, -2.0, lift))
	line([hip - Vector2(0, 1), knee + Vector2(-2, 0), ankle + Vector2(-3, 0)], _seated_legs[1], 5)
	box(ankle.x - 6, ankle.y, 6, 2, _seated_legs[2].darkened(0.16))
	line([hip - Vector2(0, 2), knee, ankle], _seated_legs[0], 5)
	box(ankle.x - 3, ankle.y, 7, 2, _seated_legs[2])
	var torso: float = lerpf(24.0, 22.0, lift)
	_hero_region(hip, facing, torso, torso + 2, 23, Color.WHITE)


func _hero_idle_frame(facing: float = 1.0) -> Texture2D:
	var frame: Texture2D = chapter.player.pose.frame_texture(&"idle", facing)
	return frame if frame != null else HERO


func _hero_region(at: Vector2, facing: float, rise: float, height: float, source_height: float, tint: Color) -> void:
	draw_set_transform(at.round(), 0.0, Vector2(facing, 1))
	draw_texture_rect_region(_hero_idle_frame(facing), Rect2(-16, -rise, 32, height), Rect2(0, 0, 32, source_height), tint)
	draw_set_transform(Vector2.ZERO)


func draw_bus(turned: bool, reflected: bool, t: float) -> void:
	var cabin: Texture2D = null if baking_background else _bus73_asset("cabin")
	if cabin != null:
		_draw_background_texture(cabin, -25)
		for x: int in [57, 227, 397]:
			_bus73_window(x + 4, 143, (t * 17 if Settings.background_animations else 0.0) + x, 1.0)
			box(x + 58, 141, 3, 76, GLASS)
	elif not _draw_prepared_background():
		_bus_73_cabin(t if Settings.background_animations else 0.0)
	if not chapter_two and not baking_background:
		_hero_region(Vector2(300, 202), -1.0 if reflected else 1.0, 32, 32, 32, Color(0.62, 0.82, 0.9, 0.52))
		_seated_hero(300, 296, -1.0 if turned else 1.0)


func _bus_73_cabin(t: float, show_street: bool = true) -> void:
	_paz_shell()
	for x: int in [57, 227, 397]:
		box(x, 139, 148, 82, INK)
		if show_street:
			_window_view(x + 4, 143, 140, 74, t * 17 + x, 1.0)
		box(x + 58, 141, 3, 76, GLASS)
	for x: int in [120, 202, 300, 392, 472]:
		_paz_seat(x, 8.0 if x == 300 else 0.0)
	for x: int in [43, 213, 383, 552]:
		_paz_rail(x)
	_paz_door(0.0)
	box(244, 110, 112, 19, Color("29373e"))
	sign_text("73 · Стрельникова", Rect2(244, 110, 112, 19), 8, GOLD)
