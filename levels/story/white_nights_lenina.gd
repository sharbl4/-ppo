extends "res://levels/story/campus_interior.gd"

const STONE_LIGHT := Color("ded7c9")
const STONE_EDGE := Color("a39890")
const DARK_METAL := Color("313b45")
const GLASS_DARK := Color("303d4d")
const GLASS_REFLECTION := Color("78858b")
const WARM_GLASS := Color("b18b5d")
const SNOW_TOP := Color("d4dce1")
const OCHRE := Color("be9d61")
const OCHRE_SHADOW := Color("a28453")
const FORECOURT := Color("8d8587")
const PAVEMENT_JOINT := Color("696771")


# Panoramas define the four corners of each wall plane. Perspective is applied to
# every opening and moulding through that same plane, including the return walls.
class Wall:
	var painter: CanvasItem
	var corners: PackedVector2Array
	var size: Vector2
	var depth_ratio: float

	func _init(target: CanvasItem, quad: Array[Vector2], dimensions: Vector2) -> void:
		painter = target
		corners = PackedVector2Array(quad)
		size = dimensions
		depth_ratio = corners[0].distance_to(corners[3]) / corners[1].distance_to(corners[2])

	func point(position: Vector2) -> Vector2:
		var u: float = position.x / size.x
		u = u * depth_ratio / (1.0 + u * (depth_ratio - 1.0))
		return corners[0].lerp(corners[1], u).lerp(corners[3].lerp(corners[2], u), position.y / size.y)

	func shape(path: Array[Vector2], color: Color) -> void:
		var projected := PackedVector2Array()
		for vertex: Vector2 in path:
			projected.append(point(vertex))
		painter.draw_colored_polygon(projected, color)

	func rect(area: Rect2, color: Color) -> void:
		shape([area.position, Vector2(area.end.x, area.position.y), area.end,
			Vector2(area.position.x, area.end.y)], color)

	func stroke(a: Vector2, b: Vector2, color: Color, thickness: float = 1.0) -> void:
		painter.draw_line(point(a), point(b), color, thickness, true)


func _wall(quad: Array[Vector2], w: float, h: float) -> Wall:
	return Wall.new(self, quad, Vector2(w, h))


func _facade_band(wall: Wall, y: float, h: float, color: Color) -> void:
	wall.rect(Rect2(0, y, wall.size.x, h), color)


func _ledge(wall: Wall, y: float, h: float, color: Color) -> void:
	_facade_band(wall, y + h, 2.7, STONE_EDGE.darkened(0.16))
	_facade_band(wall, y, h, color)
	_facade_band(wall, y, 1.2, color.lightened(0.29))


func _pane(wall: Wall, x: float, y: float, w: float, h: float, lit: bool, segment: float = 0) -> void:
	var glass: Color = WARM_GLASS.darkened(0.19) if lit else GLASS_DARK
	_frame_shape(wall, Rect2(x - 2, y - 2, w + 4, h + 4), segment, STONE_LIGHT)
	_frame_shape(wall, Rect2(x, y, w, h), segment, DARK_METAL)
	_frame_shape(wall, Rect2(x + 1.2, y + 1.4, w - 2.4, h - 2.5), segment, glass)
	if lit:
		wall.rect(Rect2(x + 2, y + h * 0.58, w - 4, h * 0.35), WARM_GLASS)
	else:
		wall.shape([Vector2(x + 2, y + h * 0.72), Vector2(x + w - 2, y + h * 0.32),
			Vector2(x + w - 2, y + h * 0.41), Vector2(x + 2, y + h * 0.82)], GLASS_REFLECTION.darkened(0.32))
	wall.rect(Rect2(x + w * 0.48, y + 1.5, 1.8, h - 2.5), DARK_METAL)
	wall.rect(Rect2(x + 1, y + h * 0.37, w - 2, 1.7), DARK_METAL)
	wall.rect(Rect2(x - 3.6, y + h, w + 7.2, 2), STONE_LIGHT.lightened(0.09))


func _frame_shape(wall: Wall, area: Rect2, rise: float, color: Color) -> void:
	if is_zero_approx(rise):
		wall.rect(area, color)
		return
	var path: Array[Vector2] = [Vector2(area.position.x, area.end.y)]
	for i: int in 9:
		var angle: float = PI + i * PI / 8
		path.append(area.position + Vector2((1 + cos(angle)) * area.size.x * 0.5, (1 + sin(angle)) * rise))
	path.append(area.end)
	wall.shape(path, color)


func _rustication(wall: Wall, x: float, y: float, w: float, h: float) -> void:
	wall.rect(Rect2(x, y, w, h), STONE_LIGHT)
	wall.rect(Rect2(x + w - 2.2, y, 2.2, h), STONE_EDGE)
	for offset: int in range(5, int(h), 6):
		wall.stroke(Vector2(x, y + offset), Vector2(x + w, y + offset), STONE_EDGE, 0.58)


