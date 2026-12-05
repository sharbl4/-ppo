extends "res://levels/story/white_nights_lenina.gd"

const DISTANT_GATE: Texture2D = preload("res://assets/sprites/central/tara_gate.svg")
const SKY_ICE := Color("384866")
const SNOW_LIT := Color("d4e0eb")
const SNOW_SHADE := Color("9faec5")
const CLEAR_PAVING := Color("7c8598")
const STREET_INK := Color("222939")
const LAMP_GOLD := Color("ffdf9f")
const BRONZE_DARK := Color("383b41")
const BRONZE_LIGHT := Color("978d79")
const IVORY := Color("ded2c3")
const WINDOW := Color("43556d")
const SIGN := Color("f2ebdb")
const TUNNEL_COATS: Array[Color] = [Color("272838"), Color("4b303d"), Color("334551"),
	Color("302d35"), Color("4b3d50"), Color("283838"), Color("333441")]
const TUNNEL_HAIR: Array[Color] = [Color("262331"), Color("ac485f"), Color("456f77"),
	Color("b6a189"), Color("27232d"), Color("6054a0"), Color("5b3a39")]
const GUITARS: Array[Color] = [Color("b95655"), Color("dbc087"), Color("709286"), Color("876ba0")]
const TOURIST_SPRITES: Texture2D = preload("res://assets/sprites/central/lenina-tourists.png")

const UNDERPASS_CROWD_PATH := "res://assets/sprites/performance/underpass-crowd.png"
const UNDERPASS_CROWD_BOUNDS := Rect2i(96, 192, 480, 112)

var actors: bool = false
var bake_underpass_crowd := false
var _underpass_crowd: Texture2D
var street_decor := false
var bake_ride_layer := ""
var _ride_textures: Dictionary[String, Texture2D] = {}
var street_decor_view := Rect2()
var street_decor_time := 0.0


func _is_live_overlay() -> bool:
	return actors or street_decor


func _draw_native_scenery() -> bool:
	return AuroraPerformance.world_profile == "native"


func _prepared_background() -> Texture2D:
	return null if _draw_native_scenery() else super()


func _draw() -> void:
	if bake_underpass_crowd:
		_underpass_people()
		return
	if not bake_ride_layer.is_empty():
		draw_set_transform(Vector2(0, -110))
		if bake_ride_layer == "lights":
			_ride_lights(0.0, true)
		else:
			_ride_buildings(0.0, bake_ride_layer == "houses", true)
		draw_set_transform(Vector2.ZERO)
		return
	if street_decor:
		if chapter.place == chapter.Place.EAST:
			var span: float = chapter.WIDTHS[chapter.place] + 240.0
			var distance: float = ambient_time(street_decor_time) * 172.0
			var blue := fposmod(distance, span) - 120.0
			var gray := fposmod(distance + span * 0.5, span) - 120.0
			if blue + 90.0 >= street_decor_view.position.x and blue - 90.0 <= street_decor_view.end.x:
				_passing_car(blue, Color("72818a"))
			if gray + 90.0 >= street_decor_view.position.x and gray - 90.0 <= street_decor_view.end.x:
				_passing_car(gray, Color("8f6668"))
		if chapter.place not in [chapter.Place.RIDE, chapter.Place.CROSSING]:
			_snowfall(street_decor_time)
		return
	if actors:
		_moving_layer()
		return
	if _draw_prepared_background() or _draw_cached_background(chapter.place):
		return
	var width: int = chapter.WIDTHS[chapter.place]
	match chapter.place:
		chapter.Place.PORCH: _porch(width)
		chapter.Place.RIDE: _ride_cabin()
		chapter.Place.EAST: _east_side(width)
		chapter.Place.CROSSING: _underpass(width)
		chapter.Place.WEST: _west_side(width)
		chapter.Place.ASCENT: _ascent(width)
		chapter.Place.THEATRE: _theatre_corner(width)
		chapter.Place.TARA: _tara_walk(width)
		chapter.Place.GATE: _gate_plaza(width)
		chapter.Place.STATION: _station_plaza(width)


func _uses_static_background(stage: int) -> bool:
	return not _draw_native_scenery() and stage in [chapter.Place.EAST, chapter.Place.WEST, chapter.Place.CROSSING,
		chapter.Place.ASCENT, chapter.Place.GATE, chapter.Place.THEATRE, chapter.Place.TARA]


func _evening(width: int) -> void:
	backdrop(SKY_ICE)
	for y: int in range(0, 248, 4):
		band(y, y + 4, SKY_ICE.lerp(Color("ac899c"), y / 285.0))
	for x: int in range(30, width, 139):
		var y: float = 67 + x % 71
		box(x, y, 51 + x % 44, 2, Color(0.84, 0.73, 0.81, 0.21))
		box(x + 12, y - 3, 53, 2, Color(0.79, 0.66, 0.78, 0.14))
	for x: int in range(0, width, 57):
		var top: int = 171 + (x * 11) % 62
		box(x, top, 52, 251 - top, Color("56617d"))
		box(x + 5, top + 5, 38, 2, Color("778298"))


func _winter_paving(width: int, edge: int = 261) -> void:
	band(edge, 296, CLEAR_PAVING)
	band(296, 307, SNOW_SHADE)
	floor_band(307, 365, Color("7886a1"))
	for y: int in [edge + 3, edge + 11, edge + 20, 289, 299, 314, 337, 355]:
		band(y, y + 1, Color("68768b"))
		for x: int in range(-240, width + 240, 18 + (y - edge) / 4):
			box(x + (y % 3) * 8, y, 1, 4, Color(0.75, 0.81, 0.88, 0.3))
	band(294, 297, SNOW_LIT)
	for x: int in range(-120, width + 120, 31):
		var y: int = edge + posmod(x * 3, 63)
		box(x, y, 6 + posmod(x, 17), 2, SNOW_SHADE)
		box(x + 3, y - 1, 6 + posmod(x, 11), 1, SNOW_LIT)
		if x % 3 == 0:
			_snow_bank(x, edge + 1, 26 + posmod(x, 21))


func _snow_bank(x: float, y: float, width: float) -> void:
	polygon([Vector2(x - width, y), Vector2(x - width * 0.52, y - 4),
		Vector2(x - width * 0.21, y - 7), Vector2(x + width * 0.46, y - 6),
		Vector2(x + width, y), Vector2(x + width * 0.16, y + 2)], SNOW_LIT)
	line([Vector2(x - width * 0.52, y + 1), Vector2(x + width * 0.24, y + 2),
		Vector2(x + width, y)], SNOW_SHADE, 1)


func _glow_at(x: float, y: float, radius: float) -> void:
	var stride: int = [0, 2, 1][Settings.decorative_effects]
	if stride == 0:
		return
	for ring: int in range(6, 0, -stride):
		draw_circle(Vector2(x, y), radius * ring / 6.0, Color(1, 0.72, 0.42, 0.027 * (7 - ring)))


