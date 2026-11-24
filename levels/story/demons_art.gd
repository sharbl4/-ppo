extends "res://levels/story/white_nights_art.gd"

const CEMENT := Color("a8b3bf")
const RIVER_DARK := Color("394a69")
const COLD_GLASS := Color("456276")
const TILE := Color("92878e")
const ACCENT_RED := Color("b05455")
const LIGHT := Color("e8d8b8")
const WHITE_PAINT := Color("e5e3de")
const ASPHALT := Color("555e70")


func _draw() -> void:
	if actors:
		_draw_live()
		return
	var width: int = chapter.WIDTHS[chapter.place]
	match chapter.place:
		chapter.Place.STATION: _station_plaza(width)
		chapter.Place.HALL: _hall(width)
		chapter.Place.PLATFORM: _platform(width)
		chapter.Place.GATE: _station_gate(width)
		chapter.Place.RIVER: _river_walk(width)
		chapter.Place.BRIDGE: _bridge(width)
		chapter.Place.KIROVSK: _kirovsk(width)
		chapter.Place.ARENA: _arena_approach(width)
		chapter.Place.FOYER: _arena_foyer(width)
		chapter.Place.RIDE: _ride_cabin()


func _draw_live() -> void:
	match chapter.place:
		chapter.Place.STATION:
			_station_people()
			if chapter.reaching_ticket:
				_look_for_ticket()
		chapter.Place.HALL:
			_departure_board(468, 142)
			_coat_walker(725 + sin(chapter.clock * 0.5) * 83, 279, Color("5d566a"), chapter.clock)
			if chapter.photo_visible:
				_found_photo()
		chapter.Place.PLATFORM:
			_departure_board(352, 111)
			_reader_live()
		chapter.Place.GATE:
			_shoveler()
		chapter.Place.RIVER:
			var x: float = chapter.ball_x
			var mounted: float = chapter.BALL_MOUNT - chapter.BALL_RADIUS
			var y: float = lerpf(mounted, chapter.FLOOR - chapter.BALL_RADIUS, chapter.ball_drop)
			if chapter.ball_finished:
				y += 4
			_derzhava(Vector2(x, y), chapter.BALL_RADIUS, (x - chapter.BALL_PEDESTAL) / chapter.BALL_RADIUS)
		chapter.Place.BRIDGE:
			_bridge_motion()
		chapter.Place.KIROVSK:
			_yard_people()
		chapter.Place.ARENA:
			var at: float = chapter.ARENA_DOOR - 44
			_captain(at, 288)
			box(at - 11, 246, 27, 43, Color(0.48, 0.62, 0.76, 0.20))
			line([Vector2(at - 11, 249), Vector2(at - 1, 263)], Color(0.79, 0.81, 0.85, 0.45), 1.5)
			line([Vector2(at + 13, 246), Vector2(at + 13, 289)], Color("5b6474"), 1.5)
		chapter.Place.RIDE:
			_ride_view(chapter.ride_caption)
			return
	for mark: Vector2 in chapter.prints:
		_ellipse(mark, Vector2(7, 2), Color("72829a"))
	if chapter.place not in [chapter.Place.HALL, chapter.Place.PLATFORM, chapter.Place.FOYER]:
		_snowfall()


func _hall(width: int) -> void:
	backdrop(Color("e2d8cb"))
	band(0, 124, Color("b3b0b0"))
	for x: int in range(-110, width + 70, 165):
		polygon([Vector2(x, 0), Vector2(x + 25, 0), Vector2(x + 78, 128),
			Vector2(x + 60, 128)], Color("99999e"))
		polygon([Vector2(x + 25, 0), Vector2(x + 44, 0), Vector2(x + 79, 118),
			Vector2(x + 78, 128)], Color("d0c8ba"))
		_pendant(x + 124, 103)
	band(116, 121, Color("f1e5d3"))
	band(122, 129, Color("a29991"))
	band(129, 242, Color("e4dacd"))
	band(232, 274, Color("b5a297"))
	band(263, 277, Color("8f7568"))
	for x: int in [7, 173, 532, 672, 770]:
		_arched_shape(x, 139, 63, 120, 26, Color("a09185"))
		_arched_shape(x + 4, 143, 55, 110, 23, Color("b4ced6"))
		box(x + 29, 164, 4, 88, Color("839598"))
		box(x + 6, 205, 53, 3, Color("8e999a"))
		polygon([Vector2(x + 7, 165), Vector2(x + 19, 151), Vector2(x + 45, 155),
			Vector2(x + 56, 167), Vector2(x + 50, 189), Vector2(x + 42, 179),
			Vector2(x + 30, 183), Vector2(x + 19, 173), Vector2(x + 8, 193)], Color("6e9a91"))
	for x: int in [76, 244, 376, 520, 617, 753, 853, 969]:
		box(x, 128, 12, 139, Color("b1a7a1"))
		box(x, 131, 8, 135, Color("e5d9cc"))
		box(x - 3, 153, 18, 5, Color("f1e3cf"))
		box(x - 4, 219, 20, 4, Color("ddc5b1"))
		box(x - 3, 260, 18, 7, Color("9a8075"))
	_polished_floor(width)
	_station_vestibule()
	_glazed_door(870, 175, 82, 102, "К ПЕРРОНУ →")
	_counter(258, "БЮРО НАХОДОК")
	for x: int in [413, 551, 685, 765]:
		_seats(x, 277)
	_box_luggage(470, 278)


func _station_vestibule() -> void:
	box(0, 130, 166, 146, Color("88949c"))
	box(0, 124, 166, 9, Color("747f88"))
	_glazed_door(12, 171, 66, 104, "ПЛОЩАДЬ")
	_glazed_door(87, 177, 62, 98, "← ВЫХОД")
	box(153, 126, 13, 150, Color("86888e"))
	box(156, 126, 19, 150, Color("b8ada4"))
	box(159, 126, 6, 151, LIGHT)
	polygon([Vector2(0, 277), Vector2(167, 277), Vector2(180, 294), Vector2(0, 294)], Color("777d89"))
	line([Vector2(171, 278), Vector2(181, 295)], CEMENT, 2)


func _pendant(x: float, y: float) -> void:
	line([Vector2(x - 11, y), Vector2(x, y - 25), Vector2(x + 11, y)], Color("9b835f"))
	_ellipse(Vector2(x, y + 4), Vector2(23, 11), LIGHT)
	box(x - 13, y - 1, 26, 2, Color("b8a17f"))
	_glow_at(x, y, 24)


func _polished_floor(width: int) -> void:
	band(276, 364, Color("726a73"))
	band(295, 302, Color("c0ad9e"))
	band(302, 319, Color("8e8182"))
	band(339, 349, Color("504b59"))
	for x: int in range(0, width, 64):
		line([Vector2(x, 277), Vector2(x - 23, 364)], Color("a49996"))
		polygon([Vector2(x, 312), Vector2(x + 19, 318), Vector2(x, 326),
			Vector2(x - 19, 318)], Color("bcb0a3"))
		polygon([Vector2(x, 314), Vector2(x + 13, 318), Vector2(x, 323),
			Vector2(x - 13, 318)], Color("514f5b"))


func _seats(x: float, y: float) -> void:
	_ellipse(Vector2(x + 28, y), Vector2(70, 6), Color("5a5661"))
	for i: int in 3:
		var px: float = x + i * 18
		box(px, y - 24, 16, 17, Color("8f939b"))
		box(px + 1, y - 23, 14, 12, Color("c1c0ba"))
		for n: int in 3:
			box(px + 4, y - 21 + n * 3, 8, 1, Color("aaa5a2"))
		box(px - 1, y - 9, 18, 3, Color("d4cdc3"))
		box(px + 1, y - 6, 2, 6, Color("bdb3ae"))
		box(px + 13, y - 6, 2, 6, Color("bdb3ae"))


func _box_luggage(x: float, y: float) -> void:
	box(x - 7, y - 16, 15, 16, Color("51434e"))
	box(x - 4, y - 20, 9, 5, Color("756b71"))
	box(x - 5, y - 15, 2, 14, Color("8a6762"))


func _glazed_door(x: float, y: float, w: float, h: float, sign: String) -> void:
	box(x - 6, y - 5, w + 12, h + 5, Color("97877b"))
	box(x, y, w, h, STREET_INK)
	box(x + 3, y + 4, w - 6, h - 5, COLD_GLASS)
	for i: int in 2:
		var slot: float = x + 4 + (w - 7) * i / 2.0
		box(slot, y + 5, (w - 16) / 2, h - 9, Color("607a88"))
		line([Vector2(slot + 6, y + 12), Vector2(slot + 6, y + h - 15)], Color("8b9da5"))
		box(slot + 9, y + h * 0.63, 13, 2, LIGHT)
	box(x - 4, y - 20, w + 8, 15, Color("384963"))
	sign_text(sign, Rect2(x - 4, y - 20, w + 8, 15), 8, WHITE_PAINT)


func _counter(x: float, caption: String) -> void:
	box(x - 7, 191, 115, 85, Color("8b7569"))
	box(x, 204, 101, 46, Color("6c5754"))
	box(x + 5, 209, 91, 34, Color("d8bf9b"))
	for i: int in 5:
		box(x + 10 + i * 17, 215, 11, 3, Color("b39c86"))
	_coat_walker(x + 55, 260, Color("5b6973"), 0)
	box(x + 2, 207, 98, 37, Color(0.53, 0.75, 0.78, 0.16))
	box(x + 55, 205, 2, 38, LIGHT)
	box(x - 4, 243, 109, 6, LIGHT)
	box(x + 1, 182, 100, 17, Color("3b505e"))
	sign_text(caption, Rect2(x, 182, 102, 17), 8, LIGHT)