func _plaza_paving(width: int, horizon: float, road: bool) -> void:
	band(horizon, 380, FORECOURT)
	var y: float = horizon
	for row: int in 24:
		var h: float = 2.5 + row * 0.32
		var block: int = 7 + floori(row * 0.5)
		band(y, y + 0.62, PAVEMENT_JOINT.lightened(0.17))
		for x: int in range(-250, width + 250, block):
			var off: float = x + (row % 2) * block * 0.5
			box(off, y + 0.6, 0.65, h - 0.6, PAVEMENT_JOINT.lightened(0.17))
			if posmod(x * 3 + row * 11, 13) < 3:
				box(off + 1, y + 0.65, block - 1.5, h - 0.8, Color(0.78, 0.77, 0.76, 0.12))
			if posmod(x + row * 5, 77) == 0:
				box(off + 3, y + 1, block * 0.35, 1, Color("bbb5b7"))
		y += h
	if road:
		band(317, 321, Color("bbbabf"))
		floor_band(321, 370, Color("5b5f6a"))
		for x: int in range(-150, width + 150, 104):
			box(x, 345, 36, 1.4, Color("b8b3b3"))


func _side_street(center: Vector2, left: Vector2, right: Vector2) -> void:
	polygon([center + Vector2(-10, 0), center + Vector2(10, 0), right, left], Color("666571"))
	for f: float in [0.18, 0.38, 0.61, 0.81]:
		var a: Vector2 = (center + Vector2(-10, 0)).lerp(left, f)
		var b: Vector2 = (center + Vector2(10, 0)).lerp(right, f)
		line([a, b], Color("7c7882"), 0.7)
	line([center + Vector2(-11, 0), left], Color("d3d0d1"), 1.6)
	line([center + Vector2(11, 0), right], Color("d3d0d1"), 1.6)


func _volkov_house(wall: Wall, side: bool) -> void:
	_facade_band(wall, 0, 151, OCHRE_SHADOW if side else OCHRE)
	_facade_band(wall, 73, 69, Color("ba9f70"))
	_facade_band(wall, 142, 9, Color("858384"))
	for y: int in range(77, 144, 7):
		_facade_band(wall, y, 0.8, Color("ad925f"))
	for i: int in range(15, int(wall.size.x) - 29, 54):
		_pane(wall, i + 5, 19, 21, 42, false)
		wall.rect(Rect2(i + 1, 14, 29, 3), STONE_LIGHT)
		wall.rect(Rect2(i - 7, 7, 4, 59), STONE_LIGHT)
		wall.rect(Rect2(i - 9, 10, 8, 4), STONE_LIGHT)
		_pane(wall, i, 96, 33, 41, i % 4 == 1, 4)
		wall.rect(Rect2(i, 103, 33, 5), Color("862b38"))
		wall.rect(Rect2(i - 9, 79, 6, 61), STONE_LIGHT)
		wall.rect(Rect2(i - 8, 93, 4, 17), Color("b73838"))
		wall.rect(Rect2(i - 8, 96, 3, 2), Color("f3ce88"))
	for y: float in [0.0, 5.0, 64.0, 70.0, 140.0]:
		_ledge(wall, y, 1.6, STONE_LIGHT)


func _balcony(wall: Wall, x: float, y: float, w: float, h: float) -> void:
	wall.rect(Rect2(x, y + h - 2.2, w, 3.0), STONE_EDGE)
	wall.stroke(Vector2(x, y), Vector2(x + w, y), DARK_METAL, 1.0)
	for i: int in range(1, int(w), 4):
		wall.stroke(Vector2(x + i, y), Vector2(x + i, y + h), DARK_METAL, 0.7)


func _ovsyannikov_house(wall: Wall, distant: bool = false) -> void:
	var plaster := Color("c7c2ba") if distant else Color("d9d4c6")
	_facade_band(wall, 0, 151, plaster)
	_facade_band(wall, 85, 65, Color("b47c72") if distant else Color("b97568"))
	for y: int in range(88, 147, 5):
		_facade_band(wall, y, 0.7, Color("df9f8a"))
	for i: int in range(0, int(wall.size.x) - 40, 59):
		_rustication(wall, i + 4, 8, 5, 74)
		wall.rect(Rect2(i + 47, 9, 6, 72), STONE_LIGHT.lightened(0.08))
		wall.rect(Rect2(i + 2, 9, 10, 3), STONE_LIGHT)
		for window: int in 3:
			_pane(wall, i + 16 + window * 9, 17, 5.4, 15, false, 3.6)
		_pane(wall, i + 14, 47, 30, 27, i % 3 == 1)
		_pane(wall, i + 15, 103, 27, 37, i % 2 == 0)
		if i % 2 == 0:
			_balcony(wall, i + 11, 68, 37, 10)
		wall.rect(Rect2(i + 13, 96, 31, 5), Color("524a49"))
		if i % 3 == 0:
			_frame_shape(wall, Rect2(i + 13, -9, 28, 10), 5, STONE_LIGHT)
			_frame_shape(wall, Rect2(i + 19, -6, 16, 6), 3, STONE_EDGE)
	for y: float in [0.0, 6.0, 39.0, 78.0, 85.0, 142.0]:
		_ledge(wall, y, 2.3, plaster.lightened(0.14))


func _libknecht_opposite_side(wall: Wall) -> void:
	var plaster := Color("bea7a3")
	wall.rect(Rect2(0, 0, wall.size.x, 151), plaster)
	for y: float in [1.0, 10.0, 72.0, 83.0, 143.0]:
		_ledge(wall, y, 3.0, STONE_LIGHT)
	for x: int in range(12, int(wall.size.x) - 37, 54):
		_pane(wall, x + 5, 27, 25, 37, false)
		wall.shape([Vector2(x + 1, 24), Vector2(x + 17, 17),
			Vector2(x + 33, 24)], STONE_LIGHT)
		wall.rect(Rect2(x - 6, 18, 4, 51), STONE_LIGHT)
		_pane(wall, x, 101, 35, 34, x % 3 == 0)
		wall.rect(Rect2(x - 1, 93, 37, 5), Color("736168"))
		wall.rect(Rect2(x + 41, 87, 6, 55), STONE_LIGHT)