func _street_lamp(x: float, y: float, tall: float, globes: bool = false) -> void:
	var tip: float = y - tall
	box(x - 4, y - 13, 8, 13, STREET_INK)
	box(x - 1.5, tip + 6, 3, tall - 12, STREET_INK)
	box(x - 1, tip + 8, 1, tall - 19, Color("667488"))
	if globes:
		line([Vector2(x - 10, tip + 4), Vector2(x - 8, tip + 10),
			Vector2(x + 8, tip + 10), Vector2(x + 10, tip + 4)], STREET_INK, 2)
		for offset: int in [-10, 0, 10]:
			var yy: float = tip - (4 if offset == 0 else 0)
			_glow_at(x + offset, yy, 19)
			draw_circle(Vector2(x + offset, yy), 4.2, LAMP_GOLD)
			draw_circle(Vector2(x + offset - 1, yy - 1), 1.8, Color("fff2d2"))
	else:
		_glow_at(x, tip, 34)
		polygon([Vector2(x - 8, tip - 3), Vector2(x, tip - 12), Vector2(x + 8, tip - 3)], STREET_INK)
		polygon([Vector2(x - 7, tip - 3), Vector2(x + 7, tip - 3),
			Vector2(x + 4, tip + 8), Vector2(x - 4, tip + 8)], LAMP_GOLD)
		box(x - 1, tip - 3, 2, 12, Color("a88c6f"))
		box(x - 6, tip + 8, 12, 2, STREET_INK)


func _avenue_lamp(x: float, y: float, tall: float) -> void:
	var top: float = y - tall
	box(x - 4, y - 13, 8, 13, STREET_INK)
	box(x - 1.5, top + 3, 3, tall - 6, STREET_INK)
	box(x - 1.5, top + 11, 1, tall - 22, Color("67788a"))
	draw_circle(Vector2(x, top + 1), 2.7, STREET_INK)
	for side: int in [-1, 1]:
		line([Vector2(x, top + 11), Vector2(x + side * 7, top + 10),
			Vector2(x + side * 13, top + 4), Vector2(x + side * 18, top + 5)], STREET_INK, 2)
		var xx: float = x + side * 18
		_glow_at(xx, top + 9, 28)
		_ellipse(Vector2(xx, top + 9), Vector2(13, 6), LAMP_GOLD)
		_ellipse(Vector2(xx, top + 6), Vector2(13, 5), STREET_INK)


func _bare_tree(x: float, y: float, h: float, tint: Color = Color("505b6b")) -> void:
	line([Vector2(x, y), Vector2(x - 3, y - h * 0.49), Vector2(x + 2, y - h)], tint, maxf(2, h / 18))
	for i: int in 5:
		var side: int = 1 if i % 2 == 0 else -1
		var start: float = y - h * (0.35 + i * 0.115)
		var tip := Vector2(x + side * h * (0.3 - i * 0.038), start - h * 0.22)
		line([Vector2(x, start), tip, tip + Vector2(side * 6, -10)], tint, maxf(1, 2.4 - i * 0.25))
		line([Vector2(x, start - 2), tip + Vector2(-side * 8, -14)], tint)
		line([Vector2(x, start - 1), tip + Vector2(-side * 4, -1)], Color("acb5c3"))


func _snow_roof(left: float, right: float, y: float) -> void:
	box(left, y, right - left, 3, SNOW_LIT)
	for x: int in range(int(left) + 4, int(right), 14):
		box(x, y + 2, 7, 1 + x % 3, SNOW_SHADE)


func _arched_shape(x: float, y: float, w: float, h: float, rise: float, col: Color) -> void:
	var pts: Array[Vector2] = [Vector2(x, y + h)]
	for i: int in 17:
		var angle: float = PI + PI * i / 16.0
		pts.append(Vector2(x + w * (cos(angle) + 1.0) * 0.5, y + rise + sin(angle) * rise))
	pts.append(Vector2(x + w, y + h))
	polygon(pts, col)


func _heritage_window(x: float, y: float, w: float, h: float, warm: bool, rise: float = 8.0) -> void:
	_arched_shape(x - 3, y - 4, w + 6, h + 9, rise + 1, IVORY)
	_arched_shape(x, y, w, h, rise, Color("9b775f") if warm else WINDOW)
	if warm:
		box(x + 2, y + rise + 3, w - 4, h - rise - 6, Color("b99674"))
		box(x + 3, y + h * 0.64, w - 6, h * 0.23, Color("d9aa73"))
	box(x + w * 0.50, y + 4, 2, h - 4, Color("444c5a"))
	box(x, y + h * 0.43, w, 2, Color("4e5360"))
	box(x + 2, y + h * 0.70, w * 0.29, 1, Color("cbc3bd") if warm else Color("728498"))
	box(x - 5, y + h + 2, w + 10, 3, IVORY)


func _east_side(width: int) -> void:
	_evening(width)
	_lenina_eastern_blocks(width)
	_bare_tree(550, 255, 52, Color("494553"))
	_bare_tree(614, 272, 59, Color("494553"))
	_lyuba_bench(chapter.BENCH)
	_avenue_lamp(231, 277, 117)
	_avenue_lamp(734, 287, 114)
	_glass_crossing(820, 271, 115, 17)
	_iron_railing(Vector2(885, 285), Vector2(955, 276), 15, 16)
	_signboard(816, 222, "ПОДЗЕМНЫЙ ПЕРЕХОД →", 122)


func _lyuba_bench(x: float) -> void:
	box(x - 42, 270, 78, 4, Color(0.19, 0.25, 0.34, 0.58))
	for side: int in [-1, 1]:
		var xx: float = x + side * 33
		line([Vector2(xx - 3, 287), Vector2(xx, 272), Vector2(xx, 244)], STREET_INK, 3)
		draw_arc(Vector2(xx, 254), 9.5, -PI, PI * 0.82, 18, BRONZE_DARK, 2)
		draw_arc(Vector2(xx, 255), 4.0, 0, TAU, 12, BRONZE_LIGHT, 1)
		draw_circle(Vector2(xx, 247), 2.6, BRONZE_LIGHT)
	for y: int in [247, 252, 257, 268, 271]:
		box(x - 33, y, 67, 2, BRONZE_DARK)
		box(x - 32, y, 61, 1, Color("747370"))
	box(x - 35, 268, 72, 2, Color("a09a87"))


func _underpass(width: int) -> void:
	backdrop(Color("414e63"))
	band(101, 296, Color("738092"))
	band(104, 119, Color("364253"))
	band(165, 170, Color("adb9be"))
	band(277, 296, Color("545c68"))
	floor_band(296, 375, Color("6b6e76"))
	for y: int in range(130, 285, 21):
		band(y, y + 1, Color("59697a"))
		for x: int in range(-90, width + 120, 28):
			box(x + (y % 2) * 14, y, 1, 21, Color("59697a"))
	for x: int in [96, 314, 538]:
		_glow_at(x, 131, 37)
		box(x - 21, 126, 42, 5, STREET_INK)
		box(x - 17, 130, 34, 3, LAMP_GOLD)
	for x: int in [26, 514]:
		for step: int in 7:
			box(x + step * 8, 276 + step * 3, 62 - step * 8, 2, SNOW_SHADE)
	_signboard(316, 187, "УЛИЦА ЛЕНИНА     /     ЗАПАДНЫЙ ВЫХОД →", 248)


