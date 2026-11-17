extends "res://levels/story/chkalovsk_view.gd"

const PALACE: Texture2D = preload("res://assets/sprites/neftyaniki/maluntsev.svg")
const STALINKA: Texture2D = preload("res://assets/sprites/neftyaniki/mira_stalinka.svg")
const LICKEVICHA: Texture2D = preload("res://assets/sprites/neftyaniki/litskevicha.svg")
const BELYASHI: Texture2D = preload("res://assets/sprites/neftyaniki/belyashi.svg")
const PANEL_HOUSE: Texture2D = preload("res://assets/sprites/neftyaniki/five_storey_panel.svg")
const RENOVATED_PANEL_HOUSE: Texture2D = preload("res://assets/sprites/neftyaniki/five_storey_panel_renovated.svg")
const BRICK_HOUSE: Texture2D = preload("res://assets/sprites/neftyaniki/five_storey_brick.svg")
const RED_BRICK_HOUSE: Texture2D = preload("res://assets/sprites/neftyaniki/five_storey_brick_red.svg")
const FAR_ROAD_ASPHALT := Color("5a6a76")
const FAR_ROAD_CURB: float = 247.0


func _five_storey(asset: Texture2D, x: float, base: float, width: float, depth: float = 1.0,
		tint: Color = Color.WHITE) -> void:
	var height: float = roundf(asset.get_height() * depth)
	draw_texture_rect(asset, Rect2(x, base - height, width, height), false, tint)


func _housing(x: float, y: float, floors: int, bays: int, plaster: Color) -> void:
	var top: float = y - floors * 16 - 12
	var w: float = bays * 20 + 12
	box(x + 3, top, w + 9, y - top, plaster.darkened(0.18))
	box(x, top, w, y - top, plaster)
	box(x - 3, top - 3, w + 14, 3, SNOW)
	for bay: int in bays:
		var bx: float = x + 8 + bay * 20
		if bay % 4 == 1:
			box(bx - 3, top + 2, 16, y - top - 2, plaster.darkened(0.15))
		for row: int in floors:
			var wy: float = top + 7 + row * 16
			box(bx, wy, 10, 10, Color("deddd0"))
			var warm: bool = (bay * 13 + row * 5 + int(x)) % 14 < 2
			box(bx + 1, wy + 1, 8, 7, Color("b59b6c") if warm else Color("5a7781"))
			box(bx + 5, wy + 1, 1, 7, Color("deddd0"))
			if row > 0 and (bay % 4 == 2 or bay % 4 == 3):
				box(bx - 2, wy + 7, 14, 4, Color("a2aaa3"))
				box(bx - 2, wy + 7, 14, 1, SNOW)


func _light_pole(x: float, bottom: float, height: float) -> void:
	box(x - 1, bottom - height, 2, height, Color("627680"))
	line([Vector2(x, bottom - height), Vector2(x + 8, bottom - height - 8),
		Vector2(x + 15, bottom - height - 8)], Color("627680"), 2)
	box(x + 12, bottom - height - 8, 8, 3, Color("465960"))


func _wires(w: int, y: float) -> void:
	for x: int in range(58, w, 226):
		_light_pole(x, 246, 97)
	for dy: int in [0, 5]:
		line([Vector2(0, y + dy), Vector2(w * 0.44, y + 10 + dy), Vector2(w, y + 5 + dy)],
			Color("6e818b"), 0.8)
	for x: int in range(64, w, 66):
		box(x, y + (8 if x > w * 0.22 else 5), 1, 4, Color("697b82"))