func _copper_dome(x: float, y: float, size: float) -> void:
	var points: Array[Vector2] = [Vector2(x - size, y), Vector2(x - size * 0.97, y - size * 0.21),
		Vector2(x - size * 0.76, y - size * 0.61), Vector2(x - size * 0.36, y - size * 0.80),
		Vector2(x, y - size * 0.86), Vector2(x + size * 0.42, y - size * 0.79),
		Vector2(x + size * 0.76, y - size * 0.60), Vector2(x + size * 0.96, y - size * 0.22),
		Vector2(x + size, y)]
	polygon(points, Color("355c58"))
	for i: int in [-2, -1, 1, 2]:
		line([Vector2(x + i * size * 0.15, y - size * 0.75),
			Vector2(x + i * size * 0.38, y)], Color("597a70"), 0.7)
	line([points[1], points[2], points[3]], SNOW_TOP, 1.1)
	box(x - 1, y - size * 1.08, 2.2, size * 0.29, DARK_METAL)
	box(x - size - 2, y, size * 2 + 4, 2.7, STONE_LIGHT)


func _lenina_eastern_blocks(width: int) -> void:
	_lenina_wires(Vector2(-177, 119), Vector2(775, 204))
	_plaza_paving(width, 222, true)
	_side_street(Vector2(492, 225), Vector2(476, 317), Vector2(796, 317))
	_ovsyannikov_house(_wall([Vector2(410, 151), Vector2(558, 151), Vector2(558, 230),
		Vector2(410, 232)], 188, 151), true)
	_copper_dome(446, 151, 13)
	_volkov_house(_wall([Vector2(-142, 75), Vector2(329, 68), Vector2(329, 265),
		Vector2(-142, 266)], 378, 151), false)
	_volkov_house(_wall([Vector2(329, 68), Vector2(452, 144), Vector2(452, 226),
		Vector2(329, 265)], 207, 151), true)
	_libknecht_opposite_side(_wall([Vector2(558, 151), Vector2(782, 96), Vector2(782, 262),
		Vector2(558, 229)], 340, 151))
	_volkov_house(_wall([Vector2(782, 110), Vector2(1008, 90), Vector2(1008, 264),
		Vector2(782, 262)], 245, 151), true)
	_snow_strip(Vector2(-110, 265), Vector2(317, 266))
	_snow_strip(Vector2(349, 261), Vector2(451, 228))
	_planter(Vector2(496, 249), 85, 19)
	_planter(Vector2(574, 240), 57, 13)
	_planter(Vector2(536, 275), 106, 22)
	_plate(Vector2(314, 167), "7")


func _snow_strip(a: Vector2, b: Vector2) -> void:
	var path: Array[Vector2] = [a + Vector2(0, 1)]
	var length: int = maxi(3, ceili(a.distance_to(b) / 8))
	for i: int in length + 1:
		path.append(a.lerp(b, float(i) / length) - Vector2(0, 1 + (i * 11 % 5)))
	path.append(b + Vector2(0, 2))
	polygon(path, SNOW_TOP)


func _planter(at: Vector2, w: float, depth: float) -> void:
	var back := Vector2(w * 0.27, -depth)
	polygon([at, at + Vector2(w, 0), at + Vector2(w, 6), at + Vector2(0, 6)], Color("71626a"))
	polygon([at, at + back, at + back + Vector2(w * 0.73, 0),
		at + Vector2(w, 0)], Color("adb0b7"))
	polygon([at + Vector2(6, -2), at + back + Vector2(1, 2), at + back + Vector2(w * 0.65, 2),
		at + Vector2(w - 7, -2)], Color("c3c3c6"))
	line([at + Vector2(0, 1), at + Vector2(w, 1)], Color("cec0b9"), 1.1)
	for i: int in range(13, int(w) - 15, 9):
		var x: float = at.x + i
		var y: float = at.y - 2.7 - posmod(i * 13, 6)
		var sprig := Color("70616b")
		line([Vector2(x - 2, y - 3), Vector2(x, y + 1), Vector2(x + 4, y - 4)], sprig, 0.7)
		box(x - 3, y + 2, 4, 0.8, SNOW_TOP)


func _parking_car(at: Vector2, paint: Color, scale: float) -> void:
	var outline: Array[Vector2] = []
	for p: Vector2 in [Vector2(-28, -2), Vector2(-27, -11), Vector2(-19, -13), Vector2(-13, -23),
			Vector2(13, -23), Vector2(22, -15), Vector2(31, -11), Vector2(31, -2), Vector2(25, 2),
			Vector2(-22, 1)]:
		outline.append(at + p * scale)
	polygon(outline, paint)
	polygon([at + Vector2(-15, -13) * scale, at + Vector2(-10, -20) * scale,
		at + Vector2(11, -20) * scale, at + Vector2(17, -13) * scale], Color("435464"))
	line([at + Vector2(-11, -22) * scale, at + Vector2(13, -22) * scale], SNOW_TOP, 1.2)
	for i: int in [-1, 1]:
		draw_circle(at + Vector2(i * 18, -1) * scale, 4 * scale, DARK_METAL)
	box(at.x + 23 * scale, at.y - 8 * scale, 6 * scale, 2 * scale, Color("d8cbc1"))