func _underpass_people() -> void:
	# The crowd stays along the back wall, leaving the lower passage clear.
	var listeners: Array[Vector2] = [
		Vector2(123, 276), Vector2(148, 272), Vector2(170, 279),
		Vector2(232, 266), Vector2(306, 272), Vector2(330, 277),
		Vector2(357, 268), Vector2(382, 277), Vector2(472, 272),
		Vector2(497, 276), Vector2(520, 270), Vector2(547, 279),
	]
	for i: int in listeners.size():
		_underpass_person(listeners[i], i, -1)
	var players: Array[Vector2] = [Vector2(203, 287), Vector2(253, 290),
		Vector2(392, 287), Vector2(444, 285)]
	var amps: Array[Vector2] = [Vector2(182, 288), Vector2(283, 282),
		Vector2(415, 289), Vector2(477, 286)]
	for i: int in players.size():
		_combo_amp(amps[i], players[i])
	for i: int in players.size():
		_underpass_person(players[i], i + 2, i)


func _underpass_person(at: Vector2, style: int, guitar: int) -> void:
	var x: float = at.x
	var y: float = at.y
	var index: int = style % TUNNEL_COATS.size()
	var color: Color = TUNNEL_COATS[index]
	var hair: Color = TUNNEL_HAIR[index]
	var bob: float = sin(chapter.clock * 10.05 + style * 0.45) * 1.1
	var head: float = y - 34 + bob
	_ellipse(at + Vector2(0, 1), Vector2(24, 4), Color("484d56"))
	for side: int in [-1, 1]:
		line([at + Vector2(side * 3, -12), at + Vector2(side * (4 + style % 3), -1)], STREET_INK, 3.8)
		box(x + side * (4 + style % 3) - 3, y - 3, 6, 3, Color("262631"))
	polygon([Vector2(x - 6, y - 29 + bob), Vector2(x + 6, y - 28 + bob),
		Vector2(x + 9, y - 12), Vector2(x - 8, y - 10)], color)
	line([Vector2(x, y - 26 + bob), Vector2(x - 1, y - 13)], color.lightened(0.27), 1)
	box(x - 4, y - 17, 4, 1.4, Color("a0989d"))
	box(x + 3, y - 25 + bob, 2.5, 3, Color("b5a090"))
	box(x - 5, head - 6, 10, 11, Color("c2a393").darkened((style % 4) * 0.075))
	box(x + 2, head + 1, 2, 1, STREET_INK)
	match style % 3:
		0:
			box(x - 6, head - 7, 11, 5, hair)
			box(x - 6, head - 5, 3, 15, hair)
			box(x - 1, head - 6, 3, 6, hair)
		1:
			polygon([Vector2(x - 6, head - 2), Vector2(x - 6, head - 7),
				Vector2(x - 3, head - 11), Vector2(x - 1, head - 7),
				Vector2(x + 2, head - 10), Vector2(x + 5, head - 4)], hair)
		2:
			box(x - 6, head - 7, 12, 6, color.darkened(0.2))
			box(x - 7, head - 3, 14, 2, color.lightened(0.30))
	if guitar >= 0:
		_tunnel_guitar(Vector2(x, y - 18 + bob), GUITARS[guitar], chapter.clock * 20.1)
	else:
		line([Vector2(x - 6, y - 27 + bob), Vector2(x - 10, y - 16),
			Vector2(x - 5, y - 16)], color.lightened(0.17), 3)
		if style % 2 == 0:
			for offset: int in [-3, 1, 5]:
				box(x + offset, y - 22, 1.3, 2, Color("c2b2aa"))


func _tunnel_guitar(at: Vector2, paint: Color, strum: float) -> void:
	line([at + Vector2(-4, -12), at + Vector2(5, -6), at + Vector2(-5, 4)], Color("a58c82"), 1.5)
	line([at + Vector2(2, 0), at + Vector2(19, -8)], Color("b1977a"), 3)
	line([at + Vector2(3, -1), at + Vector2(20, -9)], SIGN, 0.8)
	box(at.x + 17, at.y - 11, 5, 4, Color("30303b"))
	polygon([at + Vector2(-10, -1), at + Vector2(-5, -6), at + Vector2(3, -6),
		at + Vector2(1, -2), at + Vector2(5, -1), at + Vector2(1, 5),
		at + Vector2(-8, 7), at + Vector2(-11, 3)], paint)
	line([at + Vector2(-4, 3), at + Vector2(4, -1)], Color("e3d0bd"), 1)
	line([at + Vector2(-7, -9), at + Vector2(-7, -4),
		at + Vector2(-2, sin(strum) * 3)], Color("bc9e8e"), 2.2)
	draw_circle(at + Vector2(13, -6), 1.8, Color("c3aa97"))


func _combo_amp(at: Vector2, musician: Vector2) -> void:
	var side: float = signf(musician.x - at.x)
	var cable_floor: float = maxf(at.y, musician.y) + 2
	line([at + Vector2(side * 8, -4), Vector2(at.x + side * 13, cable_floor),
		Vector2(musician.x - 8, cable_floor + 2), musician + Vector2(-5, -13)], STREET_INK, 1)
	box(at.x - 10, at.y - 15, 20, 15, STREET_INK)
	box(at.x - 3, at.y - 17, 7, 2, Color("343745"))
	box(at.x - 8, at.y - 10, 16, 8, Color("72707b"))
	for y: int in [-9, -6, -3]:
		box(at.x - 8, at.y + y, 16, 1, Color("4b4b5b"))
	box(at.x - 7, at.y - 13, 10, 1, Color("a0978d"))
	box(at.x + 6, at.y - 13, 1.5, 1.5, Color("eb836f"))


func _west_side(width: int) -> void:
	_evening(width)
	_lenina_western_blocks(width)
	_glass_crossing(86, 266, 132, 16)
	_iron_railing(Vector2(0, 286), Vector2(28, 278), 6, 13)
	_iron_railing(Vector2(139, 276), Vector2(184, 269), 10, 13)
	_avenue_lamp(188, 272, 119)
	_bare_tree(592, 277, 107, Color("454855"))
	_signboard(170, 220, "КАРЛА ЛИБКНЕХТА", 96)


func _ascent(width: int) -> void:
	_evening(width)
	_lenina_ascent(chapter.ASCENT_PROFILE)
	_avenue_lamp(351, 220, 108)
	_avenue_lamp(955, 211, 107)
	_avenue_lamp(1301, 170, 98)


func _trade_row(x: float, y: float, width: int) -> void:
	box(x, y, width, 259 - y, Color("9c6464"))
	box(x, y, width, 201 - y, Color("b9acaa"))
	polygon([Vector2(x, y), Vector2(x + 22, y - 22), Vector2(x + width - 24, y - 22),
		Vector2(x + width, y)], Color("55736f"))
	_snow_roof(x + 19, x + width - 21, y - 22)
	for yy: float in [y + 3, y + 41, 197]:
		box(x, yy, width, 5, IVORY)
	for offset: int in range(11, width - 38, 56):
		_heritage_window(x + offset + 7, y + 12, 24, 23, false)
		_heritage_window(x + offset, 211, 38, 37, offset % 3 != 0, 4)
		box(x + offset + 45, y + 7, 5, 244 - y, IVORY)
	box(x, 252, width, 8, Color("665b68"))


func _signboard(x: float, y: float, caption: String, width: float) -> void:
	box(x - width / 2 - 1, y - 1, width + 2, 17, STREET_INK)
	box(x - width / 2, y, width, 15, Color("405673"))
	box(x - width / 2 + 1, y + 1, width - 2, 1, Color("8c9fae"))
	sign_text(caption, Rect2(x - width * 0.5, y, width, 14), 7, SIGN)