func _walkway(left: float, right: float, top: float, supports: Array[float], orange: bool = false) -> void:
	var w: float = right - left
	var wall: Color = Color("ac704c") if orange else Color("a19c8e")
	box(left, top + 1, w, 26, wall)
	box(left, top + 6, w, 13, Color("587683"))
	box(left, top + 21, w, 4, wall.darkened(0.25))
	box(left - 1, top, w + 2, 2, SNOW)
	box(left, top + 26, w, 3, Color("deddd4"))
	for x: int in range(int(left + 6), int(right), 11):
		box(x, top + 6, 1, 13, Color("bac3ba"))
	for x: float in supports:
		box(x, top + 28, 5, 254 - top - 28, Color("d0d5d0"))
		box(x + 4, top + 29, 2, 254 - top - 29, Color("9ea9a9"))
		box(x - 3, 254, 12, 2, SNOW)


func _spruce(x: float, base: float, height: float) -> void:
	box(x - 2, base - height * 0.29, 4, height * 0.29, Color("6d6960"))
	for i: int in 5:
		var top: float = base - height + i * height * 0.149
		var half: float = height * (0.09 + i * 0.046)
		polygon([Vector2(x, top), Vector2(x + half, top + height * 0.31),
			Vector2(x + half * 0.4, top + height * 0.28), Vector2(x, top + height * 0.34),
			Vector2(x - half, top + height * 0.31)], Color("4a6862").darkened(i * 0.022))
		line([Vector2(x - half * 0.81, top + height * 0.27), Vector2(x - half * 0.3, top + height * 0.22),
			Vector2(x, top + height * 0.26), Vector2(x + half * 0.72, top + height * 0.26)], Color("ccd8d8"), 1)


func _island(x: float, y: float, w: float) -> void:
	polygon([Vector2(x, y), Vector2(x + 17, y - 9), Vector2(x + w - 15, y - 9),
		Vector2(x + w, y), Vector2(x + w - 8, y + 5), Vector2(x + 7, y + 6)], Color("87999d"))
	polygon([Vector2(x + 2, y - 1), Vector2(x + 17, y - 9), Vector2(x + w - 15, y - 9),
		Vector2(x + w - 3, y - 1)], SNOW)
	for i: int in range(15, int(w - 10), 23):
		box(x + i, y - 6 + i % 5, 7, 1, ICE)


func _snow_haze(w: float, t: float) -> void:
	for i: int in 27:
		var x: float = fposmod(i * 47.3 - t * (4.2 + i % 4), w)
		var y: float = fposmod(i * 29.0 + t * (9.0 + i % 7), 277.0)
		box(roundf(x), roundf(y), 1 + i % 2, 1, Color(0.96, 0.97, 0.99, 0.41))


func _winter_clouds(w: int) -> void:
	var tint := Color(0.86, 0.91, 0.94, 0.23)
	for x: int in range(-66, w, 336):
		var y: float = 49 + posmod(x * 7, 43)
		polygon([Vector2(x, y + 7), Vector2(x + 55, y + 5), Vector2(x + 77, y),
			Vector2(x + 130, y + 1), Vector2(x + 149, y + 5), Vector2(x + 193, y + 6),
			Vector2(x + 172, y + 9), Vector2(x + 45, y + 10)], tint)


func _sky_flock(w: int, t: float, seed: int, camera_x: float) -> void:
	var span: float = w + 220.0
	var sway: float = sin(t * 0.95 + seed)
	var start: float = fposmod(t * 27.0 + seed * 97.0, span)
	var base: float = 69.0 + (seed % 3) * 9 + sway * 4.0
	var shade := Color(0.22, 0.31, 0.35, 0.72)
	for i: int in 4:
		var x: float = fposmod(start - i * 11.0, span) - 105.0
		if absf(x - camera_x) > 800.0:
			continue
		var wing: float = roundf(sin(t * 9.0 - i * 1.4) * 2.0)
		var y: float = base + [0.0, 4.0, -2.0, 7.0][i]
		var p := Vector2(roundf(x), roundf(y))
		line([p + Vector2(-4, -wing), p, p + Vector2(3, -wing)], shade)