func _plate(at: Vector2, text: String) -> void:
	box(at.x, at.y, 22, 13, Color("49586a"))
	box(at.x + 1, at.y + 1, 20, 11, Color("6a7d90"))
	sign_text(text, Rect2(at.x, at.y, 22, 12), 7, STONE_LIGHT)


func _lenina_wires(a: Vector2, b: Vector2) -> void:
	for y: float in [0.0, 8.0, 14.0]:
		var d := Vector2(0, y)
		line([a + d, a.lerp(b, 0.53) + d + Vector2(0, 8), b + d],
			Color(0.18, 0.20, 0.26, 0.54), 0.7)


func _shanin_house(wall: Wall) -> void:
	_facade_band(wall, 0, 146, Color("9b574e"))
	for y: float in [2.0, 51.0, 93.0, 141.0]:
		_ledge(wall, y, 3, STONE_LIGHT)
	for i: int in range(5, int(wall.size.x) - 21, 37):
		_pane(wall, i + 7, 13, 16, 32, false, 4)
		_pane(wall, i + 7, 60, 16, 25, i % 2 == 0, 3)
		_pane(wall, i + 3, 105, 24, 28, i % 2 == 1)
		wall.rect(Rect2(i, 10, 3, 132), STONE_LIGHT)


func _plaza_annex() -> void:
	var wall: Wall = _wall([Vector2(76, 158), Vector2(153, 165),
		Vector2(154, 233), Vector2(76, 247)], 105, 93)
	_facade_band(wall, 0, 93, Color("ada7a3"))
	_facade_band(wall, 5, 5, Color("cecaca"))
	for i: int in range(10, 91, 18):
		wall.rect(Rect2(i, 21, 12, 9), Color("7b8084"))
		wall.rect(Rect2(i, 50, 12, 28), Color("5a5963"))


func _lenina_western_blocks(width: int) -> void:
	_lenina_wires(Vector2(-80, 112), Vector2(525, 220))
	_plaza_paving(width, 223, false)
	_side_street(Vector2(170, 229), Vector2(84, 257), Vector2(417, 268))
	_ovsyannikov_house(_wall([Vector2(148, 174), Vector2(227, 154), Vector2(227, 234),
		Vector2(148, 230)], 120, 151), true)
	_plaza_annex()
	_shanin_house(_wall([Vector2(-160, 83), Vector2(76, 117), Vector2(76, 247),
		Vector2(-160, 258)], 220, 146))
	_copper_dome(34, 114, 29)
	_medical_university()
	_planter(Vector2(124, 262), 98, 19)
	_parking_car(Vector2(191, 255), Color("b0a3a1"), 0.65)
	_parking_car(Vector2(247, 255), Color("575565"), 0.57)
	_plaza_bench(Vector2(333, 269), Vector2(548, 283))


func _medical_university() -> void:
	# The main building occupies the entire right of the view into Karl Liebknecht
	# Street. The Moscow Trading Rows are across the side street to the south.
	var liebknecht: Wall = _wall([Vector2(216, 165), Vector2(518, 47), Vector2(518, 259),
		Vector2(216, 227)], 413, 151)
	var lenina: Wall = _wall([Vector2(518, 47), Vector2(804, 66), Vector2(804, 250),
		Vector2(518, 259)], 273, 151)
	_ovsyannikov_house(liebknecht)
	_ovsyannikov_house(lenina)
	_ledge(liebknecht, 83, 1.2, Color("728c86"))
	_ledge(lenina, 83, 1.2, Color("728c86"))
	_facade_band(liebknecht, 141, 10, Color("777478"))
	_facade_band(lenina, 141, 10, Color("777478"))
	_rustication(liebknecht, 399, 10, 13, 71)
	_rustication(lenina, 1, 10, 11, 69)
	_copper_dome(527, 48, 29)
	_snow_strip(Vector2(215, 229), Vector2(467, 252))
	_snow_strip(Vector2(523, 259), Vector2(747, 253))
	_liebknecht_clinic_entry(liebknecht)
	_plate(Vector2(524, 187), "12")
	box(548, 212, 16, 7, Color("4c5960"))


func _liebknecht_clinic_entry(wall: Wall) -> void:
	wall.rect(Rect2(367, 95, 28, 50), DARK_METAL)
	wall.rect(Rect2(371, 105, 20, 35), Color("68717a"))
	wall.rect(Rect2(380, 104, 2, 38), Color("514950"))
	wall.rect(Rect2(371, 121, 20, 1.8), DARK_METAL)
	var left: Vector2 = wall.point(Vector2(367, 145))
	var right: Vector2 = wall.point(Vector2(396, 145))
	for step: int in 4:
		var offset: float = step * 2
		var a: Vector2 = left + Vector2(-offset, offset)
		var b: Vector2 = right + Vector2(offset, offset)
		line([a, b], STONE_EDGE.darkened(step * 0.045), 2.1)
	var lintel: Vector2 = wall.point(Vector2(381, 97))
	sign_text("СТОМАТОЛОГИЯ", Rect2(lintel.x - 26, lintel.y - 5, 52, 9), 5, STONE_LIGHT)


func _plaza_bench(a: Vector2, b: Vector2) -> void:
	var depth := Vector2(4, -7)
	polygon([a, b, b + Vector2(0, 5), a + Vector2(0, 5)], Color("726f72"))
	polygon([a, a + depth, b + depth, b], DARK_METAL)
	for slat: float in [1.0, 3.0, 5.0]:
		line([a + Vector2(2, -slat), b + Vector2(2, -slat)], Color("6e7074"), 0.7)