func _theatre_corner(width: int) -> void:
	_evening(width)
	_lenina_theatre_block(width)
	for shape: Vector3 in [Vector3(64, 255, 83), Vector3(136, 254, 99), Vector3(169, 247, 66),
			Vector3(686, 241, 67), Vector3(724, 239, 76), Vector3(762, 231, 77),
			Vector3(815, 228, 67), Vector3(879, 232, 87), Vector3(946, 243, 76)]:
		_bare_tree(shape.x, shape.y, shape.z, Color("575d69"))
	_cold_spruce(100, 254, 81)
	_cold_spruce(781, 233, 83)
	_cold_spruce(923, 235, 95)
	_avenue_lamp(166, 279, 99)
	for x: int in [616, 888]:
		_avenue_lamp(x, 276, 104)
		box(x - 3, 255, 6, 21, STREET_INK)
		for side: int in [-1, 1]:
			var top := Vector2(x, 182)
			draw_arc(top + Vector2(side * 5, 4), 5, 0, TAU, 11, STREET_INK, 1.5)
			line([top, top + Vector2(side * 9, -4), top + Vector2(side * 15, -4)], STREET_INK, 1.5)
	_signboard(846, 236, "НА ТАРСКУЮ  ↰", 113)


func _tara_walk(width: int) -> void:
	_evening(width)
	_trade_row(-54, 128, 315)
	_trade_row(236, 156, 163)
	_trade_row(795, 162, 190)
	for x: int in [424, 535, 568, 704, 762, 788]:
		_bare_tree(x, 256, 70 + x % 64)
	var vanishing := Vector2(601, 216)
	polygon([vanishing, Vector2(625, 216), Vector2(770, 277), Vector2(407, 277)], Color("748396"))
	line([Vector2(601, 216), Vector2(407, 277)], SNOW_SHADE, 1)
	line([Vector2(625, 216), Vector2(770, 277)], SNOW_SHADE, 1)
	draw_texture_rect(DISTANT_GATE, Rect2(586, 179, 53, 39), false, Color("d9cbd0"))
	for x: int in [456, 551, 677]:
		_street_lamp(x, 266 - (x - 435) * 0.12, 64 - (x - 435) * 0.15, true)
	_winter_paving(width, 276)
	_frozen_fountain(279, 279)
	_street_lamp(113, 279, 119, true)
	_signboard(510, 247, "К ТАРСКИМ ВОРОТАМ →", 131)


func _frozen_fountain(x: float, y: float) -> void:
	_ellipse(Vector2(x, y - 1), Vector2(117, 19), Color("514e5b"))
	_ellipse(Vector2(x, y - 8), Vector2(116, 18), Color("8d7f80"))
	_ellipse(Vector2(x, y - 9), Vector2(102, 12), Color("afbeca"))
	_ellipse(Vector2(x, y - 10), Vector2(99, 8), Color("cbd9e6"))
	box(x - 5, y - 58, 10, 52, Color("4e4554"))
	for i: int in 3:
		var yy: float = y - 25 - i * 15
		_ellipse(Vector2(x, yy), Vector2(38 - i * 10, 5), Color("665861"))
		_ellipse(Vector2(x, yy - 2), Vector2(38 - i * 10, 3), SNOW_SHADE)


func _gate_plaza(width: int) -> void:
	_evening(width)
	_trade_row(-107, 162, 237)
	_trade_row(803, 166, 239)
	for x: int in [92, 127, 250, 279, 686, 727, 772, 849, 897]:
		_bare_tree(x, 264, 82 + x % 57, Color("4a586b"))
	_winter_paving(width, 264)
	_street_lamp(chapter.LAMP, 282, 119, true)
	_street_lamp(719, 282, 107, true)
	_street_lamp(898, 268, 86, true)
	_signboard(165, 267, "ТАРСКАЯ УЛИЦА", 101)
	_gate_masonry(chapter.ARCH)


func _gate_masonry(x: float) -> void:
	var base: float = 278
	var wall := Color("ceb498")
	var trim := Color("e3d6c8")
	var shadow := Color("908299")
	polygon([Vector2(x + 94, 133), Vector2(x + 122, 150), Vector2(x + 122, base - 4),
		Vector2(x + 94, base)], Color("a8948c"))
	box(x - 97, 130, 195, 148, wall)
	_arched_shape(x - 40, 187, 80, 91, 34, Color("a38d83"))
	_arched_shape(x - 36, 191, 72, 87, 31, Color("4f5065"))
	_arched_shape(x - 25, 196, 50, 82, 25, Color("767488"))
	_arched_shape(x - 20, 200, 41, 78, 22, Color("9594a5"))
	polygon([Vector2(x - 5, 180), Vector2(x + 5, 180),
		Vector2(x + 4, 188), Vector2(x - 4, 188)], trim)
	polygon([Vector2(x - 24, 258), Vector2(x + 20, 258), Vector2(x + 36, base),
		Vector2(x - 36, base)], Color("9b9eaf"))
	for xx: float in [x - 85, x - 59, x + 54, x + 80]:
		box(xx, 141, 8, 131, trim)
		box(xx + 6, 144, 2, 126, shadow)
		box(xx - 3, 136, 14, 8, trim)
		box(xx - 3, 270, 14, 8, trim)
	for offset: int in [-94, 48]:
		box(x + offset, 277, 47, 15, Color("948b91"))
		_snow_roof(x + offset - 2, x + offset + 46, 275)
	box(x - 105, 127, 210, 8, trim)
	box(x - 105, 135, 210, 3, shadow)
	box(x - 101, 117, 202, 10, wall)
	box(x - 111, 111, 222, 7, trim)
	box(x - 74, 99, 148, 14, wall)
	box(x - 81, 95, 162, 5, trim)
	_snow_roof(x - 81, x + 81, 92)
	_snow_roof(x - 111, x - 80, 109)
	_snow_roof(x + 80, x + 111, 109)
	box(x - 28, 159, 56, 9, Color("695e66"))
	box(x - 28, 159, 56, 1, trim)
	sign_text("ТАРСКIЯ · 1792", Rect2(x - 28, 159, 56, 9), 6, SIGN)