func _departure_board(x: float, y: float) -> void:
	box(x - 4, y - 4, 154, 59, Color("3a424a"))
	box(x, y, 146, 50, Color("222c31"))
	box(x + 4, y + 15, 138, 1, Color("596b68"))
	sign_text("ОТПРАВЛЕНИЕ     ПУТЬ", Rect2(x, y, 146, 16), 8, LIGHT)
	var dest: String = "ОМСК" if chapter.ticket_scanned else "С.-ПЕТЕРБУРГ"
	sign_text("%s   %s     1" % [chapter.departure_time(), dest], Rect2(x, y + 18, 146, 15), 9, Color("92dba3"))
	sign_text("ВРЕМЯ ИЗМЕНЕНО" if chapter.delayed_minutes > 0 else "ИДЁТ ПОСАДКА",
		Rect2(x, y + 34, 146, 14), 8, Color("fdac78"))


func _platform(width: int) -> void:
	_evening(width)
	var wall := Wall.new(self, [Vector2(0, 105), Vector2(386, 197), Vector2(386, 250), Vector2(0, 285)], Vector2(420, 145))
	wall.rect(Rect2(0, 0, 420, 145), Color("6c9caa"))
	wall.rect(Rect2(0, 0, 420, 10), WHITE_PAINT)
	wall.rect(Rect2(0, 42, 420, 6), Color("bac9cb"))
	wall.rect(Rect2(0, 131, 420, 14), STREET_INK)
	for x: int in range(9, 414, 34):
		wall.rect(Rect2(x, 53, 8, 80), Color("a4babb"))
		for y: int in [19, 61, 98]:
			wall.rect(Rect2(x + 13, y, 16, 25), Color("78939e"))
			wall.rect(Rect2(x + 15, y + 2, 12, 21), COLD_GLASS if x % 3 != 0 else Color("c9ae8e"))
			wall.rect(Rect2(x + 19, y + 2, 2, 21), Color("8d969f"))
	polygon([Vector2(376, 236), Vector2(973, 171), Vector2(973, 273), Vector2(389, 253)], Color("30394d"))
	for x: int in [396, 566, 737, 908]:
		_train_car(x, lerpf(203, 174, (x - 390) / 520.0))
	_winter_paving(width, 272)
	var edge: Array[Vector2] = [Vector2(362, 273), Vector2(width, 273), Vector2(width, 281),
		Vector2(462, 278)]
	polygon(edge, Color("c4ac76"))
	for x: int in range(425, width, 23):
		box(x, 276, 13, 1, Color("eee0a8"))
	for x: int in [360, 502, 744, 927]:
		box(x - 2, 215, 4, 58, COLD_GLASS)
		line([Vector2(x, 215), Vector2(x + 16, 208), Vector2(x + 49, 208)], STREET_INK)
		line([Vector2(x + 25, 208), Vector2(x + 25, 218)], STREET_INK)
	line([Vector2(335, 199), Vector2(973, 195)], Color("626a80"), 1)
	_glazed_door(70, 208, 64, 66, "← В ЗАЛ")
	_scan_stand(chapter.READER)


func _train_car(x: float, y: float) -> void:
	polygon([Vector2(x, 255), Vector2(x, y + 8), Vector2(x + 7, y),
		Vector2(x + 151, y), Vector2(x + 164, y + 5), Vector2(x + 164, 254)], Color("a8b4bf"))
	box(x + 1, y + 10, 162, 3, Color("d4dde2"))
	box(x + 3, 244, 159, 6, ACCENT_RED)
	box(x + 3, 251, 160, 8, Color("515c70"))
	for i: int in 6:
		var xx: float = x + 12 + i * 21
		box(xx, y + 19, 15, 19, Color("cdd3d5"))
		box(xx + 1, y + 20, 13, 17, Color("576d7d") if i % 3 == 0 else Color("b9a88a"))
		box(xx + 5, y + 22, 1, 13, Color("7b858a"))
		for groove: int in [226, 232, 238]:
			box(xx - 3, groove, 21, 1, Color("86939d"))
	box(x + 144, y + 17, 14, 48, Color("637487"))
	box(x + 147, y + 21, 8, 21, Color("9bafba"))
	box(x + 144, y + 45, 8, 2, Color("c1c0be"))


func _scan_stand(x: float) -> void:
	box(x - 11, 257, 22, 38, Color("b0bac1"))
	box(x - 10, 257, 5, 37, Color("d4dbe0"))
	box(x + 5, 257, 7, 38, Color("6c7789"))
	box(x - 10, 257, 21, 9, STREET_INK)
	box(x - 8, 259, 16, 3, Color("9edcb6"))
	box(x - 30, 236, 60, 17, STREET_INK)
	sign_text("БИЛЕТ", Rect2(x - 30, 236, 60, 17), 8, WHITE_PAINT)


func _reader_live() -> void:
	if not chapter.ticket_scanned:
		return
	var x: float = chapter.READER
	box(x - 62, 170, 124, 60, Color("253541"))
	box(x - 59, 173, 118, 54, Color("344951"))
	sign_text("СКАНЕР БИЛЕТОВ", Rect2(x - 60, 174, 120, 16), 8, CEMENT)
	sign_text("ОМСК", Rect2(x - 57, 188, 114, 23), 14, Color("efb384"))
	sign_text("ВАГОН %s   МЕСТО %s" % [chapter.CARRIAGE, chapter.SEAT],
		Rect2(x - 60, 210, 120, 13), 8, Color("9bd4b3"))
	if chapter.ticket_visible:
		var cx: float = chapter.camera.get_screen_center_position().x - 84
		_paper_ticket(cx, 134)


func _paper_ticket(x: float, y: float) -> void:
	box(x - 111, y - 5, 222, 94, Color("272e3f"))
	polygon([Vector2(x - 107, y), Vector2(x + 108, y + 1),
		Vector2(x + 107, y + 85), Vector2(x + 3, y + 85), Vector2(x, y + 81),
		Vector2(x - 4, y + 85), Vector2(x - 107, y + 84)], Color("eee0c2"))
	box(x - 101, y + 4, 202, 15, Color("b97d73"))
	sign_text("ПОСАДОЧНЫЙ БИЛЕТ", Rect2(x - 99, y + 5, 198, 13), 9, WHITE_PAINT)
	sign_text("ОМСК → " + chapter.ticket_text, Rect2(x - 102, y + 27, 204, 23), 11, STREET_INK)
	sign_text("ВАГОН " + chapter.CARRIAGE, Rect2(x - 100, y + 61, 77, 12), 8, STREET_INK)
	sign_text("МЕСТО " + chapter.SEAT, Rect2(x - 28, y + 61, 73, 12), 8, STREET_INK)
	for i: int in 19:
		box(x + 49 + i * 2.65, y + 57, 1 + i % 2, 20, Color("75696e"))
	line([Vector2(x, y), Vector2(x - 2, y + 30), Vector2(x + 1, y + 59),
		Vector2(x, y + 82)], Color(0.58, 0.43, 0.4, 0.42))


func _found_photo() -> void:
	var x: float = chapter.camera.get_screen_center_position().x
	draw_set_transform(Vector2(x, 188), -0.035)
	box(-97, -48, 196, 102, STREET_INK)
	box(-94, -51, 190, 101, Color("dfd6c4"))
	box(-86, -44, 174, 68, Color("8e8684"))
	polygon([Vector2(-75, -36), Vector2(77, -29), Vector2(69, 16), Vector2(-71, 15)], Color("c2b3a5"))
	box(-68, -30, 132, 8, Color("a98c88"))
	sign_text("ОМСК → САНКТ-ПЕТЕРБУРГ", Rect2(-65, -20, 134, 13), 8, Color("686370"))
	sign_text("ВАГОН %s    МЕСТО %s" % [chapter.CARRIAGE, chapter.SEAT],
		Rect2(-65, -3, 128, 12), 8, Color("625d69"))
	line([Vector2(-4, -33), Vector2(1, -13), Vector2(-2, 14)], Color("ab9d91"))
	sign_text("Гаражи · Старый Кировск", Rect2(-81, 29, 165, 14), 8, Color("655869"))
	draw_set_transform(Vector2.ZERO)


func _station_gate(width: int) -> void:
	_evening(width)
	box(0, 153, 409, 103, Color("71a0a8"))
	_snow_roof(0, 409, 151)
	box(0, 174, 409, 4, Color("cfcbc3"))
	for x: int in range(0, 370, 61):
		_heritage_window(x + 10, 185, 33, 49, x % 3 != 1, 15)
		box(x + 48, 167, 6, 88, WHITE_PAINT)
	_glazed_door(41, 191, 81, 73, "СЛУЖЕБНЫЙ ВЫХОД")
	_winter_paving(width, 259)
	_metal_fence(450, 641, 279, Color("435666"))
	_metal_fence(720, 810, 279, Color("435666"))
	_street_lamp(631, 271, 94, true)
	_snow_bank(25, 286, 35)
	for rect: Rect2 in chapter.SNOW_PILES:
		_snow_obstacle(rect)
	var gate_x: float = chapter.SNOW_GATE + 27
	if chapter.shovelfuls < 3:
		box(gate_x, 236, 12, 59, Color("344958"))
		for i: int in range(chapter.shovelfuls, 3):
			_snow_bank(gate_x - 20 - i * 9, 292 - i * 7, 21)
	else:
		line([Vector2(gate_x, 295), Vector2(gate_x + 22, 289), Vector2(gate_x + 22, 237),
			Vector2(gate_x, 244), Vector2(gate_x, 295)], Color("344958"), 3)
	_bus_stop_sign(776, 278)


func _bus_stop_sign(x: float, y: float) -> void:
	box(x - 1, y - 54, 3, 54, Color("7d8791"))
	box(x - 10, y - 63, 21, 20, Color("3e668f"))
	box(x - 7, y - 60, 15, 14, WHITE_PAINT)
	box(x - 4, y - 57, 9, 7, Color("40546b"))
	box(x - 3, y - 56, 7, 3, Color("a8b9c9"))
	box(x - 4, y - 50, 2, 2, STREET_INK)
	box(x + 3, y - 50, 2, 2, STREET_INK)