func _lenina_ascent(profile: Array[Vector2]) -> void:
	# The staircase and the playable grade share the same endpoints.
	_ascent_paving(profile)
	var university: Wall = _wall([Vector2(-136, 44), Vector2(134, 109),
		Vector2(134, 261), Vector2(-136, 279)], 216, 151)
	_ovsyannikov_house(university)
	_snow_strip(Vector2(1, 279), Vector2(110, 281))
	_lenina_staircase(profile[1], profile[2])
	_house_of_artists()
	_museum_square()
	_winter_stage(Vector2(693, 207))
	_upper_lenina()


func _ascent_paving(profile: Array[Vector2]) -> void:
	for i: int in range(1, profile.size()):
		var a: Vector2 = profile[i - 1]
		var b: Vector2 = profile[i]
		polygon([a - Vector2(0, 31), b - Vector2(0, 31), Vector2(b.x, 365),
			Vector2(a.x, 365)], Color("898590"))
		polygon([a + Vector2(0, 40), b + Vector2(0, 40), Vector2(b.x, 365),
			Vector2(a.x, 365)], Color("565d6c"))
		for row: int in range(-28, 41, 7):
			line([a + Vector2(0, row), b + Vector2(0, row)], Color("777683"), 0.65)
			for x: int in range(ceili(a.x) + posmod(row * 5, 18), floori(b.x), 18):
				var y: float = a.lerp(b, inverse_lerp(a.x, b.x, x)).y + row
				box(x, y, 0.8, 6, Color("777683"))
				if posmod(x * 7 + row * 9, 19) < 5:
					box(x + 1, y + 1, 16, 5, Color(0.74, 0.77, 0.79, 0.16))
		line([a + Vector2(0, 39), b + Vector2(0, 39)], SNOW_TOP, 3)
		line([a + Vector2(0, 41), b + Vector2(0, 41)], STONE_EDGE, 1)
		for x: int in range(ceili(a.x) + 14, floori(b.x) - 36, 76):
			var start: Vector2 = a.lerp(b, inverse_lerp(a.x, b.x, x)) + Vector2(0, 61)
			var end: Vector2 = a.lerp(b, inverse_lerp(a.x, b.x, x + 36)) + Vector2(0, 61)
			line([start, end], Color("b1b2bd"), 1.2)


func _lenina_staircase(low: Vector2, high: Vector2) -> void:
	var back := Vector2(11, -29)
	var front := Vector2(-19, 34)
	var wall_top := Vector2(14, -44)
	polygon([low + back, high + back, high + wall_top, low + wall_top], Color("786f73"))
	for course: float in [5.0, 9.0]:
		line([low + wall_top + Vector2(0, course), high + wall_top + Vector2(0, course)], Color("928588"), 0.9)
	line([low + wall_top, high + wall_top], STONE_LIGHT, 3)
	_iron_railing(low + wall_top, high + wall_top, 13, 11)
	for fraction: float in [0.29, 0.7, 1.0]:
		var p: Vector2 = low.lerp(high, fraction) + wall_top
		box(p.x - 3, p.y - 12, 6, 14, Color("988b87"))
		box(p.x - 4, p.y - 13, 8, 2, STONE_LIGHT)
	for step: int in range(14, -1, -1):
		var a: Vector2 = low.lerp(high, step / 15.0)
		var b: Vector2 = low.lerp(high, (step + 1) / 15.0)
		var lip := Vector2(a.x, b.y)
		polygon([lip + back, b + back, b + front, lip + front], Color("bdb1aa"))
		polygon([a + back, lip + back, lip + front, a + front], Color("827980"))
	for step: int in range(1, 15):
		var edge: Vector2 = low.lerp(high, step / 15.0)
		var inside: Vector2 = edge + back.lerp(front, 0.14)
		var outside: Vector2 = edge + back.lerp(front, 0.98)
		line([inside, outside], Color("8a7d80"), 2)
		line([inside - Vector2(0, 1.3), outside - Vector2(0, 1.3)], Color("e1d5ca"), 1)
	# The narrow outside strip stays continuous beside the stepped stone treads.
	var ramp_inner := Vector2(4, -23)
	polygon([low + back, high + back, high + ramp_inner, low + ramp_inner], Color("aca6a3"))
	for offset: Vector2 in [back, front * 0.69]:
		var rail_low: Vector2 = low + offset
		var rail_high: Vector2 = high + offset
		for rail: float in [9.0, 15.0]:
			line([rail_low - Vector2(0, rail), rail_high - Vector2(0, rail)], Color("c2c7ca"), 1.5)
		for index: int in 9:
			var p: Vector2 = rail_low.lerp(rail_high, index / 8.0)
			line([p, p - Vector2(0, 16)], Color("8c939d"), 1.8)
	_snow_strip(low + front + Vector2(-15, 2), high + front + Vector2(0, 2))