func _station_plaza(width: int) -> void:
	_evening(width)
	var x: float = width * 0.51
	var green := Color("80a7aa")
	var dark_green := Color("5c8591")
	var limestone := Color("d8cdc2")
	for side: int in [-1, 1]:
		var left: float = x + (76 if side == 1 else -312)
		box(left, 158, 236, 104, green)
		box(left, 158, 236, 24, limestone)
		box(left, 184, 236, 17, dark_green)
		box(left, 201, 236, 5, limestone)
		_snow_roof(left, left + 236, 154)
		for n: int in 7:
			var wx: float = left + 7 + 33 * n
			_heritage_window(wx, 165, 20, 14, n % 3 == 0, 2)
			_heritage_window(wx, 212, 17, 16, n % 2 == 0, 6)
			_heritage_window(wx, 239, 17, 13, n % 3 == 2, 5)
			box(wx + 24, 207, 3, 50, limestone)
		var tower: float = x + side * 291
		box(tower - 20, 143, 40, 119, green)
		box(tower - 22, 143, 44, 4, limestone)
		_snow_roof(tower - 24, tower + 24, 140)
		for yy: int in [153, 179, 211, 240]:
			_heritage_window(tower - 9, yy, 18, 12, yy > 180, 3)
		box(tower - 1, 132, 2, 10, limestone)
	box(x - 82, 126, 164, 136, green)
	box(x - 70, 110, 140, 22, dark_green)
	_snow_roof(x - 74, x + 74, 106)
	for xx: int in range(-61, 62, 15):
		box(x + xx, 113, 10, 7, Color("465a71"))
	box(x - 78, 123, 156, 5, limestone)
	for side: int in [-1, 1]:
		box(x + side * 65 - 5, 146, 10, 115, limestone)
		box(x + side * 80 - 2, 136, 4, 118, Color("b8ccc8"))
	polygon([Vector2(x - 56, 138), Vector2(x, 118), Vector2(x + 56, 138),
		Vector2(x + 56, 143), Vector2(x, 124), Vector2(x - 56, 143)], limestone)
	_heritage_window(x - 34, 139, 68, 77, false, 33)
	for xx: int in [-19, -9, 10, 20]:
		box(x + xx, 152 + abs(xx) / 4, 2, 63 - abs(xx) / 4, Color("748b9b"))
	for yy: int in [168, 184, 199]:
		box(x - 34, yy, 68, 2, Color("6c8395"))
	box(x - 56, 216, 112, 39, Color("657482"))
	box(x - 61, 215, 122, 7, limestone)
	_snow_roof(x - 61, x + 61, 211)
	for i: int in [-2, -1, 0, 1, 2]:
		box(x + i * 19 - 8, 228, 15, 25, Color("bb9d7c"))
		box(x + i * 19, 228, 2, 25, Color("59616b"))
	for step: int in 5:
		box(x - 60 - step * 5, 254 + step * 3, 120 + step * 10, 2, limestone.darkened(step * 0.09))
	sign_text("ВОКЗАЛ", Rect2(x - 42, 93, 84, 14), 10, SIGN)
	sign_text("ОМСК", Rect2(x - 40, 215, 80, 7), 6, STREET_INK)
	_winter_paving(width, 270)
	_street_lamp(137, 276, 94, true)
	_street_lamp(611, 279, 95, true)
	for tree_x: int in [88, 165, 579, 663]:
		_bare_tree(tree_x, 265, 68 + tree_x % 13)
	_snow_bank(81, 284, 54)
	_snow_bank(670, 288, 66)


func _ride_cabin() -> void:
	backdrop(Color("252b3b"))
	band(93, 256, Color("4a526c"))
	band(252, 257, Color("a2a4ac"))
	band(256, 278, Color("596174"))
	band(278, 365, Color("252b3b"))
	band(87, 94, Color("6e7181"))
	band(94, 100, Color("31394d"))
	box(34, 87, 12, 183, Color("252b3b"))
	box(584, 87, 12, 183, Color("252b3b"))


func _passing_car(x: float, paint: Color) -> void:
	var y: float = 343
	_ellipse(Vector2(x, y + 1), Vector2(73, 6), Color("454c60"))
	polygon([Vector2(x - 30, y - 2), Vector2(x - 31, y - 12), Vector2(x - 18, y - 15),
		Vector2(x - 9, y - 23), Vector2(x + 11, y - 23), Vector2(x + 22, y - 16),
		Vector2(x + 35, y - 12), Vector2(x + 33, y - 2)], paint)
	polygon([Vector2(x - 12, y - 15), Vector2(x - 7, y - 20), Vector2(x + 9, y - 20),
		Vector2(x + 17, y - 15)], Color("455870"))
	box(x - 29, y - 11, 5, 3, Color("c17d81"))
	box(x + 29, y - 11, 5, 3, LAMP_GOLD)
	for side: int in [-1, 1]:
		draw_circle(Vector2(x + side * 18, y - 2), 5, STREET_INK)


func _moving_layer() -> void:
	match chapter.place:
		chapter.Place.RIDE:
			_ride_view("ДО ПРИВОКЗАЛЬНОЙ ПЛОЩАДИ" if chapter.ride_to_station else "С ПРОСПЕКТА МИРА В ЦЕНТР")
			return
		chapter.Place.CROSSING:
			var baked_crowd := not _draw_native_scenery() and not Settings.background_animations
			if _underpass_crowd == null and baked_crowd \
					and ResourceLoader.exists(UNDERPASS_CROWD_PATH, "Texture2D"):
				_underpass_crowd = load(UNDERPASS_CROWD_PATH)
			if _underpass_crowd != null and baked_crowd:
				draw_texture(_underpass_crowd, Vector2(UNDERPASS_CROWD_BOUNDS.position))
			else:
				_underpass_people()
			return
		chapter.Place.EAST:
			_lyuba()
		chapter.Place.WEST:
			_stepanych()
		chapter.Place.ASCENT:
			if not chapter.mitten_held and not chapter.mitten_returned:
				_mitten(chapter.MITTEN, chapter.floor_y(chapter.MITTEN) - 5)
			_plaza_people()
		chapter.Place.GATE:
			_gate_motion()
		chapter.Place.STATION:
			_station_people()
	if Settings.decorative_effects > 0:
		for mark: Vector2 in chapter.prints:
			box(mark.x - 3.5, mark.y - 1, 7, 2, Color("6c7e94"))
			var upper := Color(0.81, 0.87, 0.93, 0.65)
			box(mark.x - 3, mark.y - 1, 3, 1, upper)
	if chapter.phone_up:
		_phone_in_hand()
	if chapter.ticket_closeup:
		_ticket_detail()
	if chapter.reaching_ticket:
		_look_for_ticket()


func _ellipse(center: Vector2, size: Vector2, tint: Color) -> void:
	var pts: Array[Vector2] = []
	for i: int in 16:
		var angle: float = i * TAU / 16.0
		pts.append(center + Vector2(cos(angle), sin(angle)) * size * 0.5)
	polygon(pts, tint)


