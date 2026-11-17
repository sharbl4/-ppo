extends "res://levels/story/neftyaniki_street_art.gd"

const ULK1_MIRA: Texture2D = preload("res://assets/sprites/neftyaniki/ulk1_mira.svg")
const OMGTU_MIRA: Texture2D = preload("res://assets/sprites/neftyaniki/omgtu_mira.svg")
const CAMPUS_SOIL := Color("a6aea0")
const CAMPUS_PAVEMENT := Color("b1a8a3")
const CAMPUS_FENCE := Color("4d5b57")


func _campus_mira_ground() -> void:
	var w: int = chapter.WIDTHS[chapter.place]
	band(218, 271, CAMPUS_SOIL)
	band(267, 296, CAMPUS_PAVEMENT)
	band(267, 269, Color("d8d8ce"))
	band(292, 297, Color("bfc6c5"))
	band(296, 298, Color("e3e6df"))
	for x: int in range(0, w, 33):
		box(x, 294, 1, 3, Color("8c9694"))
		box(x + 3, 278 + x % 11, 7, 1, Color("9e9993"))
	for x: int in range(4, w, 51):
		var at: float = 231 + x % 27
		polygon([Vector2(x, at), Vector2(x + 9, at - 3), Vector2(x + 29, at - 3),
			Vector2(x + 41, at), Vector2(x + 34, at + 3), Vector2(x + 5, at + 3)], Color("d8e0d9"))


func _campus_path(x: float, end: float, near_width: float, far_width: float,
		far_y: float = 214, near_y: float = 270) -> void:
	polygon([Vector2(end - far_width, far_y), Vector2(end + far_width, far_y),
		Vector2(x + near_width, near_y), Vector2(x - near_width, near_y)], Color("8f9695"))
	line([Vector2(end - far_width, far_y), Vector2(x - near_width, near_y)], SNOW, 2)
	line([Vector2(end + far_width, far_y), Vector2(x + near_width, near_y)], Color("c5ceca"), 2)


func _campus_fence(left: int, right: int, base: float = 254) -> void:
	if right <= left:
		return
	box(left, base - 15, right - left, 1, CAMPUS_FENCE)
	box(left, base - 3, right - left, 1, Color("6b7569"))
	for x: int in range(left, right + 1, 4):
		box(x, base - 16, 1, 16, CAMPUS_FENCE)
	for x: int in range(left, right + 1, 24):
		box(x, base - 18, 2, 18, Color("44534f"))


func _mira_curb_rail(left: int, right: int) -> void:
	var tint := Color("d5d8cf")
	box(left, 282, right - left, 1, Color("98a3a1"))
	box(left, 283, right - left, 1, tint)
	for x: int in range(left, right, 21):
		var end: int = mini(x + 21, right)
		box(x, 281, 1, 16, tint)
		line([Vector2(x + 1, 285), Vector2(end, 295)], tint)
		line([Vector2(x + 1, 295), Vector2(end, 285)], tint)
	box(right, 281, 1, 16, tint)


func _campus_grove(left: int, right: int, seed: int) -> void:
	for i: int in range(left, right, 20):
		var x: float = i + (i + seed) % 13
		if (i + seed) % 9 <= 3:
			_spruce(x, 246 + i % 8, 48 + (i + seed) % 52)
		else:
			_campus_birch(x, 252 + i % 7, 61 + (i * 7 + seed) % 43, -1 if i % 3 == 0 else 1)
	for i: int in range(left + 7, right, 24):
		var h: float = 6 + (i + seed) % 11
		polygon([Vector2(i - 7, 254), Vector2(i - 6, 252 - h * 0.5), Vector2(i, 253 - h),
			Vector2(i + 8, 248 - h * 0.5), Vector2(i + 16, 254)], Color("748477"))
		line([Vector2(i - 6, 252 - h * 0.5), Vector2(i, 253 - h), Vector2(i + 8, 248 - h * 0.5)],
			Color("bcc8bd"))