func _house_of_artists() -> void:
	var facade: Wall = _wall([Vector2(347, 115), Vector2(975, 139),
		Vector2(975, 190), Vector2(347, 196)], 628, 82)
	_facade_band(facade, 0, 82, Color("b8b5ac"))
	for y: float in [1.0, 7.0, 40.0, 74.0]:
		_ledge(facade, y, 3.1, STONE_LIGHT)
	for x: int in range(18, 607, 31):
		_pane(facade, x, 16, 13, 17, x % 4 == 0, 2.5)
		_pane(facade, x, 50, 13, 18, x % 5 == 0)
		facade.rect(Rect2(x - 5, 13, 2, 23), STONE_LIGHT)
	var center: Wall = _wall([Vector2(517, 96), Vector2(635, 100),
		Vector2(635, 194), Vector2(517, 195)], 118, 99)
	_facade_band(center, 0, 99, Color("d6cfc0"))
	center.rect(Rect2(31, -7, 56, 9), STONE_LIGHT)
	var roof: Array[Vector2] = [Vector2(546, 91), Vector2(575, 85), Vector2(607, 93)]
	line(roof, SNOW_TOP, 2)
	for y: float in [0.0, 8.0, 18.0, 61.0, 93.0]:
		_ledge(center, y, 3.0, STONE_LIGHT.lightened(0.09))
	for x: int in [7, 32, 76, 102]:
		_rustication(center, x, 20, 5, 42)
		_rustication(center, x, 69, 5, 24)
	for x: int in [17, 48, 88]:
		_pane(center, x, 28, 14, 29, false, 5.0)
		_pane(center, x, 72, 14, 21, x == 48, 2.5)


func _museum_square() -> void:
	polygon([Vector2(370, 197), Vector2(756, 188), Vector2(976, 204),
		Vector2(976, 223), Vector2(386, 226)], Color("a9a3a6"))
	for tread: int in 5:
		var extent := Vector2(0, tread * 2.8)
		var a := Vector2(389 + tread * 7, 194) + extent
		var b := Vector2(681 + tread * 2, 191) + extent
		line([a, b], Color("786e72"), 2.2)
		line([a - Vector2(0, 1), b - Vector2(0, 1)], STONE_LIGHT, 0.8)
	for depth: int in [0, 9, 17]:
		line([Vector2(411, 210 + depth), Vector2(971, 207 + depth)], Color("928b92"), 0.8)
	for x: int in range(433, 968, 36):
		line([Vector2(x, 205), Vector2(x - 7, 225)], Color("969096"), 0.6)
	_planter(Vector2(403, 194), 73, 10)
	_cold_spruce(419, 195, 78)
	_cold_spruce(453, 198, 95)
	box(583, 190, 25, 15, Color("9e8378"))
	box(588, 184, 16, 19, Color("b6a49a"))
	box(585, 183, 22, 3, STONE_LIGHT)
	polygon([Vector2(589, 183), Vector2(590, 167), Vector2(596, 163),
		Vector2(601, 167), Vector2(602, 173), Vector2(600, 183)], DARK_METAL)
	draw_circle(Vector2(596, 162), 3.3, DARK_METAL)


func _winter_stage(at: Vector2) -> void:
	var size := Vector2(180, 61)
	var depth := Vector2(25, -13)
	var top: Vector2 = at - Vector2(0, size.y)
	var right: Vector2 = at + Vector2(size.x, 0)
	var top_right: Vector2 = top + Vector2(size.x, 0)
	polygon([top_right, top_right + depth, right + depth, right], Color("49586e"))
	polygon([top, top + depth, top_right + depth, top_right], Color("465366"))
	line([top + depth, top_right + depth], SNOW_TOP, 2.3)
	box(top.x, top.y, size.x, size.y, Color("242c3d"))
	for i: int in 8:
		var x: float = top.x + 9 + i * 23
		line([Vector2(x, top.y + 9), Vector2(x + 12, at.y - 6)],
			Color(0.61, 0.43, 0.76, 0.36), 2.5)
		box(x + 2, top.y + 8, 5, 3, Color("bda3ed"))
	box(top.x + 25, top.y + 17, 130, 37, Color("405379"))
	for i: int in 11:
		var x: float = top.x + 31 + i * 11
		var y: float = top.y + 23 + (i * 23) % 20
		line([Vector2(x - 2, y), Vector2(x + 2, y)], Color("b1cce5"), 1)
		line([Vector2(x, y - 2), Vector2(x, y + 2)], Color("b1cce5"), 1)
	for x: float in [top.x + 17, top.x + 154]:
		box(x, at.y - 29, 10, 26, Color("252735"))
		box(x + 2, at.y - 26, 6, 1, Color("77798a"))
	var mic := at + Vector2(91, -27)
	box(mic.x - 5, at.y - 6, 10, 1.5, DARK_METAL)
	line([Vector2(mic.x, at.y - 5), mic, mic + Vector2(7, -4)], DARK_METAL, 1.7)
	draw_circle(mic + Vector2(7, -4), 1.7, Color("b8afcb"))
	for offset: float in [0.0, 45.0, 90.0, 135.0, 180.0]:
		box(top.x + offset, top.y, 2, size.y, Color("a5b7c6"))
		if offset < size.x:
			polygon([top + Vector2(offset + 3, 26), top + Vector2(offset + 42, 9),
				top + Vector2(offset + 42, 15), top + Vector2(offset + 3, 32)],
				Color(0.65, 0.80, 0.89, 0.16))
	box(top.x, top.y - 1, size.x + 2, 5, Color("a5b7c6"))
	box(at.x - 4, at.y - 3, size.x + 8, 9, Color("c2d0df"))
	box(at.x - 4, at.y + 3, size.x + 8, 2, Color("a16682"))
	for tread: int in 3:
		box(at.x + 70 - tread * 3, at.y + 5 + tread * 2, 37 + tread * 6, 2, Color("8f939e"))