func _lyuba() -> void:
	var progress: float = chapter.lyuba_pose
	var walk: float = chapter.lyuba_walk
	var x: float = chapter.BENCH + 11 + walk * 43
	var base: float = 283 + (sin(walk * PI * 3) * 2 if walk < 1 else 0)
	for i: int in mini(4, int(walk * 5)):
		var at: float = chapter.BENCH + 18 + i * 10
		_ellipse(Vector2(at, 286 + i % 2 * 3), Vector2(7, 2.5), Color("737d8b"))
	var head: float = lerpf(226, 213, progress) + base - 283
	var waist: float = lerpf(250, 242, progress) + base - 283
	var hem: float = x + lerpf(23, 9, progress)
	_ellipse(Vector2(hem, 289), Vector2(39, 6), Color(0.2, 0.25, 0.31, 0.35))
	var light: Color = BRONZE_LIGHT if progress < 0.01 or chapter.phone_up else Color("ad9982")
	polygon([Vector2(x - 8, waist), Vector2(x + 8, waist - 1),
		Vector2(x + 16, waist + 9), Vector2(hem + 22, base - 1), Vector2(hem + 17, base + 4),
		Vector2(hem - 13, base + 3), Vector2(x - 12, waist + 15)], BRONZE_DARK)
	polygon([Vector2(x - 7, waist), Vector2(x + 4, waist), Vector2(hem + 14, base - 2),
		Vector2(hem - 9, base - 1), Vector2(x - 10, waist + 10)], Color("6b6764"))
	for pleat: int in range(-3, 5):
		line([Vector2(x + pleat * 1.6, waist + 2), Vector2(hem + pleat * 4.4, base - 2)],
			light.darkened(0.13 + posmod(pleat, 3) * 0.09))
	line([Vector2(hem - 14, base - 5), Vector2(hem + 3, base - 2),
		Vector2(hem + 19, base - 3)], light, 2)
	line([Vector2(x - 10, waist + 13), Vector2(hem + 17, base - 11)], Color("8b8171"))
	polygon([Vector2(x - 4, head + 7), Vector2(x + 7, head + 7), Vector2(x + 12, head + 14),
		Vector2(x + 7, waist), Vector2(x - 6, waist), Vector2(x - 11, head + 15)], Color("6b615a"))
	line([Vector2(x - 10, head + 14), Vector2(x, head + 17), Vector2(x + 11, head + 13)], light, 2)
	for curl: int in range(-2, 3):
		draw_circle(Vector2(x + curl * 3.0, head - 4 + abs(curl)), 4.3, BRONZE_DARK)
		draw_circle(Vector2(x + curl * 2.8 - 0.6, head - 5 + abs(curl)), 2.2, light.darkened(0.16))
	_ellipse(Vector2(x + 2, head + 1), Vector2(12, 16), light)
	box(x - 1, head + 1, 2, 1, BRONZE_DARK)
	box(x + 5, head + 1, 2, 1, BRONZE_DARK)
	box(x + 3, head + 5, 3, 1, Color("504941"))
	var hands: float = lerpf(waist + 9, waist + 16, progress) - sin(progress * PI) * 4
	line([Vector2(x - 9, head + 15), Vector2(x - 6, waist + 3), Vector2(x + 5, hands)], light, 3)
	line([Vector2(x + 10, head + 15), Vector2(x + 14, waist + 4), Vector2(x + 16, hands + 1)], light, 3)
	polygon([Vector2(x + 4, hands - 2), Vector2(x + 15, hands - 2),
		Vector2(x + 20, hands + 3), Vector2(x + 10, hands + 5)], BRONZE_DARK)
	line([Vector2(x + 4, hands - 2), Vector2(x + 10, hands + 2), Vector2(x + 19, hands + 2)], light, 1)


func _stepanych() -> void:
	var x: float = chapter.MANHOLE
	var y: float = 286
	_ellipse(Vector2(x, y + 3), Vector2(59, 14), Color(0.2, 0.24, 0.3, 0.48))
	_ellipse(Vector2(x, y), Vector2(58, 13), BRONZE_DARK)
	_ellipse(Vector2(x, y - 2), Vector2(54, 10), BRONZE_LIGHT)
	_ellipse(Vector2(x, y - 2), Vector2(43, 7), Color("282830"))
	for i: int in range(-6, 7):
		box(x + i * 4 - 1, y + 1 - abs(i) * 0.4, 2, 1, Color("b1a491"))
	var high: float = chapter.stepanych_pose
	if high <= 0:
		return
	var yy: float = y - high * 25
	polygon([Vector2(x - 17, y - 2), Vector2(x - 13, yy + 11), Vector2(x + 13, yy + 11),
		Vector2(x + 17, y - 2)], Color("695e52"))
	_ellipse(Vector2(x - 1, yy + 8), Vector2(17, 18), BRONZE_LIGHT)
	_ellipse(Vector2(x + 1, yy + 2), Vector2(25, 10), BRONZE_DARK)
	_ellipse(Vector2(x, yy), Vector2(22, 11), Color("887c69"))
	box(x - 11, yy + 2, 24, 2, BRONZE_LIGHT)
	box(x + 1, yy + 7, 4, 1, BRONZE_DARK)
	box(x + 3, yy + 10, 6, 1, Color("c1ad8b"))
	_ellipse(Vector2(x + 6, y + 4), Vector2(52, 13), Color("655e57"))
	var rim: Array[Vector2] = []
	for i: int in 15:
		var angle: float = i * PI / 14.0
		rim.append(Vector2(x + 6 + cos(angle) * 25, y + 3 + sin(angle) * 6.0))
	line(rim, Color("ae9d83"), 1.5)
	for row: int in 3:
		for column: int in range(-5 + row, 6 - row):
			box(x + 5 + column * 4 + row % 2 * 2, y + 2 + row * 2, 2, 1, BRONZE_LIGHT)
	line([Vector2(x - 16, y - 4), Vector2(x - 10, y - 8), Vector2(x + 8, y - 4)], BRONZE_LIGHT, 4)
	line([Vector2(x + 15, y - 5), Vector2(x + 7, y - 7), Vector2(x - 6, y - 4)], Color("b0a087"), 3)
	if chapter.mitten_returned:
		_mitten(x + 22, y - 4)


func _mitten(x: float, y: float) -> void:
	_ellipse(Vector2(x, y + 3), Vector2(20, 5), Color(0.2, 0.24, 0.3, 0.52))
	polygon([Vector2(x - 8, y + 1), Vector2(x - 6, y - 4), Vector2(x - 2, y - 3),
		Vector2(x + 4, y - 6), Vector2(x + 9, y - 2), Vector2(x + 9, y + 2),
		Vector2(x + 2, y + 4)], Color("a35154"))
	line([Vector2(x - 7, y - 2), Vector2(x - 4, y + 2)], Color("e7ad8f"), 2)
	line([Vector2(x + 3, y - 4), Vector2(x + 6, y - 3)], Color("e79f94"), 1)


func _plaza_people() -> void:
	var x: float = chapter.PROMOTER
	var turned: bool = chapter.promoter_turning()
	draw_set_transform(Vector2(0, chapter.floor_y(x) - chapter.FLOOR))
	var head_y: float = 250 + sin(chapter.clock * 4) * 1.1
	_ellipse(Vector2(x, 294), Vector2(35, 5), Color(0.24, 0.27, 0.34, 0.46))
	for offset: int in [-11, 7]:
		box(x + offset, 285, 8, 9, STREET_INK)
		draw_circle(Vector2(x + offset + 1, head_y - 11), 6.2, Color("af7199"))
		draw_circle(Vector2(x + offset + 1, head_y - 12), 3.5, Color("e1adad"))
	_ellipse(Vector2(x, 274), Vector2(31, 36), Color("865a85"))
	_ellipse(Vector2(x, head_y), Vector2(30, 27), Color("bb83a5"))
	if turned:
		draw_arc(Vector2(x - 1, head_y + 1), 9.5, -0.7, 3.9, 15, Color("a96d97"), 1.5)
		line([Vector2(x - 10, 270), Vector2(x - 21, 264)], Color("a47191"), 7)
	else:
		_ellipse(Vector2(x - 9, head_y + 4), Vector2(19, 12), Color("ead2bb"))
		box(x - 16, head_y + 2, 7, 3, STREET_INK)
		box(x - 6, head_y - 2, 2, 3, STREET_INK)
		line([Vector2(x - 12, 269), Vector2(x - 23, 273)], Color("a47191"), 7)
		box(x - 33, 267, 13, 8, SIGN)
		box(x - 31, 269, 9, 1, Color("9a6a79"))
	draw_set_transform(Vector2.ZERO)
	var lead: float = chapter.crowd_x()
	var camera_x: float = chapter.camera.get_screen_center_position().x
	var half_width: float = get_viewport_rect().size.x / (chapter.camera.zoom.x * 2.0) + 56.0
	for i: int in chapter.CROWD_FOLLOWERS:
		var xx: float = lead - i * chapter.CROWD_SPACING
		if absf(xx - camera_x) <= half_width:
			_crowd_sprite(Vector2(xx, chapter.floor_y(xx) - 5 - (i % 2) * 4), i, chapter.clock * 21.0)
	var tail: float = lead - chapter.CROWD_FOLLOWERS * chapter.CROWD_SPACING
	if absf(tail - camera_x) <= half_width:
		_crowd_sprite(Vector2(tail, chapter.floor_y(tail) - 4), 5, chapter.clock * 19.0)