func _street_steam(x: float, base: float, t: float, strength: float = 1.0) -> void:
	box(x - 3, base - 1, 6, 2, Color("768b8e"))
	for i: int in 4:
		var age: float = fposmod(t * 0.54 + i * 0.25 + x * 0.013, 1.0)
		var drift: float = age * age * 13.0 + sin(age * TAU) * 1.8
		var p := Vector2(roundf(x + drift), roundf(base - age * 23.0))
		var alpha: float = sin(age * PI) * strength
		box(p.x - 2, p.y, 4 + floorf(age * 7.0), 2, Color(0.91, 0.95, 0.96, 0.27 * alpha))
		box(p.x, p.y - 1, 3 + floorf(age * 5.0), 1, Color(0.93, 0.96, 0.97, 0.36 * alpha))


## Draw only up to the main road, preserving the lane markings beyond the mouth.
func _road_join(far: Vector2, near: Vector2, far_half: float, near_half: float,
		asphalt: Color, crossing: bool = false) -> void:
	var left: Array[Vector2] = _road_edge(far, near, far_half, near_half, -1.0)
	var right: Array[Vector2] = _road_edge(far, near, far_half, near_half, 1.0)
	var surface := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in left.size():
		surface.append(left[i])
		colors.append(_join_tone(asphalt, left[i].y, far.y, near.y))
	for i: int in range(right.size() - 1, -1, -1):
		surface.append(right[i])
		colors.append(_join_tone(asphalt, right[i].y, far.y, near.y))
	draw_polygon(surface, colors)
	var curb: Color = Color("bac7c9")
	for bank: Array in [left, right]:
		line(bank, asphalt.darkened(0.18), 3)
		line(bank, curb, 1)
	if crossing:
		# Follow the lane width at both ends of the zebra, including its bend.
		for i: int in 6:
			var a: float = 0.18 + i * 0.116
			var b: float = a + 0.068
			polygon([left[5].lerp(right[5], a), left[5].lerp(right[5], b),
				left[6].lerp(right[6], b), left[6].lerp(right[6], a)], Color("c5cdca"))


func _road_edge(far: Vector2, near: Vector2, far_half: float, near_half: float,
		side: float) -> Array[Vector2]:
	var start: Vector2 = far + Vector2(side * far_half, 0.0)
	var finish: Vector2 = near + Vector2(side * near_half, 0.0)
	var drift: float = near.x - far.x
	var rise: float = near.y - far.y
	var middle: Vector2 = start + Vector2(drift * 0.28, rise * 0.53)
	# The final segment is tangent to the main curb, including on diagonal ramps.
	var flare: float = (near_half - far_half) * 0.50
	var turnout: Vector2 = finish - Vector2(drift * 0.48 + side * flare, 0.0)
	var edge: Array[Vector2] = []
	for i: int in 9:
		var t: float = i / 8.0
		edge.append(start.bezier_interpolate(middle, turnout, finish, t))
	return edge


func _join_tone(asphalt: Color, y: float, far: float, near: float) -> Color:
	var depth: float = (y - far) / (near - far)
	return asphalt.lightened(0.15 * (1.0 - smoothstep(0.0, 0.93, depth)))


func _crosswalk(x: float, y: float = 249.0) -> void:
	for dx: int in range(0, 35, 7):
		polygon([Vector2(x + dx, y), Vector2(x + dx + 4, y), Vector2(x + dx + 9, y + 27),
			Vector2(x + dx + 4, y + 27)], Color("cbd6d7"))
	box(x + 39, y - 14, 2, 22, Color("697982"))
	box(x + 34, y - 15, 12, 11, SNOW)
	box(x + 35, y - 14, 10, 9, Color("32688b"))
	polygon([Vector2(x + 36, y - 6), Vector2(x + 40, y - 13), Vector2(x + 44, y - 6)], SNOW)


func _fence_street(x: float, y: float, width: int) -> void:
	box(x, y - 11, width, 2, Color("667b83"))
	box(x, y - 2, width, 1, Color("758991"))
	for dx: int in range(0, width, 13):
		box(x + dx, y - 12, 1, 13, Color("667b83"))