func _campus_birch(x: float, y: float, h: float, lean: int) -> void:
	var trunk := Color("858983")
	line([Vector2(x, y), Vector2(x + lean * 3, y - 0.51 * h),
		Vector2(x + lean * 9, y - h)], trunk, 3)
	line([Vector2(x - 1, y - 1), Vector2(x + lean * 3 - 1, y - 0.51 * h)], Color("d4d7c8"), 1)
	for i: int in 5:
		var yy: float = y - h * (0.43 + i * 0.10)
		var side: int = -lean if i % 2 == 0 else lean
		var ox: float = x + lean * (3 + i)
		var tip := Vector2(ox + side * (16 - i), yy - 10 - (i % 3) * 2)
		line([Vector2(ox, yy), tip, tip + Vector2(side * 4, -10)], trunk)
		line([tip, tip + Vector2(side * 7, -3)], Color("9a9c92"))
		line([tip, tip + Vector2(-side * 3, -8)], Color("9a9c92"))
	for i: int in 4:
		box(x + lean * floorf(i * 0.75) - 1, y - 4 - i * 8, 2, 1, Color("777e77"))


func _mira_line(w: int, poles: Array[int]) -> void:
	for x: int in poles:
		box(x - 2, 93, 4, 184, Color("858b85"))
		box(x - 2, 93, 1, 181, Color("bab5a6"))
		box(x - 4, 273, 9, 4, Color("caccc0"))
		for yy: int in [105, 117, 131]:
			box(x - 5, yy, 10, 2, Color("626d70"))
	for height: int in [105, 111, 120, 127]:
		line([Vector2(0, height), Vector2(w * 0.36, height + 8), Vector2(w * 0.68, height + 5),
			Vector2(w, height + 1)], Color("687d89"), 1)


func _mira_stop(x: float, y: float) -> void:
	box(x, y - 34, 2, 34, Color("777f81"))
	box(x - 5, y - 38, 12, 15, Color("315e7e"))
	box(x - 4, y - 37, 10, 11, SNOW)
	box(x - 2, y - 34, 6, 4, Color("3a5868"))
	box(x - 1, y - 30, 1, 1, Color("3a5868"))
	box(x + 3, y - 30, 1, 1, Color("3a5868"))


func _ulk8_from_mira(x: float, y: float, s: float) -> void:
	# A narrow end wall and a foreshortened wing, beyond the driveway.
	polygon([Vector2(x - 64 * s, y), Vector2(x - 64 * s, y - 61 * s),
		Vector2(x, y - 112 * s), Vector2(x, y - 5 * s)], Color("a86750"))
	for row: int in 6:
		var ay: float = y - (99 - row * 14) * s
		var by: float = y - (55 - row * 8) * s
		polygon([Vector2(x, ay), Vector2(x - 62 * s, by), Vector2(x - 62 * s, by + 3 * s),
			Vector2(x, ay + 5 * s)], Color("68818a"))
	box(x, y - 112 * s, 48 * s, 107 * s, Color("b97659"))
	box(x + 2 * s, y - 112 * s, 46 * s, 2.5 * s, SNOW)
	for row: int in 7:
		box(x + 19 * s, y - (102 - row * 13) * s, 8 * s, 10 * s, Color("557582"))
		box(x + 21 * s, y - (102 - row * 13) * s, s, 10 * s, Color("b3bcb2"))
	for row: int in 4:
		box(x + 31 * s, y - (88 - row * 18) * s, 17 * s, 3 * s, Color("c49155"))


func _ulk6_from_mira(x: float) -> void:
	# The facade recedes along Engineers Boulevard, with a mosaic on the near end.
	polygon([Vector2(x, 166), Vector2(x + 119, 139), Vector2(x + 119, 216),
		Vector2(x, 221)], Color("a99586"))
	line([Vector2(x, 166), Vector2(x + 119, 139)], SNOW, 2)
	for i: int in 6:
		var u: float = x + 6 + i * 17
		var top: float = 171 - i * 3.6
		box(u, top, 12, 24, Color("c0b6a0"))
		box(u + 1, top + 1, 10, 22, Color("71858b"))
		box(u + 5, top + 1, 1, 22, Color("b3beba"))
	box(x + 115, 135, 73, 83, Color("c3b4a2"))
	box(x + 115, 133, 74, 3, SNOW)
	box(x + 125, 142, 54, 65, Color("9f7668"))
	for i: int in 3:
		var m: float = x + 131 + i * 13
		var y: float = 151 + i % 2 * 7
		polygon([Vector2(m, y + 42), Vector2(m + 1, y + 12),
			Vector2(m + 9, y + 4), Vector2(m + 13, y + 13),
			Vector2(m + 9, y + 33), Vector2(m + 13, y + 47)], Color("bd9681"))
		box(m + 4, y, 6, 8, Color("c7a48d"))
		line([Vector2(m + 3, y + 30), Vector2(m + 10, y + 14),
			Vector2(m + 14, y + 16)], Color("805e56"), 2)