func _crowd_sprite(feet: Vector2, row: int, phase: float) -> void:
	var cell := Vector2(64, 64)
	var frame := posmod(int(phase * 8.0 / TAU), 8)
	draw_texture_rect_region(TOURIST_SPRITES, Rect2(feet - Vector2(24, 52), cell),
		Rect2(Vector2(frame, row) * cell, cell))


func _coat_walker(x: float, floor_y: float, coat: Color, time: float) -> void:
	var stride: float = sin(time * 21) * 5
	_ellipse(Vector2(x, floor_y + 1), Vector2(18, 4), Color(0.24, 0.27, 0.33, 0.46))
	for side: int in [-1, 1]:
		line([Vector2(x + side * 2, floor_y - 11), Vector2(x + side * (4 + stride), floor_y)],
			STREET_INK, 3)
		draw_rect(Rect2(x + side * (4 + stride) - 1, floor_y - 1, 4, 2), STREET_INK)
	polygon([Vector2(x - 5, floor_y - 27), Vector2(x + 5, floor_y - 26), Vector2(x + 8, floor_y - 11),
		Vector2(x - 8, floor_y - 10)], coat)
	box(x - 4, floor_y - 31, 10, 9, Color("ba9d8e"))
	box(x - 6, floor_y - 34, 12, 5, coat.darkened(0.25))
	box(x + 3, floor_y - 28, 3, 1, STREET_INK)
	box(x - 5, floor_y - 23, 12, 3, coat.lightened(0.26))


func _gate_motion() -> void:
	var x: float = chapter.ARCH
	var aperture: float = chapter.gate_aperture()
	var span: float = lerpf(36, 6, aperture)
	_gate_leaf(x - 35, 1, span, 0.0)
	_gate_leaf(x + 35, -1, span, 4.0 if not chapter.gate_opened and aperture < 0.24 else 0.0)
	if not chapter.gate_opened:
		var ice_x: float = chapter.ICE + 10
		_gate_markers(ice_x)
		polygon([Vector2(ice_x - 10, 283), Vector2(ice_x - 3, 273), Vector2(ice_x + 1, 275),
			Vector2(ice_x + 8, 268), Vector2(ice_x + 14, 281), Vector2(ice_x + 6, 286)], Color("a5c4d9"))
		line([Vector2(ice_x - 7, 281), Vector2(ice_x + 8, 271), Vector2(ice_x + 12, 279)], Color("e3eff3"), 2)
		if chapter.gate_state() == chapter.Gate.WARNING:
			var tilt: float = sin(chapter.gate_age * 24) * 6
			line([Vector2(x, 194), Vector2(x + tilt, 204)], STREET_INK, 2)
			_ellipse(Vector2(x + tilt, 205), Vector2(14, 9), LAMP_GOLD)
			draw_circle(Vector2(x + tilt, 211), 2.0, LAMP_GOLD)
		else:
			_ellipse(Vector2(x, 205), Vector2(13, 8), Color("ae8862"))
	else:
		_coat_walker(x + 51 - aperture * 28, 285, Color("526774"), 0)
		if chapter.gate_latch < 0.56:
			for i: int in 8:
				var age: float = chapter.gate_latch
				var at := Vector2(chapter.ice_break_x + (i - 3) * 31 * age, 281 - (12 + i * 4) * sin(age * PI))
				box(at.x, at.y, 2 + i % 4, 2, SNOW_LIT)


func _gate_markers(ice_x: float) -> void:
	var tint: Color = chapter.gate_signal_color()
	var indicator := Vector2(chapter.LAMP, 239)
	box(indicator.x - 6, indicator.y - 8, 12, 17, STREET_INK)
	draw_circle(indicator, 7, Color(tint, 0.20))
	draw_circle(indicator, 3.7, tint)
	var ice_tint := Color("b8e7f6")
	box(ice_x - 12, 238, 24, 11, STREET_INK)
	sign_text("ЛЁД", Rect2(ice_x - 12, 238, 24, 11), 7, ice_tint)
	line([Vector2(ice_x, 249), Vector2(ice_x, 262)], ice_tint, 1.3)
	polygon([Vector2(ice_x - 4, 260), Vector2(ice_x + 4, 260), Vector2(ice_x, 266)], ice_tint)


func _gate_leaf(hinge: float, side: int, span: float, lift: float) -> void:
	var edge: float = hinge + side * span
	polygon([Vector2(hinge, 216), Vector2(edge, 205), Vector2(edge, 278 - lift), Vector2(hinge, 282)],
		Color("68505a"))
	for i: int in range(1, 6):
		var at: float = hinge + side * span * i / 6
		line([Vector2(at, 216 - i * 1.8), Vector2(at, 281 - lift * 0.5)], Color("84626a"), 1)
	line([Vector2(hinge, 231), Vector2(edge, 221)], Color("514858"), 3)
	line([Vector2(hinge, 271), Vector2(edge, 264)], Color("514858"), 3)
	line([Vector2(hinge, 216), Vector2(edge, 205), Vector2(edge, 278 - lift)], Color("a18487"), 1.5)
	draw_circle(Vector2(edge - side * 3, 250), 1.6, LAMP_GOLD)


func _snowfall(visual_time: float = -1.0) -> void:
	if not Settings.background_animations or Settings.decorative_effects == 0:
		return
	var extent: Vector2 = get_viewport_rect().size / chapter.camera.zoom
	var origin: Vector2 = chapter.camera.get_screen_center_position() - extent * 0.5
	var t: float = chapter.clock if visual_time < 0.0 else visual_time
	var gust: float = chapter.snow_sweep
	var camera_left: float = floorf(origin.x / 160.0) * 160.0
	var count: int = ceili(extent.x / 16.0) + 10
	if Settings.decorative_effects == 1:
		count = ceili(count * 0.55)
	for i: int in count:
		var seed: int = i + int(camera_left / 16) * 7
		var drift: float = fposmod(seed * 111.7 - t * (13 + i % 6 * 4), extent.x + 170)
		var x: float = camera_left - 18 + drift
		var y: float = 12 + fposmod(seed * 171.81 + t * (28 + i % 5 * 8), 333)
		var tint := Color(0.86, 0.92, 0.98, 0.22 + i % 4 * 0.12)
		box(x, y, 1 + i % 3, 1 + i % 2, tint)
	if gust > 0:
		for i: int in 23:
			var x: float = origin.x + fposmod(i * 73.1 - t * 380.0, extent.x)
			box(x, 272 + i % 6 * 5, 12 + i % 13, 1, Color(0.88, 0.93, 0.99, gust * 0.68))