func _shoveler() -> void:
	var x: float = chapter.SNOW_GATE - 58
	var t: float = chapter.clock * 2.7
	_coat_walker(x, 291, Color("aa7759"), 0)
	var tip := Vector2(x + 23 + 7 * sin(t), 289 + 4 * cos(t))
	line([Vector2(x + 4, 267), tip], Color("a39076"), 2)
	line([tip - Vector2(4, 1), tip + Vector2(5, 2)], Color("465368"), 5)
	if chapter.snow_sweep > 0:
		for n: int in 11:
			var f: float = fposmod(chapter.clock * 4.0 + n * 0.21, 1)
			box(tip.x + f * (15 + n), tip.y - 3 - 24 * sin(f * PI), 2, 2, SNOW_LIT)


func _snow_obstacle(rect: Rect2) -> void:
	polygon([rect.position + Vector2(0, rect.size.y), rect.position + Vector2(3, 4),
		rect.position + Vector2(rect.size.x * 0.35, 0),
		rect.position + Vector2(rect.size.x - 3, 4), rect.end], SNOW_LIT)
	line([rect.position + Vector2(5, 8), rect.position + Vector2(rect.size.x * 0.58, 4),
		rect.position + Vector2(rect.size.x - 2, 10)], SNOW_SHADE, 2)


func _river_walk(width: int) -> void:
	_evening(width)
	_panel_block(36, 145, 106, 115, 5, 3, Color("8494a3"))
	_panel_block(48, 112, 81, 111, 7, 4, Color("9b9dab"))
	box(49, 106, 81, 4, Color("b2b8bc"))
	sign_text("ТУРИСТ", Rect2(56, 110, 61, 10), 7, WHITE_PAINT)
	_river_station(411, 265)
	_water(470, width, 220)
	_far_bridge(1300, 220, 596)
	_panel_block(621, 137, 168, 87, 7, 3, Color("adb1bc"))
	_panel_block(808, 161, 47, 68, 5, 2, Color("8998af"))
	_panel_block(1186, 165, 78, 78, 5, 3, Color("b0b5c2"))
	_winter_paving(width, 275)
	band(296, 301, Color("b8bac8"))
	for x: int in range(29, 525, 47):
		for y: int in [274, 282, 290, 301, 312, 329]:
			box(x + y % 7 * 3, y, 38, 1, Color("9a929c"))
	for x: int in [194, 462, 538]:
		_fir(x, 265, 71 + x % 24)
	for x: int in [161, 286, 546, 853, 1182, 1514, 1791]:
		_street_lamp(x, 275, 76, true)
	_metal_fence(547, 1737, 274, Color("596172"))
	var b: float = chapter.BALL_PEDESTAL
	var base: float = chapter.BALL_MOUNT
	_ellipse(Vector2(b, base + 10), Vector2(102, 13), Color("737384"))
	box(b - 39, base + 1, 78, 8, Color("737980"))
	_ellipse(Vector2(b, base + 8), Vector2(78, 9), Color("85898e"))
	_ellipse(Vector2(b, base + 1), Vector2(79, 10), Color("a0a0a0"))
	for i: int in range(-36, 36, 4):
		var chip: float = posmod(i * 41, 6)
		box(b + i, base + 5 + chip * 0.5, 3, 2 + chip, Color("96938a"))
	for rect: Rect2 in chapter.RIVER_OBSTACLES:
		_snow_obstacle(rect)
	_paint_crossing(1768, 285, 5)
	_wayfinding("ЛЕНИНГРАДСКАЯ ПЛОЩАДЬ", 1808, 218)
	_snow_bank(1734, 279, 36)


func _river_station(x: float, y: float) -> void:
	_panel_block(x, y - 72, 217, 67, 3, 8, Color("adbcc5"))
	polygon([Vector2(x + 190, y - 72), Vector2(x + 289, y - 104),
		Vector2(x + 287, y - 19), Vector2(x + 191, y - 5)], Color("c1c7c8"))
	for j: int in 5:
		for i: int in 3:
			box(x + 206 + j * 15, y - 66 - j * 3 + i * 16, 10, 8, COLD_GLASS)
	var top: float = x + 144
	box(top, y - 102, 37, 30, Color("97aeb8"))
	box(top + 7, y - 126, 21, 31, COLD_GLASS)
	box(top + 2, y - 106, 33, 3, WHITE_PAINT)
	box(top + 16, y - 149, 2, 28, Color("c0bec3"))
	box(top + 3, y - 132, 27, 1, CEMENT)
	sign_text("РЕЧНОЙ ВОКЗАЛ", Rect2(x + 76, y - 17, 119, 12), 7, COLD_GLASS)


func _panel_block(x: float, y: float, w: float, h: float, rows: int, columns: int, paint: Color) -> void:
	box(x, y, w, h, paint)
	box(x, y + h - 7, w, 7, paint.darkened(0.25))
	_snow_roof(x - 1, x + w + 1, y - 3)
	var spacing: float = w / columns
	var row_height: float = (h - 11) / rows
	for column: int in columns:
		var xx: float = x + spacing * column
		box(xx + spacing - 4, y, 2, h - 7, paint.lightened(0.08))
		for row: int in rows:
			var yy: float = y + 5 + row_height * row
			box(xx + 4, yy, spacing - 10, row_height * 0.63, Color("526475"))
			if (row * 7 + column) % 4 == 0:
				box(xx + 5, yy + 1, spacing - 12, row_height * 0.55, Color("cfac83"))
			box(xx + spacing * 0.45, yy, 1, row_height * 0.6, paint.darkened(0.1))


func _fir(x: float, y: float, h: float) -> void:
	box(x - h * 0.026, y - h * 0.27, h * 0.052, h * 0.28, Color("566071"))
	for i: int in range(5, -1, -1):
		var top: float = y - h + h * i * 0.138
		var span: float = h * (0.065 + i * 0.037)
		polygon([Vector2(x, top - 3), Vector2(x + span, top + h * 0.24),
			Vector2(x + span * 0.28, top + h * 0.20), Vector2(x, top + h * 0.245),
			Vector2(x - span * 0.94, top + h * 0.23)], Color("405b66").lightened(i * 0.018))
		line([Vector2(x - span * 0.85, top + h * 0.207), Vector2(x - span * 0.34, top + h * 0.141),
			Vector2(x, top + h * 0.148), Vector2(x + span * 0.64, top + h * 0.195)], SNOW_SHADE, 2)


func _water(x: float, right: float, level: float) -> void:
	for i: int in 8:
		box(x, level + i * 18, right - x, 18, RIVER_DARK.lightened((8 - i) * 0.027))
	for i: int in range(ceili(x), int(right), 31):
		for j: int in 4:
			var yy: float = level + fposmod(i * 0.37 + j * 21.11, 141)
			box(i, yy, 8 + posmod(i * (j + 2), 44), 1, Color(0.71, 0.77, 0.9, 0.22))
			if j == 2:
				box(i + 4, yy + 2, 22, 1, Color(0.15, 0.21, 0.39, 0.24))


func _far_bridge(x: float, y: float, width: float) -> void:
	for i: int in 6:
		var xx: float = x + i * width / 6.0
		box(xx, y + 3, 12 + i * 2, 28 + i * 3, Color("6b758b"))
	box(x, y, width, 6, Color("58677e"))
	line([Vector2(x, y - 2), Vector2(x + width, y - 2)], CEMENT)
	for i: int in range(0, int(width), 39):
		box(x + i, y - 10, 1, 10, Color("6f7f93"))


func _metal_fence(x: float, right: float, y: float, paint: Color) -> void:
	for xx: int in range(int(x), int(right), 10):
		box(xx, y - 16, 1, 16, paint)
		if xx % 4 == 0:
			box(xx, y - 18, 2, 19, paint.darkened(0.18))
	box(x, y - 17, right - x, 2, paint)
	box(x, y - 5, right - x, 1, paint.lightened(0.17))


func _derzhava(at: Vector2, radius: float, rotation: float) -> void:
	_ellipse(at + Vector2(4, radius - 1), Vector2(radius * 2.16, 8), Color(0.11, 0.16, 0.23, 0.42))
	# Keep the light fixed as the painted scenes rotate with the old sphere.
	for i: int in range(24, 0, -1):
		var f: float = i / 24.0
		var shade: float = 1.0 - pow(f, 0.67)
		draw_circle(at + Vector2(-6, -12) * (1 - f), radius * f,
			Color("191a1c").lerp(Color("67686a"), shade), true, -1.0, true)
	draw_set_transform(at, rotation, Vector2.ONE * (radius / 36.0))
	_sphere_snow()
	_derzhava_frescoes()
	draw_set_transform(Vector2.ZERO)


func _sphere_snow() -> void:
	var cap: Array[Vector2] = []
	for i: int in 23:
		cap.append(Vector2.from_angle(lerpf(PI * 1.21, PI * 1.79, i / 22.0)) * 35.6)
	for i: int in range(21, 0, -1):
		var rim: Vector2 = cap[i]
		var melt: float = sin(PI * i / 22.0) * (3.0 + posmod(i * 17, 6) * 0.56)
		cap.append(rim + Vector2(0, melt))
	polygon(cap, Color("b0beca"))
	for i: int in 40:
		var x: float = posmod(i * 19, 53) - 26
		var y: float = -sqrt(35.0 * 35.0 - x * x) + 3 + posmod(i * 13, 9)
		box(x, y, 0.8 + i % 2 * 0.45, 0.75, Color(0.67, 0.72, 0.76, 0.26))