func _upper_lenina() -> void:
	var block: Wall = _wall([Vector2(983, 132), Vector2(1112, 120),
		Vector2(1112, 176), Vector2(983, 188)], 130, 63)
	_facade_band(block, 0, 63, Color("a6a69c"))
	for y: float in [0.0, 7.0, 30.0, 56.0]:
		_ledge(block, y, 2.0, STONE_LIGHT)
	for x: int in range(7, 122, 22):
		_pane(block, x, 13, 10, 12, false, 2)
		_pane(block, x, 35, 10, 14, x % 3 == 0)
	draw_set_transform(Vector2(1073, -4), 0, Vector2(0.64, 0.67))
	_theatre_upper(398)
	_theatre_wing(_wall([Vector2(257, 179), Vector2(539, 184),
		Vector2(539, 252), Vector2(257, 256)], 282, 89))
	draw_set_transform(Vector2.ZERO)
	_planter(Vector2(1171, 179), 159, 14)
	_cold_spruce(1166, 180, 78)
	_cold_spruce(1207, 173, 105)
	_cold_spruce(1252, 171, 89)
	var shelter := Vector2(1261, 174)
	for panel: int in 3:
		var x: float = shelter.x + panel * 37
		box(x, shelter.y - 34, 36, 31, Color(0.42, 0.55, 0.63, 0.56))
		line([Vector2(x + 3, shelter.y - 11), Vector2(x + 30, shelter.y - 28)], Color("8299a5"), 1.1)
		box(x, shelter.y - 37, 2.6, 37, DARK_METAL)
	box(shelter.x + 111, shelter.y - 37, 2.6, 37, DARK_METAL)
	box(shelter.x - 4, shelter.y - 39, 122, 5, DARK_METAL)
	box(shelter.x - 4, shelter.y - 40, 122, 1.4, SNOW_TOP)
	box(shelter.x + 7, shelter.y - 9, 46, 3, Color("aa9481"))


func _glass_crossing(x: float, y: float, width: float, depth: float) -> void:
	var front := Vector2(x - width * 0.54, y)
	var back := Vector2(x + width * 0.30, y - depth)
	var rim: Array[Vector2] = []
	for i: int in 13:
		var f: float = i / 12.0
		rim.append(front + Vector2(f * width, -sin(f * PI) * width * 0.24))
	polygon([front + Vector2(0, 10), front + Vector2(width, 10),
		front + Vector2(width, -2), front + Vector2(0, -2)], Color("82767a"))
	polygon([front + Vector2(width, 10), back + Vector2(width * 0.32, 6),
		back + Vector2(width * 0.32, -5), front + Vector2(width, -2)], Color("635f66"))
	polygon([front + Vector2(width, -2), rim[8], rim[6], back + Vector2(width * 0.23, -18),
		back + Vector2(width * 0.32, -5)], Color("586d76"))
	polygon(rim, Color("6f8691"))
	line([rim[1] + Vector2(1, 1), rim[5] + Vector2(0, 3),
		rim[8] + Vector2(0, 8)], Color("99adb6"), 1.7)
	line(rim, DARK_METAL, 2)
	line([rim[6], back + Vector2(width * 0.21, -19), back + Vector2(width * 0.32, -5)], DARK_METAL, 1.3)
	for i: int in [2, 4, 6, 8, 10]:
		line([rim[i], Vector2(rim[i].x, front.y + 1)], DARK_METAL, 0.9)
	for i: int in range(4, int(width) - 3, 9):
		box(front.x + i, front.y + 2 + (i % 3), 2, 1, Color("ab9390"))
	line([front, front + Vector2(width, 0)], DARK_METAL, 1.2)
	_snow_strip(front + Vector2(-4, 11), front + Vector2(width + 4, 11))


func _iron_railing(from: Vector2, to: Vector2, posts: int, height: float) -> void:
	for rail: float in [height, height * 0.32]:
		line([from - Vector2(0, rail), to - Vector2(0, rail)], DARK_METAL, 1.8)
	for i: int in posts + 1:
		var f: float = float(i) / posts
		var p: Vector2 = from.lerp(to, f)
		line([p, p - Vector2(0, height + (2 if i % 4 == 0 else 0))], DARK_METAL, 1)


func _theatre_wing(wall: Wall) -> void:
	_facade_band(wall, 0, 89, Color("879a93"))
	_facade_band(wall, 72, 17, Color("8c858f"))
	_ledge(wall, 6, 6, STONE_LIGHT)
	_ledge(wall, 23, 3, STONE_LIGHT)
	for i: int in range(12, int(wall.size.x) - 17, 32):
		_pane(wall, i, 36, 17, 34, true, 4)
		_rustication(wall, i - 6, 30, 3, 48)