func _phone_in_hand() -> void:
	var pos: Vector2 = chapter.player.position + Vector2(chapter.player.facing * 13, -13)
	line([pos + Vector2(-chapter.player.facing * 5, 10), pos + Vector2(0, 4)], Color("9a756c"), 3)
	box(pos.x - 3, pos.y - 4, 7, 13, STREET_INK)
	box(pos.x - 2, pos.y - 2, 5, 8, Color("accfe0"))
	if not chapter.draft_text.is_empty():
		var x: float = chapter.camera.get_screen_center_position().x
		box(x - 73, 114, 146, 112, STREET_INK)
		box(x - 69, 118, 138, 104, Color("e4e2df"))
		box(x - 69, 118, 138, 28, Color("8197a8"))
		sign_text("Мама", Rect2(x - 65, 119, 130, 26), 13, STREET_INK)
		box(x - 58, 164, 116, 26, Color("bacece"))
		sign_text(chapter.draft_text, Rect2(x - 55, 164, 110, 26), 10, STREET_INK)
		sign_text("Черновик" if chapter.draft_saved else "Сообщение", Rect2(x - 60, 199, 120, 14), 8, Color("516a76"))


func _ticket_detail() -> void:
	var x: float = chapter.camera.get_screen_center_position().x
	var shape: Array[Vector2] = [Vector2(x - 100, 137), Vector2(x + 98, 137), Vector2(x + 101, 225),
		Vector2(x + 3, 225), Vector2(x, 221), Vector2(x - 4, 225), Vector2(x - 103, 225)]
	box(x - 106, 134, 212, 94, STREET_INK)
	polygon(shape, Color("efe1c0"))
	box(x - 97, 143, 194, 11, Color("b9887b"))
	box(x - 100, 196, 200, 1, Color("bdad99"))
	sign_text("ОМСК → САНКТ-ПЕТЕРБУРГ", Rect2(x - 94, 162, 188, 24), 12, Color("464951"))
	sign_text("ПОСАДОЧНЫЙ БИЛЕТ", Rect2(x - 95, 199, 101, 17), 7, Color("78686a"))
	for barcode: int in 23:
		box(x + 16 + barcode * 3, 200, 1 + barcode % 2, 13, Color("746c67"))
	line([Vector2(x - 3, 137), Vector2(x, 153), Vector2(x - 2, 177), Vector2(x + 2, 202),
		Vector2(x, 222)], Color("ad8c77"), 2)
	for i: int in 13:
		var y: float = 140 + i * 6
		box(x + i % 4 - 3, y, i % 4 + 2, 2, Color("f9f0d0"))


func _ride_texture(layer: String) -> Texture2D:
	if _draw_native_scenery():
		return null
	if layer not in _ride_textures:
		var path := "res://assets/sprites/performance/ride-%s.png" % layer
		_ride_textures[layer] = load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
	return _ride_textures[layer]


func _ride_buildings(offset: float, low_rise: bool, bake: bool = false) -> void:
	for i: int in 18:
		var left := fposmod(i * 83.0 - offset, 660.0)
		if bake:
			_ride_building(left - 660.0, i, low_rise)
			_ride_building(left + 660.0, i, low_rise)
		_ride_building(left if bake else left - 26.0, i, low_rise)


func _ride_building(x: float, i: int, low_rise: bool) -> void:
	var top: float = 137 + i % 4 * 14
	if low_rise:
		var roof_y: float = 184 + posmod(i * 13, 23)
		box(x + 5, roof_y + 12, 57, 241 - roof_y, Color("4b526b"))
		polygon([Vector2(x - 2, roof_y + 14), Vector2(x + 14, roof_y),
			Vector2(x + 51, roof_y + 1), Vector2(x + 67, roof_y + 14)], Color("7c889c"))
		box(x + 15, roof_y + 23, 7, 6, LAMP_GOLD.darkened(0.21))
		box(x + 42, roof_y + 23, 6, 6, LAMP_GOLD.darkened(0.26))
		return
	box(x, top, 59, 251 - top, Color("3e4963"))
	box(x + 5, top - 3, 51, 3, SNOW_SHADE.darkened(0.16))
	for offset: int in [12, 24, 36, 48]:
		box(x + offset, top + 12, 5, 6, LAMP_GOLD.darkened(i % 3 * 0.18))


func _ride_lights(offset: float, bake: bool = false) -> void:
	for i: int in 9:
		var x := fposmod(i * 111.0 - offset, 660.0)
		if bake:
			_ride_light(x - 660.0)
			_ride_light(x + 660.0)
		_ride_light(x if bake else x - 12.0)


func _ride_light(x: float) -> void:
	box(x, 147, 3, 98, STREET_INK)
	_glow_at(x, 149, 26)
	box(x - 3, 146, 12, 5, LAMP_GOLD)


func _ride_view(caption: String, low_rise: bool = false) -> void:
	var t: float = ambient_time(chapter.clock)
	var buildings := _ride_texture("houses" if low_rise else "buildings")
	var lights := _ride_texture("lights")
	var left := minf(0.0, chapter.camera.limit_left)
	var width := maxf(640.0, chapter.camera.limit_right) - left
	var view := Rect2(left, 110, width, 144)
	if buildings != null:
		_draw_periodic_strip(buildings, view, t * 237.0 + 26.0 + left)
	else:
		_ride_buildings(t * 237.0, low_rise)
	if lights != null:
		_draw_periodic_strip(lights, view, t * 411.0 + 12.0 + left)
	else:
		_ride_lights(t * 411.0)
	band(241, 256, Color("9ba5b4"))
	band(254, 258, Color("c2c2bd"))
	for x: int in [31, 211, 419, 593]:
		box(x, 92, 12, 165, Color("252b3b"))
		box(x + 10, 91, 3, 167, Color("71768a"))
	for i: int in 3:
		var x: float = 58 + i * 195
		line([Vector2(x, 115), Vector2(x + 45, 115), Vector2(x + 72, 137)], Color(0.85, 0.86, 0.9, 0.15), 2)
	sign_text(caption, Rect2(100, 278, 440, 23), 13, SIGN)


func _station_people() -> void:
	var t: float = ambient_time(chapter.clock)
	_coat_walker(480 + fposmod(t * 17, 94), 275, Color("806670"), t)
	_coat_walker(120 + fposmod(t * 11, 69), 280, Color("68667d"), t)
	for x: int in [49, 583]:
		_ellipse(Vector2(x, 283), Vector2(66, 4), Color(0.2, 0.26, 0.32, 0.4))
		box(x - 26, 264, 52, 13, Color("70818e"))
		_snow_roof(x - 19, x + 19, 259)
		box(x - 16, 262, 31, 5, Color("465b6d"))
		box(x - 25, 270, 6, 2, SNOW_LIT)
		box(x + 21, 270, 5, 2, Color("d29d80"))
		for side: int in [-1, 1]:
			draw_circle(Vector2(x + side * 17, 277), 5, STREET_INK)


func _look_for_ticket() -> void:
	var pos: Vector2 = chapter.player.position
	var lift: float = chapter.reach_progress
	var hand: Vector2 = pos + Vector2(9, 4).lerp(Vector2(-2, -5), lift)
	line([pos + Vector2(6, -6), pos + Vector2(5, 0), hand], Color("9c696a"), 3)
	box(hand.x - 1, hand.y - 1, 3, 2, Color("e3cdb3"))