func _derzhava_frescoes() -> void:
	var outline := Color("2c2e30")
	var behind := Color("647579")
	# The 1997 sphere has a tall portrait between two horizontal painted scenes.
	_arched_shape(-12, -19, 18, 33, 8, outline)
	_arched_shape(-11, -18, 16, 30, 7, behind)
	_ellipse(Vector2(-3, 10.5), Vector2(16, 9), behind)
	polygon([Vector2(-10, -13), Vector2(-4, -17), Vector2(4, -15), Vector2(2, -9),
		Vector2(-3, -10), Vector2(-8, 4)], Color("a3aaa7"))
	_ellipse(Vector2(-2.5, -9.5), Vector2(3.6, 4.7), Color("c6c5b7"))
	box(-4.3, -12.1, 3.8, 1.6, Color("5c6467"))
	polygon([Vector2(-4.5, -6.4), Vector2(-1, -6.2), Vector2(1.2, 1), Vector2(0.5, 6.6),
		Vector2(-5.4, 6.7), Vector2(-5.2, 0)], Color("c3cbc4"))
	line([Vector2(-4.5, -5.5), Vector2(-7.8, -0.6), Vector2(-7.0, 2.2)], Color("aab2a9"), 1.5)
	line([Vector2(-1.5, -5.1), Vector2(1.2, -1), Vector2(3.2, 0.5)], Color("adb5ae"), 1.2)
	line([Vector2(-4.3, 5), Vector2(-4.5, 9.1), Vector2(-5.5, 11.8)], Color("b2b7ad"), 1.6)
	line([Vector2(-1.3, 5), Vector2(-1.9, 9.0), Vector2(-0.9, 11.8)], Color("aab1a9"), 1.5)
	box(-7, 11.7, 8.5, 1.7, Color("999c91"))
	for side: float in [-1.0, 1.0]:
		var start: float = 7.0 if side > 0 else 13.0
		var frame: Array[Vector2] = [Vector2(start * side, -6), Vector2((start + 3) * side, -9),
			Vector2(23 * side, -9), Vector2(31 * side, -7), Vector2(34 * side, -4),
			Vector2(33 * side, 4), Vector2(25 * side, 4.9), Vector2((start + 3) * side, 3.6),
			Vector2(start * side, 1.4)]
		polygon(frame, behind.darkened(0.16 if side > 0 else 0.06))
		var border: Array[Vector2] = frame.duplicate()
		border.append(frame[0])
		line(border, outline, 0.9)
		for i: int in range(4 if side > 0 else 3):
			var x: float = (start + 4.0 + 5.3 * i) * side
			var y: float = -5.3 + i % 2 * 1.8
			var paint := Color("b7bdb3").darkened(i % 3 * 0.13)
			_ellipse(Vector2(x, y), Vector2(2.0, 2.5), paint)
			polygon([Vector2(x - 1, y + 1.5), Vector2(x + 1, y + 1.5), Vector2(x + 2, y + 6.4),
				Vector2(x - 1.5, y + 6.7)], paint)
			line([Vector2(x - 1, y + 2), Vector2(x - 2.6, y + 0.5), Vector2(x - 2.9, y - 1.0)], paint, 0.75)
			line([Vector2(x + 0.8, y + 2.0), Vector2(x + 3, y + 3.5)], Color("a0ada7"), 0.75)


func _paint_crossing(x: float, y: float, count: int) -> void:
	for i: int in count:
		var px: float = x + i * 14
		polygon([Vector2(px, y), Vector2(px + 8, y), Vector2(px + 25, y + 13),
			Vector2(px + 15, y + 13)], WHITE_PAINT if i % 2 == 0 else Color("c9a768"))

func _bridge(width: int) -> void:
	_open_sky(width)
	var water_end: float = chapter.LEFT_BANK + 110.0
	box(171, 254, water_end - 171, 112, RIVER_DARK)
	_water(171, water_end, 132)
	_bridge_port_view()
	_left_bank_landscape(width)
	_bridge_abutment()
	_left_carriageway()
	for x: int in [606, 912, 1269, 1615]:
		polygon([Vector2(x - 15, 222), Vector2(x + 15, 222), Vector2(x + 10, 309),
			Vector2(x + 16, 325), Vector2(x - 17, 325), Vector2(x - 12, 306)], Color("707a8e"))
		box(x - 13, 229, 5, 76, Color("8794a8"))
		_ellipse(Vector2(x + 1, 327), Vector2(63, 10), Color(0.26, 0.32, 0.45, 0.53))
	var last: float = 0.0
	for gap: Vector2 in chapter.BRIDGE_GAPS:
		_bridge_pavement(last, gap.x)
		for x: float in [gap.x - 8, gap.y + 4]:
			var yy: float = chapter.floor_y(x)
			box(x, yy - 7, 4, 7, Color("c39665"))
		last = gap.y
	_bridge_pavement(last, 2310)
	_stair_treads(222, 450)
	_stair_treads(1782, 2056)
	var poles: Array[int] = [224, 454, 695, 946, 1249, 1460, 1671, 1905, 2228, 2432]
	var previous := Vector2(0, chapter.floor_y(0) - 100)
	for x: int in poles:
		var contact := Vector2(x, chapter.floor_y(x) - 100)
		var sag: Vector2 = previous.lerp(contact, 0.5) + Vector2(0, 7)
		line([previous, sag, contact], Color("626d7f"), 1.5)
		line([previous + Vector2(0, 6), sag + Vector2(0, 6), contact + Vector2(0, 6)],
			Color("7d8592"))
		previous = contact
		_bridge_lamp(x, chapter.floor_y(x) - 12)
	_left_turn(width)
	_left_bank_path(width)
	_wayfinding("ЛЕНИНГРАДСКИЙ МОСТ", 150, 244)
	_wayfinding("ЛЕВЫЙ БЕРЕГ", 1994, 234)
	_wayfinding("СТАРЫЙ КИРОВСК", 2384, 241)


func _open_sky(width: int) -> void:
	backdrop(Color("293854"))
	for y: int in range(0, 280, 3):
		band(y, y + 3, Color("293854").lerp(Color("bb9da6"), clampf(y / 186.0, 0.0, 1.0)))
	for x: int in range(-30, width, 173):
		var y: float = 53 + posmod(x * 13, 51)
		polygon([Vector2(x, y + 4), Vector2(x + 47, y), Vector2(x + 112, y + 2),
			Vector2(x + 141, y + 6), Vector2(x + 84, y + 7)], Color(0.82, 0.76, 0.84, 0.21))


func _bridge_port_view() -> void:
	# Looking upstream from the south sidewalk: city at left, wooded channels at right.
	var horizon := Color("7e778b")
	var bluff := Color("555b70")
	var woods := Color("4c5969")
	var snow := Color("a0a7b4")
	polygon([Vector2(0, 132), Vector2(390, 155), Vector2(622, 150), Vector2(826, 139),
		Vector2(1112, 132), Vector2(1240, 132), Vector2(1080, 137), Vector2(837, 150),
		Vector2(606, 173), Vector2(358, 220), Vector2(0, 255)], bluff)
	for x: int in range(130, 1110, 23):
		var base: float = 132 + (1110 - x) * 0.027
		var depth: float = 1.0 - x / 1220.0
		var h: float = (14 + posmod(x, 24)) * depth + 3
		var wall := Color("8c8192").lerp(Color("b0a0a4"), posmod(x * 7, 100) / 120.0)
		box(x, base - h, 20, h, wall)
		box(x, base - h, 3, h, wall.darkened(0.23))
		box(x + 2, base - h - 2, 15, 2, bluff)
		for yy: int in range(ceili(base - h + 3), floori(base - 1), 4):
			for dx: int in [6, 10, 14]:
				box(x + dx, yy, 2, 1, Color("d3baa4") if (x + yy + dx) % 7 < 2 else bluff)
	for block: Vector3 in [Vector3(493, 114, 36), Vector3(533, 121, 28), Vector3(576, 124, 25)]:
		_panel_block(block.x, block.y, 27, block.z, 6, 4, Color("a29590"))
	line([Vector2(285, 193), Vector2(587, 164), Vector2(796, 149), Vector2(1035, 137),
		Vector2(1198, 132)], snow, 2)
	line([Vector2(421, 190), Vector2(668, 165), Vector2(851, 150), Vector2(1100, 137)], Color("d4c6bc"))
	# The port and railway crossing sit at the end of the reach, close to the horizon.
	box(1069, 130, 174, 2, Color("6a697e"))
	for x: int in range(1084, 1240, 24):
		box(x, 132, 2, 4, horizon)
	for x: int in [1003, 1039, 1080]:
		line([Vector2(x, 132), Vector2(x + 1, 118), Vector2(x + 17, 114)], Color("696c81"))
		line([Vector2(x + 16, 115), Vector2(x + 16, 125)], horizon)
	for i: int in 6:
		box(1235 + i * 5, 120 + (i % 2), 5, 12, Color("8c8590"))
	box(1264, 112, 9, 20, Color("817c8c"))
	# A low, wooded spit separates the broad river from the side channel at the left bank.
	polygon([Vector2(1190, 132), Vector2(1242, 132), Vector2(1320, 130), Vector2(1406, 131),
		Vector2(1361, 139), Vector2(1311, 164), Vector2(1283, 172), Vector2(1220, 175),
		Vector2(1182, 165), Vector2(1174, 150)], woods)
	for x: int in range(1187, 1385, 9):
		var tree_line: float = lerpf(163, 135, inverse_lerp(1182, 1390, x))
		var crown: float = 6 + posmod(x * 13, 10)
		var canopy: Color = woods.lightened(posmod(x * 7, 6) * 0.021)
		for j: int in 3:
			var y: float = tree_line - j * (3 + posmod(x, 5))
			var offset: float = posmod(x * (j + 3), 9) - 4
			_ellipse(Vector2(x + offset, y - crown * 0.18), Vector2(crown * 1.9, crown), canopy.darkened(j * 0.037))
		if x % 4 == 0:
			_bare_tree(x, tree_line + 2, crown + 8, bluff.darkened(0.14))
	line([Vector2(1186, 165), Vector2(1220, 175), Vector2(1283, 172), Vector2(1311, 164),
		Vector2(1361, 139)], snow)