func _theatre_upper(x: float) -> void:
	var upper: Wall = _wall([Vector2(x - 103, 126), Vector2(x + 103, 124),
		Vector2(x + 103, 210), Vector2(x - 103, 210)], 206, 85)
	_copper_dome(x, 128, 49)
	_facade_band(upper, 0, 85, Color("92a49c"))
	for y: float in [0.0, 8.0, 69.0, 76.0]:
		_ledge(upper, y, 3.0, STONE_LIGHT)
	for i: int in [10, 35, 72, 110, 146, 178, 196]:
		upper.rect(Rect2(i, 12, 5, 57), STONE_LIGHT)
		upper.rect(Rect2(i - 2, 12, 9, 3), STONE_LIGHT.lightened(0.13))
		upper.rect(Rect2(i - 2, 66, 9, 3), STONE_LIGHT)
	for column: int in [45, 83, 121]:
		_pane(upper, column, 31, 21, 33, false, 9)
		upper.shape([Vector2(column + 5, 28), Vector2(column + 11, 22),
			Vector2(column + 15, 28), Vector2(column + 11, 30)], STONE_LIGHT)
	for offset: int in [-128, 128]:
		var center: float = x + offset
		_copper_dome(center, 152, 25)
		var side: Wall = _wall([Vector2(center - 28, 152), Vector2(center + 28, 152),
			Vector2(center + 28, 207), Vector2(center - 28, 207)], 56, 55)
		_facade_band(side, 0, 55, Color("9ca9a2"))
		_ledge(side, 0, 3, STONE_LIGHT)
		_ledge(side, 7, 2, STONE_LIGHT)
		_pane(side, 17, 15, 22, 29, false)
		_rustication(side, 5, 10, 5, 41)
		_rustication(side, 45, 10, 5, 41)
		box(center - 1, 149 - 25.0, 2, 6, DARK_METAL)
	box(x - 18, 109, 36, 17, STONE_LIGHT)
	polygon([Vector2(x - 22, 111), Vector2(x, 102), Vector2(x + 22, 111)], Color("a6afa3"))
	line([Vector2(x - 22, 111), Vector2(x, 102), Vector2(x + 22, 111)], SNOW_TOP, 1.4)
	box(x - 11, 114, 22, 7, Color("839890"))
	box(x - 8, 100, 16, 3, DARK_METAL)
	polygon([Vector2(x - 2, 100), Vector2(x - 4, 90), Vector2(x - 10, 83),
		Vector2(x - 11, 77), Vector2(x - 1, 85), Vector2(x + 10, 78),
		Vector2(x + 6, 88), Vector2(x + 1, 91), Vector2(x + 2, 100)], DARK_METAL)
	draw_circle(Vector2(x, 82), 2.4, DARK_METAL)


func _lenina_theatre_block(width: int) -> void:
	_plaza_paving(width, 228, false)
	_side_street(Vector2(731, 235), Vector2(568, 280), Vector2(1008, 286))
	var x: float = 398
	_theatre_upper(x)
	_theatre_wing(_wall([Vector2(185, 190), Vector2(298, 185),
		Vector2(298, 248), Vector2(185, 251)], 115, 89))
	_theatre_wing(_wall([Vector2(500, 185), Vector2(624, 193),
		Vector2(624, 250), Vector2(500, 248)], 125, 89))
	var portico: Wall = _wall([Vector2(x - 104, 188), Vector2(x + 104, 188),
		Vector2(x + 104, 254), Vector2(x - 104, 254)], 208, 96)
	_facade_band(portico, 0, 96, Color("aea49e"))
	_ledge(portico, 2, 7, STONE_LIGHT)
	_ledge(portico, 18, 5, Color("d3c0ac"))
	for i: int in [24, 84, 144]:
		_frame_shape(portico, Rect2(i - 4, 30, 51, 59), 26, Color("d2c4ab"))
		_frame_shape(portico, Rect2(i, 34, 43, 55), 23, Color("4d4c58"))
		_frame_shape(portico, Rect2(i + 5, 41, 34, 47), 18, Color("747174"))
		_pane(portico, i + 13, 53, 17, 31, i == 84, 3)
		_rustication(portico, i - 16, 25, 9, 64)
	_rustication(portico, 193, 25, 9, 64)
	for i: int in range(9, 205, 9):
		portico.rect(Rect2(i, 23, 3, 4), STONE_EDGE)
	_balcony(portico, 20, -12, 170, 13)
	for step: int in range(5):
		var y: float = 249 + step * 3
		line([Vector2(x - 108 - step * 4, y - 3), Vector2(x - 64, y),
			Vector2(x + 64, y), Vector2(x + 110 + step * 4, y - 3)], STONE_LIGHT.darkened(step * 0.07), 1.8)
	for side: int in [-1, 1]:
		_iron_railing(Vector2(x + side * 88, 247), Vector2(x + side * 114, 261), 4, 13)
	_snow_strip(Vector2(183, 252), Vector2(x - 114, 258))
	_snow_strip(Vector2(x + 116, 258), Vector2(625, 250))
	polygon([Vector2(643, 241), Vector2(784, 215), Vector2(973, 217),
		Vector2(973, 283), Vector2(829, 264), Vector2(694, 267)], Color("9aa2a9"))
	line([Vector2(666, 253), Vector2(757, 237), Vector2(870, 231),
		Vector2(964, 249)], Color("bdafb0"), 8)
	_iron_railing(Vector2(659, 268), Vector2(829, 263), 29, 12)
	_iron_railing(Vector2(829, 263), Vector2(973, 284), 21, 11)


func _cold_spruce(x: float, base_y: float, height: float) -> void:
	box(x - 1.4, base_y - 17, 3, 17, Color("565057"))
	for i: int in range(4, -1, -1):
		var top: float = base_y - height + i * height * 0.14
		var span: float = height * (0.084 + i * 0.029)
		var down: float = height * (0.29 + i * 0.017)
		polygon([Vector2(x, top), Vector2(x + span * 0.72, top + down * 0.8),
			Vector2(x + span, top + down), Vector2(x - span * 0.12, top + down * 0.89),
			Vector2(x - span, top + down)], Color("314d4f").lightened((4 - i) * 0.044))
		line([Vector2(x, top + 2), Vector2(x - span * 0.77, top + down - 2)], Color("a7b2b5"), 1.1)