func _left_bank_landscape(width: int) -> void:
	# One continuous bank runs from the far channel to the foot of the stairs.
	var shore: Array[Vector2] = [Vector2(1397, 134), Vector2(1403, 143), Vector2(1428, 157),
		Vector2(1467, 171), Vector2(1512, 183), Vector2(1565, 195), Vector2(1614, 210),
		Vector2(1662, 228), Vector2(1700, 248), Vector2(1734, 273), Vector2(1765, 303),
		Vector2(1794, 335), Vector2(1827, 367)]
	var ridge: Array[Vector2] = []
	for x: int in range(1410, width + 32, 21):
		var distance: float = maxf(0.0, x - 1860.0)
		var y: float = 130.0 + 69.0 * smoothstep(0.0, 1300.0, distance)
		y -= 2.0 + posmod(x * 13, 5) + sin(x * 0.042) * 2.0
		ridge.append(Vector2(x, y))
	var bank: Array[Vector2] = shore.duplicate()
	bank.append(Vector2(ridge[-1].x, 367))
	for i: int in range(ridge.size() - 1, -1, -1):
		bank.append(ridge[i])
	polygon(bank, Color("737e91"))
	line(ridge, Color("80879a"), 1.2)
	for i: int in range(shore.size() - 1):
		var a: Vector2 = shore[i]
		var b: Vector2 = shore[i + 1]
		var depth: float = lerpf(4.0, 28.0, i / float(shore.size() - 1))
		var inland := Vector2(depth * 2.0, -depth * 0.42)
		draw_polygon(PackedVector2Array([a, b, b + inland, a + inland]),
			PackedColorArray([Color("b6bac5"), Color("b6bac5"), Color("7f8a9b"), Color("7f8a9b")]))
	line(shore, Color("a2afbd"), 1.2)
	for ridge_point: Vector2 in ridge:
		var x: int = int(ridge_point.x) + posmod(int(ridge_point.x) * 17, 11)
		var at := Vector2(x, ridge_point.y + 18.0 + posmod(x * 7, 11))
		var spread: float = lerpf(6.0, 23.0, smoothstep(1410.0, 2450.0, at.x))
		var size: float = spread + posmod(x * 13, 8)
		var bark := Color("566174").lightened(posmod(x, 9) * 0.013)
		_ellipse(at + Vector2(4, 2), Vector2(size * 2.2, size * 0.42), Color(0.29, 0.35, 0.44, 0.30))
		line([at, at + Vector2(-1, -size * 0.58), at + Vector2(2, -size)], bark, 1.5)
		line([at + Vector2(-size * 0.32, -size * 0.75), at + Vector2(-1, -size * 0.36),
			at + Vector2(size * 0.37, -size * 0.66)], bark)
		if x % 7 < 3:
			_ellipse(at - Vector2(spread * 0.45, size * 0.22), Vector2(size, size * 0.40), bark)
	var meadow: Array[Vector2] = [Vector2(1827, 367), Vector2(1794, 295), Vector2(1905, 252),
		Vector2(2070, 229), Vector2(2260, 225), Vector2(2478, 237), Vector2(2710, 244),
		Vector2(3100, 251), Vector2(width, 259), Vector2(width, 367)]
	polygon(meadow, Color("8793a6"))
	for x: int in range(1915, width, 39):
		var y: float = 249 + sin(x * 0.006) * 10 + posmod(x, 7)
		line([Vector2(x, y + 1), Vector2(x + 9, y), Vector2(x + 18, y + 1)], Color("9eacbe"))


func _left_carriageway() -> void:
	var edge: Array[Vector2] = [Vector2(1540, 213), Vector2(1780, 216), Vector2(1950, 232),
		Vector2(2110, 248), Vector2(2270, 254), Vector2(2485, 265)]
	var road: Array[Vector2] = edge.duplicate()
	for i: int in range(edge.size() - 1, -1, -1):
		road.append(edge[i] + Vector2(0, 23 + i * 3))
	polygon(road, Color("5e6571"))
	line(edge, Color("8d98a4"), 2)
	for i: int in range(edge.size() - 1):
		for fraction: float in [0.1, 0.46, 0.79]:
			var p := edge[i].lerp(edge[i + 1], fraction) + Vector2(0, 11)
			line([p, p + Vector2(23, 1.5)], Color("aaaeb6"), 1.7)


func _bridge_abutment() -> void:
	polygon([Vector2(0, 234), Vector2(137, 227), Vector2(436, 200), Vector2(538, 188),
		Vector2(541, 240), Vector2(224, 301), Vector2(0, 298)], Color("7c8291"))
	polygon([Vector2(110, 242), Vector2(419, 209), Vector2(425, 243),
		Vector2(228, 284), Vector2(116, 290)], Color("3e6684"))
	polygon([Vector2(113, 266), Vector2(245, 249), Vector2(310, 222), Vector2(420, 215),
		Vector2(411, 233), Vector2(307, 254), Vector2(205, 278), Vector2(111, 283)], Color("5e8da6"))
	for x: int in [74, 181, 430, 514]:
		var y: float = 229 - x * 0.066
		box(x, y, 18, 86, Color("a1a3ad"))
		box(x + 14, y, 5, 86, Color("6c7184"))
		for j: int in 7:
			box(x, y + j * 12, 17, 1, Color("858997"))
	for x: int in range(237, 421, 20):
		var y: float = chapter.floor_y(x)
		box(x, y + 5, 20, 2, Color("9295a4"))


func _bridge_pavement(left: float, right: float) -> void:
	var top: Array[Vector2] = [Vector2(left, chapter.floor_y(left))]
	for pt: Vector2 in chapter.BRIDGE_PROFILE:
		if pt.x > left and pt.x < right:
			top.append(pt)
	top.append(Vector2(right, chapter.floor_y(right)))
	var bed: Array[Vector2] = []
	for pt: Vector2 in top:
		bed.append(pt - Vector2(0, 13))
	for i: int in range(top.size() - 1, -1, -1):
		bed.append(top[i] + Vector2(0, 16))
	polygon(bed, ASPHALT)
	var rear: Array[Vector2] = []
	var foot: Array[Vector2] = []
	var rail: Array[Vector2] = []
	for pt: Vector2 in top:
		rear.append(pt - Vector2(0, 14))
		foot.append(pt + Vector2(0, 2))
		rail.append(pt - Vector2(0, 37))
	line(foot, SNOW_LIT, 3)
	line(rear, Color("aeb2bb"), 3)
	line(rail, Color("687886"), 3)
	for x: int in range(ceili(left) + 2, floori(right) - 8, 9):
		var y: float = chapter.floor_y(x)
		var iron := Color("657486")
		line([Vector2(x, y - 16), Vector2(x, y - 29), Vector2(x + 2, y - 33),
			Vector2(x + 5, y - 33), Vector2(x + 7, y - 29), Vector2(x + 7, y - 16)], iron)
		box(x + 3, y - 29, 1, 13, iron.lightened(0.16))
		if x % 2 == 0:
			box(x, y + 9, 7, 1, Color("9098a8"))
	for x: int in range(ceili(left) + 13, floori(right) - 5, 87):
		var y: float = chapter.floor_y(x)
		box(x, y - 37, 3, 24, Color("47576b"))


func _bridge_lamp(x: float, y: float) -> void:
	line([Vector2(x, y), Vector2(x, y - 82), Vector2(x + 17, y - 88)], Color("526175"), 3)
	line([Vector2(x - 1, y - 3), Vector2(x - 1, y - 80)], CEMENT)
	box(x + 10, y - 91, 12, 5, Color("313f50"))
	box(x + 11, y - 87, 10, 1, LAMP_GOLD)
	_glow_at(x + 16, y - 87, 23)


func _stair_treads(left: int, right: int) -> void:
	for x: int in range(left, right, 11):
		var here: float = chapter.floor_y(x)
		var next: float = chapter.floor_y(x + 11)
		var tread: float = minf(here, next) - 5
		box(x, tread, 11, 9, Color("777f8f"))
		box(x, tread, 11, 1.5, Color("c2c9d0"))
		box(x, tread + 9, 11, absf(next - here) + 1, Color("555e70"))


func _left_turn(width: int) -> void:
	polygon([Vector2(1815, 362), Vector2(1915, 327), Vector2(2025, 285), Vector2(2125, 277),
		Vector2(2260, 278), Vector2(2460, 282), Vector2(width, 281), Vector2(width, 365),
		Vector2(1815, 365)], Color("818a9e"))
	polygon([Vector2(2091, 278), Vector2(2188, 250), Vector2(2304, 236), Vector2(2325, 240),
		Vector2(2222, 257), Vector2(2156, 278)], Color("aab2c0"))
	line([Vector2(2125, 295), Vector2(2260, 295), Vector2(2440, 295), Vector2(width, 295)], SNOW_LIT, 3)
	for x: int in [2124, 2215, 2354]:
		_snow_bank(x, 273, 21)
		_fir(x, 273, 35 + x % 19)
	_paint_crossing(2267, 283, 5)
	_pedestrian_sign(2271, 278)


func _left_bank_path(width: int) -> void:
	polygon([Vector2(2377, 275), Vector2(2485, 252), Vector2(2723, 246), Vector2(2990, 253),
		Vector2(3314, 266), Vector2(width, 272), Vector2(width, 299), Vector2(2397, 298)], Color("9da8ba"))
	for x: int in range(2415, 3280, 41):
		var foot: float = 268 + posmod(x * 7, 10)
		_ellipse(Vector2(x + 5, foot), Vector2(26, 4), Color("8792a6"))
		_bare_tree(x, foot, 33 + posmod(x * 11, 37), Color("58677b"))
		if x % 3 == 0:
			_fir(x + 17, 275, 39 + posmod(x, 20))
	polygon([Vector2(2160, 366), Vector2(2290, 322), Vector2(2384, 305), Vector2(2410, 300),
		Vector2(2600, 280), Vector2(2776, 275), Vector2(3083, 268),
		Vector2(3365, 280), Vector2(width, 285), Vector2(width, 315), Vector2(2833, 319),
		Vector2(2672, 334), Vector2(2470, 348), Vector2(2370, 366)], ASPHALT)
	line([Vector2(2369, 296), Vector2(2588, 292), Vector2(2850, 296), Vector2(width, 296)], SNOW_LIT, 3)
	line([Vector2(2480, 304), Vector2(2650, 320), Vector2(2833, 313), Vector2(3060, 311),
		Vector2(width, 310)], CEMENT, 2)
	_paint_crossing(2754, 284, 6)
	_pedestrian_sign(2761, 279)
	for x: int in [2588, 2776, 3020, 3263, 3518, 3783]:
		_bridge_lamp(x, 278)
	for x: int in [3120, 3319, 3641, 3776]:
		_hipped_house(x, 277, 112, Color("84919b"))
	_blue_fence(3233, 3308, 278)
	_blue_fence(3468, 3642, 278)
	_panel_block(3502, 222, 134, 54, 2, 5, Color("ada79e"))
	polygon([Vector2(3492, 223), Vector2(3538, 205), Vector2(3608, 204), Vector2(3642, 223)], Color("6e717a"))
	_snow_roof(3538, 3608, 205)
	_wayfinding("УЛИЦА СУВОРОВА", 3408, 226)


func _pedestrian_sign(x: float, y: float) -> void:
	box(x - 1, y - 59, 3, 59, Color("7d8791"))
	box(x - 8, y - 62, 16, 16, Color("c3c177"))
	box(x - 6, y - 60, 12, 12, Color("466d99"))
	polygon([Vector2(x, y - 59), Vector2(x + 5, y - 49), Vector2(x - 5, y - 49)], WHITE_PAINT)
	line([Vector2(x - 1, y - 56), Vector2(x + 2, y - 52), Vector2(x, y - 50)], STREET_INK)


func _bridge_motion() -> void:
	for gap: Vector2 in chapter.BRIDGE_GAPS:
		var cx: float = gap.x - 39
		var weather: int = chapter.bridge_wind_at(cx)
		for i: int in 4:
			var x: float = cx - i * 18
			var y: float = chapter.floor_y(x) - 41
			if weather != chapter.Wind.CALM:
				var elapsed: float = fposmod(chapter.wind_age + chapter.BRIDGE_GAPS.find(gap) * 1.31, chapter.WIND_PERIOD)
				var flight: float = maxf(0.0, elapsed - chapter.WIND_WARNING - i * 0.11)
				x -= 45 * flight
				y -= flight * (41 + i * 5)
				if flight > 0:
					_flying_crow(Vector2(x, y), chapter.clock * 13 + i)
					continue
			box(x - 4, y - 3, 7, 5, STREET_INK)
			draw_circle(Vector2(x - 4, y - 5), 2.8, STREET_INK)
			line([Vector2(x - 5, y - 5), Vector2(x - 9, y - 4)], STREET_INK)
		if weather != chapter.Wind.CALM:
			for i: int in 19:
				var shift: float = fposmod(i * 97.3 - chapter.clock * (310 if weather == chapter.Wind.GUST else 176), 260)
				var xx: float = gap.x - 151 + shift
				var yy: float = chapter.floor_y(xx) - (i % 6) * 3
				box(xx, yy, 9 + i % 17, 1.5, Color(0.86, 0.92, 0.98, 0.55))


func _flying_crow(at: Vector2, phase: float) -> void:
	var span: float = 6 * cos(phase)
	for side: int in [-1, 1]:
		polygon([at, at + Vector2(side * 10, span),
			at + Vector2(side * 5, span * 0.5 - 3)], STREET_INK)
	_ellipse(at, Vector2(11, 4), STREET_INK)


func _kirovsk(width: int) -> void:
	_evening(width)
	for x: int in range(0, width, 71):
		_bare_tree(x, 261, 38 + x % 57, Color("626b80"))
	_panel_block(438, 191, 149, 78, 2, 6, Color("c4b4a1"))
	polygon([Vector2(423, 192), Vector2(470, 169), Vector2(561, 169),
		Vector2(597, 192)], Color("626d7c"))
	_snow_roof(459, 568, 171)
	_panel_block(965, 200, 118, 69, 2, 5, Color("b4a093"))
	_hipped_house(1880, 264, 132, Color("968d86"))
	_hipped_house(2320, 257, 111, Color("988b7c"))
	for x: int in [19, 633, 790]:
		_hipped_house(x, 269, 95, Color("7f888e"))
	_winter_paving(width, 276)
	_storefront(181)
	_blue_fence(353, 431, 266)
	_blue_fence(609, 783, 270)
	_blue_fence(992, 1127, 270)
	_van(686, 284, Color("b3b5bb"))
	_van(836, 273, Color("8d9ea8"))
	_van(1165, 281, Color("c2bcb9"))
	var lane_exit: float = 408 if chapter.yard_entered else 366
	polygon([Vector2(204, 307), Vector2(289, 272), Vector2(333, 272), Vector2(lane_exit, 306),
		Vector2(lane_exit - 12, 323), Vector2(276, 321)], Color("b2bbc6"))
	_metal_fence(0, 155, 274, Color("637381"))
	# Граничная narrows on the bend past low roofs and uneven corrugated fencing.
	polygon([Vector2(1021, 333), Vector2(1118, 288), Vector2(1201, 261),
		Vector2(1256, 261), Vector2(1279, 284), Vector2(1194, 298), Vector2(1140, 333)], Color("727986"))
	line([Vector2(1050, 323), Vector2(1110, 298), Vector2(1195, 267), Vector2(1254, 265)], Color("a6abba"), 2)
	for x: int in [1155, 1184, 1232, 1273, 1761, 1783, 1820]:
		_bare_tree(x, 270, 54 + x % 15, Color("535d70"))
		_snow_bank(x, 271, 10)
	_triplex_garages(1283, 1775)
	_triplex_garages(1829, 2092)
	_tire_shop(2136)
	for rect: Rect2 in chapter.YARD_OBSTACLES:
		if rect.position.x < 600:
			_scooter(rect)
		else:
			_yard_crates(rect)
	for x: int in [100, 412, 611, 811, 1094, 1310, 1550, 1735, 2010, 2311]:
		_bridge_lamp(x, 271)
		if x != 2311:
			line([Vector2(x, 184), Vector2(x + 86, 196), Vector2(x + 191, 178)], Color("485569"))
	_wayfinding("ВО ДВОР", 297, 223)
	_wayfinding("К ЛУКАШЕВИЧА →", 2380, 228)
	for passage: Vector2 in chapter.YARD_SHELTERS:
		_yard_passage(passage)


func _storefront(x: float) -> void:
	box(x, 197, 196, 76, Color("7b6e76"))
	_snow_roof(x - 5, x + 198, 195)
	box(x - 2, 210, 197, 15, Color("76595e"))
	sign_text("ЛАВКА «ВЕРСТА»", Rect2(x, 210, 195, 15), 10, LIGHT)
	for i: int in 3:
		var xx: float = x + 11 + i * 45
		box(xx, 232, 35, 29, Color("414f62"))
		box(xx + 2, 234, 31, 25, Color("cfb394"))
		box(xx + 16, 233, 2, 28, Color("777379"))
		box(xx + 1, 249, 32, 2, Color("9c8d7d"))
	_glazed_door(x + 150, 234, 31, 37, "ВХОД")


func _hipped_house(x: float, y: float, w: float, col: Color) -> void:
	box(x, y - 45, w, 45, col)
	polygon([Vector2(x - 7, y - 42), Vector2(x + w * 0.29, y - 65),
		Vector2(x + w * 0.69, y - 65), Vector2(x + w + 6, y - 44)], Color("646976"))
	line([Vector2(x - 4, y - 44), Vector2(x + w * 0.30, y - 66),
		Vector2(x + w * 0.69, y - 66), Vector2(x + w + 5, y - 45)], SNOW_LIT, 2)
	for i: int in 3:
		_heritage_window(x + 9 + i * 26, y - 37, 16, 19, i % 2 == 0, 1)


func _blue_fence(left: float, right: float, y: float) -> void:
	box(left, y - 26, right - left, 27, Color("4c6885"))
	for x: int in range(int(left), int(right), 5):
		box(x, y - 26, 1, 26, Color("7386a1"))
	line([Vector2(left, y - 27), Vector2(right, y - 27)], SNOW_SHADE, 2)


func _van(x: float, y: float, paint: Color) -> void:
	_ellipse(Vector2(x + 9, y), Vector2(108, 10), Color(0.24, 0.28, 0.35, 0.64))
	box(x - 49, y - 45, 66, 37, paint)
	box(x - 45, y - 41, 4, 29, paint.lightened(0.3))
	_snow_roof(x - 49, x + 17, y - 48)
	polygon([Vector2(x + 17, y - 30), Vector2(x + 34, y - 29), Vector2(x + 47, y - 19),
		Vector2(x + 53, y - 17), Vector2(x + 53, y - 7), Vector2(x + 17, y - 7)], paint.darkened(0.12))
	polygon([Vector2(x + 21, y - 28), Vector2(x + 34, y - 27), Vector2(x + 43, y - 19),
		Vector2(x + 22, y - 19)], COLD_GLASS)
	box(x - 50, y - 12, 102, 5, Color("555866"))
	box(x + 47, y - 17, 5, 3, LAMP_GOLD)
	box(x - 48, y - 17, 4, 8, ACCENT_RED)
	for off: int in [-34, 33]:
		draw_circle(Vector2(x + off, y - 5), 7, STREET_INK)
		draw_circle(Vector2(x + off, y - 5), 3.5, Color("86848b"))


func _scooter(rect: Rect2) -> void:
	var p := rect.position
	draw_circle(p + Vector2(4, 12), 4, STREET_INK)
	draw_circle(p + Vector2(27, 12), 4, STREET_INK)
	line([p + Vector2(4, 11), p + Vector2(25, 11), p + Vector2(22, 0)], Color("e1b96c"), 3)
	box(p.x + 17, p.y, 10, 2, Color("8b7c88"))


func _yard_crates(rect: Rect2) -> void:
	box(rect.position.x, rect.position.y + 5, rect.size.x, rect.size.y - 5, Color("695c65"))
	for i: int in 2:
		line([rect.position + Vector2(2, 7 + i * 6), Vector2(rect.end.x - 2, rect.position.y + 7 + i * 6)], Color("9b8680"))
	_snow_roof(rect.position.x, rect.end.x, rect.position.y)


func _triplex_garages(left: int, right: int) -> void:
	var colors: Array[Color] = [Color("a17b73"), Color("727e8b"), Color("7f8981"), Color("9a807b")]
	for x: int in range(left, right, 67):
		var y: float = 215 + x % 5
		box(x, y, 66, 58, colors[x % 4].darkened(0.2))
		_snow_roof(x - 1, x + 66, y - 4)
		box(x + 6, y + 8, 50, 49, colors[x % 4])
		box(x + 31, y + 8, 1, 49, STREET_INK)
		for i: int in 6:
			box(x + 8 + i * 8, y + 11, 1, 41, colors[x % 4].darkened(0.13))
		box(x + 27, y + 35, 9, 3, Color("4a4853"))
		_snow_bank(x + 56, 279, 15)


func _tire_shop(x: float) -> void:
	box(x, 189, 174, 86, Color("8e8e95"))
	_snow_roof(x - 4, x + 178, 186)
	box(x + 7, 197, 160, 19, Color("3d485d"))
	sign_text("КРУГ · ШИНОМОНТАЖ", Rect2(x + 7, 198, 160, 17), 10, LIGHT)
	box(x + 50, 222, 67, 52, Color("3e3f4b"))
	box(x + 55, 225, 58, 45, Color("c8a88a"))
	_van(x + 81, 274, Color("6e7c90"))
	box(x + 134, 227, 29, 47, Color("6b6c7a"))
	box(x + 136, 229, 25, 23, COLD_GLASS)
	for i: int in 3:
		var at := Vector2(x + 22 + i * 8, 268 - i * 7)
		draw_circle(at, 8, STREET_INK)
		draw_circle(at, 4, Color("50565f"))
	_avenue_lamp(x + 154, 274, 62)


func _yard_passage(passage: Vector2) -> void:
	var mid := (passage.x + passage.y) * 0.5
	# Side doorway and the tracks into it stay visible even with hints hidden.
	polygon([Vector2(mid - 18, 267), Vector2(mid + 11, 267),
		Vector2(passage.y + 6, 299), Vector2(passage.x - 9, 299)], Color("98a1ac"))
	for offset: int in [-7, 6]:
		line([Vector2(mid + offset, 269), Vector2(mid + offset * 3, 295)], Color("626d7c"), 2)
	box(mid - 16, 245, 33, 22, Color("455166"))
	box(mid - 17, 242, 36, 4, Color("b8c6d3"))
	box(mid + 12, 247, 3, 7, Color("ffdc99"))


func _yard_people() -> void:
	if chapter.yard_entered:
		for i: int in chapter.patrol_x.size():
			var x: float = chapter.patrol_x[i]
			var running: bool = chapter.patrol_chase[i] > 0
			var coat := Color("383448") if running else Color("4f4451")
			_coat_walker(x, 291, coat, chapter.yard_time * (11.0 if running else 3.0))
			if chapter.patrol_alert[i] > 0 or running:
				box(x - 2, 246, 4, 8, Color("ffc278"))
				box(x - 2, 256, 4, 3, Color("ffc278"))
		for i: int in chapter.DOG_RUNS.size():
			var age: float = chapter.dog_age(i)
			for member: int in 3:
				var rush := age - member * 0.14
				if rush < 2.37:
					_yard_dog(Vector2(chapter.dog_position(i, member) + (16 - member * 8 if rush < 1.05 else 0),
						281 + member * 5), age, rush >= 1.05, member)
	var curb_y: float = 268 if chapter.yard_entered else 284
	for i: int in 4:
		_coat_walker(345 + i * 15, curb_y - i % 2 * 3,
			Color("57576d").lerp(Color("8c5967"), i / 4.0), i * 0.7)
	_coat_walker(chapter.MARAT, 289, Color("7c8173"), 0.0)
	if chapter.yard_entered and chapter.photo == chapter.Photo.HELD:
		_coat_walker(chapter.THEFT + 17, 288, Color("aa6c6f"), 0.0)
	elif chapter.photo == chapter.Photo.STOLEN:
		var x: float = chapter.runner_x
		_coat_walker(x, 291 - absf(sin(chapter.clock * 9)) * 3, Color("aa6c6f"), chapter.clock * 3.3)
		_photo_prop(Vector2(x + 10, 267), 0.11)
	elif chapter.photo == chapter.Photo.DROPPED:
		_photo_prop(Vector2(chapter.DROP, 286), 0.63)
		_ellipse(Vector2(chapter.DROP + 1, 292), Vector2(26, 4), Color(0.82, 0.77, 0.61, 0.39))


func _yard_dog(at: Vector2, age: float, rushing: bool, member: int) -> void:
	var stride := sin(age * 27 + member) * (5.0 if rushing else 1.0)
	var fur: Color = [Color("544239"), Color("9c775d"), Color("6a625b")][member]
	_ellipse(at + Vector2(0, 3), Vector2(16, 3), Color(0.18, 0.2, 0.28, 0.4))
	for x: int in [-6, 8]:
		line([at + Vector2(x, -8), at + Vector2(x + stride * signf(x), 2)], fur.darkened(0.21), 3)
	_ellipse(at + Vector2(2, -8 + stride * 0.24), Vector2(12, 5), fur)
	_ellipse(at + Vector2(-9, -12), Vector2(6, 5), fur)
	polygon([at + Vector2(-11, -14), at + Vector2(-9, -21), at + Vector2(-6, -15)], fur.darkened(0.25))
	box(at.x - 16, at.y - 12, 5, 3, Color("373138"))
	line([at + Vector2(11, -10), at + Vector2(19, -14 + stride)], fur, 3)


func _photo_prop(at: Vector2, lean: float) -> void:
	draw_set_transform(at, lean)
	box(-7, -6, 14, 11, Color("e7dec4"))
	box(-5, -4, 10, 6, Color("b2a796"))
	box(-4, -3, 8, 1, Color("887b77"))
	box(-4, 0, 5, 1, STREET_INK)
	draw_set_transform(Vector2.ZERO)


func _arena_approach(width: int) -> void:
	_open_sky(width)
	for x: int in [282, 417, 1185, 1248]:
		_panel_block(x, 207 + x % 23, 58, 48 - x % 16, 5, 4, Color("838899"))
	_arena_plaza(width)
	_arena_front(chapter.ARENA_FRONT)
	for x: int in [143, 412, 705, 1235]:
		_avenue_lamp(x, 287, 86)
	# Open sightline across the carriageway and parking apron on Лукашевича.
	polygon([Vector2(0, 280), Vector2(497, 272), Vector2(602, 287),
		Vector2(0, 346)], Color("555e6d"))
	line([Vector2(0, 311), Vector2(534, 280), Vector2(683, 289)], Color("9097a0"), 2)
	for x: int in range(24, 496, 56):
		line([Vector2(x, 313 - x * 0.055), Vector2(x + 30, 311 - x * 0.055)],
			Color("e0dfd6"), 2)
	for x: int in [420, 470, 553, 594]:
		box(x, 271, 29, 5, Color("876764"))
		_snow_bank(x + 4, 271, 10)
	box(542, 228, 50, 41, Color("444d5b"))
	box(546, 233, 42, 24, Color("67788c"))
	line([Vector2(540, 228), Vector2(595, 228)], CEMENT, 3)
	_wayfinding("УЛИЦА ЛУКАШЕВИЧА", 115, 235)


func _arena_plaza(width: int) -> void:
	band(265, 296, Color("4e4656"))
	band(296, 360, Color("625969"))
	for y: int in range(268, 360, 3):
		var perspective: float = (y - 267) / 93.0
		var shine: float = pow(1.0 - perspective, 0.8)
		var d: float = 211 + 57 * perspective
		var center: float = chapter.ARENA_FRONT
		box(center - d, y, d * 2, 3, Color(0.90, 0.10, 0.22, 0.26 * shine))
		for x: int in range(0, width, 19):
			var w: int = 3 + posmod(x * 3 + y * 11, 17)
			var near_screen: bool = absf(x - center) < d - 24
			var reflected := Color("aa485d") if near_screen else Color("7f7888")
			if (x + y * 7) % 9 < 5:
				box(x + posmod(y * 7, 14), y, w, 1, reflected.darkened(perspective * 0.30))
	for strip: Vector3 in [Vector3(504, 287, 115), Vector3(755, 312, 95), Vector3(890, 330, 144),
		Vector3(1164, 310, 95), Vector3(417, 341, 198), Vector3(102, 321, 224)]:
		for x: int in range(int(strip.x), int(strip.x + strip.z), 12):
			var y: float = strip.y + sin(x * 0.21) * 2
			box(x, y, 15, 3 + x % 3, Color("a6a4b6"))
			box(x + 2, y, 7, 1, SNOW_SHADE)


func _arena_front(center: float) -> void:
	# Front elevation from the plaza. The cladding frames a recessed glass barrel and screen.
	draw_set_transform(Vector2(center, 0))
	var crown: Array[Vector2] = [Vector2(-250, 265), Vector2(-244, 185), Vector2(-222, 141),
		Vector2(-189, 120), Vector2(-144, 106), Vector2(-85, 102), Vector2(-15, 99),
		Vector2(65, 95), Vector2(131, 95), Vector2(177, 107), Vector2(211, 135),
		Vector2(237, 182), Vector2(255, 263)]
	var shell: Array[Vector2] = crown.duplicate()
	shell.append_array([Vector2(250, 275), Vector2(-253, 275)])
	polygon(shell, Color("41424d"))
	_arena_front_glass()
	var visor: Array[Vector2] = crown.slice(1, 12)
	visor.append_array([Vector2(220, 173), Vector2(186, 151), Vector2(145, 143), Vector2(87, 140),
		Vector2(11, 143), Vector2(-68, 149), Vector2(-129, 154), Vector2(-178, 168),
		Vector2(-213, 190), Vector2(-240, 221)])
	polygon(visor, Color("b9b6b7"))
	line(crown.slice(2, 11), Color("e1d9d1"), 2.8)
	for x: int in range(-185, 202, 16):
		var t := absf(x / 235.0)
		var top := 100.0 + 31.0 * pow(t, 3.8)
		var bottom := 144.0 + 32.0 * pow(t, 3.0)
		line([Vector2(x, top), Vector2(x + 8, bottom)], Color("96939e"), 0.65)
	polygon([Vector2(-250, 265), Vector2(-241, 191), Vector2(-203, 160), Vector2(-166, 151),
		Vector2(-207, 199), Vector2(-229, 270)], Color("83828e"))
	polygon([Vector2(146, 143), Vector2(210, 140), Vector2(237, 183), Vector2(255, 263),
		Vector2(222, 268), Vector2(190, 210)], Color("93929a"))
	line([Vector2(-232, 222), Vector2(-195, 177), Vector2(-144, 156), Vector2(4, 144),
		Vector2(111, 140), Vector2(162, 145), Vector2(208, 161)], Color("d47578"), 2)
	_arena_media_screen(center)
	_arena_ground_doors(center)
	_arena_roof_sign(center)
	draw_set_transform(Vector2.ZERO)


func _arena_front_glass() -> void:
	var glazing: Array[Vector2] = [Vector2(-166, 270), Vector2(-164, 185), Vector2(-151, 151),
		Vector2(-123, 133), Vector2(-83, 121), Vector2(-41, 117), Vector2(0, 115),
		Vector2(42, 117), Vector2(85, 122), Vector2(124, 134), Vector2(151, 151),
		Vector2(164, 185), Vector2(166, 270)]
	polygon(glazing, Color("382936"))
	for x: int in range(-160, 161, 5):
		var t: float = absf(x / 167.0)
		var top: float = 117 + 64 * pow(t, 4.0)
		var tint := Color("6a4557").lerp(Color("a45460"), (1.0 - t) * 0.60 + posmod(x, 4) * 0.04)
		box(x, top, 4, 156 - (top - 117), tint)
		box(x + 4, top, 1, 156 - (top - 117), Color("1b242e"))
		for floor_y: int in [139, 229, 244, 260]:
			var line_y: float = floor_y + pow(t, 2.0) * 10
			if line_y > top and line_y < 269:
				box(x, line_y, 5, 2, Color("293643"))
				if (x + floor_y) % 11 < 7:
					box(x, line_y - 2, 3, 1, Color("dfc9a7"))
	for x: int in range(-144, 145, 36):
		line([Vector2(x, 243), Vector2(x + 17, 252), Vector2(x + 30, 242)], Color("a7a5aa"), 1)
	line([Vector2(-165, 253), Vector2(-100, 249), Vector2(0, 247),
		Vector2(100, 249), Vector2(165, 253)], Color("161f29"), 2)


func _arena_media_screen(center: float) -> void:
	# The display wraps across the rounded facade and lights the ice on the plaza.
	var upper: Array[Vector2] = []
	var lower: Array[Vector2] = []
	for x: int in range(-165, 166, 5):
		var t: float = absf(x / 165.0)
		upper.append(Vector2(x, 137 + 26 * pow(t, 2.65)))
		lower.append(Vector2(x, 226 + 10 * pow(t, 2.1)))
	for i: int in range(upper.size() - 1):
		var x: float = upper[i].x
		var t: float = absf(x / 165.0)
		var shade: float = (1.0 - t) * 0.20 + posmod(i * 7, 11) * 0.03
		var pixel := Color("9b0930").lerp(Color("ff3029"), shade * 1.95)
		polygon([upper[i], upper[i + 1] + Vector2(0.6, 0), lower[i + 1] + Vector2(0.6, 0), lower[i]], pixel)
		for row: int in range(4, int(lower[i].y - upper[i].y), 3):
			box(x + 1, upper[i].y + row, 4, 0.65, Color(0.34, 0.04, 0.12, 0.25))
		var mid: float = (upper[i].y + lower[i].y) * 0.5
		var streak: float = (1.0 - t) * 15 + posmod(i * 17, 13)
		line([Vector2(x, mid - streak), Vector2(x + 4, mid - streak + 2)], Color("ff7b78"), 1.6)
		line([Vector2(x, mid + streak), Vector2(x + 4, mid + streak - 2)], Color("f74e68"), 1.3)
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			var dx: float = i * 15
			var slash: Array[Vector2] = [Vector2((35 + dx) * side, 142 + i),
				Vector2((55 + dx) * side, 161 + i * 3), Vector2((93 + dx) * side, 168 + i * 4),
				Vector2((113 + dx) * side, 207 - i), Vector2((65 + dx) * side, 189 + i * 2),
				Vector2((39 + dx) * side, 214 + i * 2)]
			line(slash, Color(0.27, 0.03, 0.10, 0.69), 2.1)
			for edge: Vector2 in [Vector2(88 + dx, 154 + i * 3), Vector2(77 + dx, 217 - i)]:
				line([Vector2(edge.x * side, edge.y), Vector2((edge.x - 23) * side, edge.y + 6)],
					Color("ff8071"), 1.3)
	line(upper, Color("ff7b7e"), 1.0)
	line(lower, Color("f64c67"), 1.4)
	_arena_screen_marks()
	sign_text("АВАНГАРД", Rect2(-93, 156, 186, 26), 21, Color("ffecea"))
	sign_text("АК БАРС", Rect2(-93, 182, 186, 23), 18, Color("ffecea"))
	sign_text("22 НОЯБРЯ", Rect2(-155, 189, 62, 15), 7, Color("ffd1ce"))
	sign_text("ДОМАШНИЙ МАТЧ", Rect2(88, 189, 72, 15), 7, Color("ffd1ce"))


func _arena_screen_marks() -> void:
	polygon([Vector2(-126, 171), Vector2(-110, 168), Vector2(-103, 171), Vector2(-112, 172),
		Vector2(-118, 181), Vector2(-119, 174), Vector2(-125, 178)], Color("fce8de"))
	var badge := Vector2(-90, 173)
	draw_circle(badge, 8.0, Color("eddbdd"), true, -1, true)
	draw_circle(badge, 6.0, Color("50436c"), true, -1, true)
	for i: int in 6:
		var spoke := Vector2.from_angle(i * TAU / 6.0)
		line([badge, badge + spoke * 4.5], Color("ebdce5"))


func _arena_ground_doors(center: float) -> void:
	var door_x: float = chapter.ARENA_DOOR - center
	box(-168, 265, 336, 17, Color("212831"))
	for x: int in range(-162, 163, 9):
		var warm: float = posmod(x * 7, 13) * 0.038
		box(x, 269, 7, 12, Color("708293").lerp(Color("ffcb9b"), warm))
		line([Vector2(x + 4, 270), Vector2(x + 4, 280)], Color("444350"))
	box(door_x - 57, 267, 76, 23, Color("343443"))
	for x: int in [int(door_x - 54), int(door_x - 35), int(door_x - 17), int(door_x + 1)]:
		box(x, 270, 16, 18, Color("9c8681"))
		box(x + 1, 271, 14, 16, Color("a6968f"))
		box(x + 7, 271, 1, 16, Color("6c6e7a"))
	line([Vector2(door_x - 56, 289), Vector2(door_x + 21, 289)], Color("e4a995"))
	sign_text("2", Rect2(-111, 251, 23, 14), 11, Color("d7d5d5"))
	sign_text(chapter.ARENA_ENTRANCE, Rect2(door_x - 18, 251, 31, 14), 11, Color("f2e4d8"))


func _arena_roof_sign(center: float) -> void:
	var logo_shear := Vector2(-0.27, 1.0)
	for x: int in [-66, -38, 5, 42, 69]:
		line([Vector2(x, 74), Vector2(x + 2, 82)], Color("302932"), 1.5)
	# Baseline slant and red edge follow the photo's elevated, illuminated wordmark.
	draw_set_transform_matrix(Transform2D(Vector2(1.0, -0.018), logo_shear, Vector2(center + 18, 72)))
	var area := Rect2(-99, -5, 198, 36)
	for edge: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(2, 2), Vector2(0, 3)]:
		sign_text("G·DRIVE", Rect2(area.position + edge, area.size), 32, Color("b43835"))
	sign_text("G·DRIVE", area, 32, Color("ff9055"))
	sign_text("АРЕНА", Rect2(21, -13, 58, 15), 11, Color("ffad72"))


func _captain(x: float, y: float) -> void:
	_coat_walker(x, y, Color("633e50"), 0)
	line([Vector2(x - 5, y - 22), Vector2(x + 5, y - 22)], Color("ddd8cd"), 2)
	box(x + 7, y - 18, 10, 13, Color("69535a"))
	box(x + 9, y - 17, 7, 9, Color("c4b49b"))
	box(x + 10, y - 15, 4, 3, Color("ede2c6"))
	box(x + 11, y - 18, 3, 2, WHITE_PAINT)
	box(x - 14, y - 41, 35, 42, Color(0.48, 0.67, 0.75, 0.19))
	line([Vector2(x - 11, y - 32), Vector2(x + 13, y - 40)], Color(0.7, 0.8, 0.84, 0.5), 1.5)


func _arena_foyer(width: int) -> void:
	backdrop(Color("423b50"))
	band(104, 263, Color("4b495d"))
	band(113, 121, Color("c2b4ac"))
	for x: int in [13, 132, 238, 346, 448, 559]:
		box(x, 130, 80, 146, Color("3d5268"))
		polygon([Vector2(x + 2, 167), Vector2(x + 77, 129),
			Vector2(x + 75, 159), Vector2(x + 2, 193)], Color("67778a"))
		box(x + 37, 130, 3, 145, Color("2c3c50"))
		box(x - 8, 123, 10, 154, Color("807681"))
		box(x, 223, 80, 3, Color("a39092"))
	_polished_floor(width)
	_glazed_door(284, 171, 76, 103, "G-DRIVE АРЕНА")
	_glow_at(322, 226, 88)
