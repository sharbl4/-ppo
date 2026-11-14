extends "res://levels/story/chkalovsk_view.gd"

const FACADES = preload("res://levels/story/neftyaniki_facades.gd")
const HAZARDS = preload("res://levels/story/neftyaniki_hazards.gd")
const DUSK: Color = Color("385162")
const BRONZE: Color = Color("9e754a")
const ORANGE: Color = Color("c58456")
const VIOLET: Color = Color("713a80")
const CHARCOAL: Color = Color("2c3c48")
const GATE_SIGN: String = "ОМСКИЙ НЕФТЕПЕРЕРАБАТЫЮЩИЙ ЗАВОД"


func _draw() -> void:
	var stage: int = chapter.place
	var width: int = chapter.WIDTHS[stage]
	if stage == chapter.Place.BUS:
		_saloon()
	elif stage == chapter.Place.LOBBY:
		_lobby(width)
	else:
		_street(width)
		match stage:
			chapter.Place.REFINERY: _refinery_stop()
			chapter.Place.NEFTE: _nefte()
			chapter.Place.CROSSING: _crossing()
			chapter.Place.MIRA: _mira()
			chapter.Place.MIRA_GLIDE: _mira_glide()
			chapter.Place.MIRA_FLIGHT: _mira_flight()
			chapter.Place.CAMPUS: _campus()
			chapter.Place.COURT: _campus_court()
			chapter.Place.TERMINAL: _terminal()
	if not chapter.shot.is_empty():
		var snowball: Vector2 = chapter.snowball_position()
		draw_circle(snowball, 5, SHADE)
		draw_circle(snowball - Vector2(0, 1), 4, PALE)


func _street(w: int) -> void:
	box(0, -30, w, 405, Color("9cb4c5"))
	box(0, 138, w, 100, Color("b6c8d2"))
	box(0, 235, w, 21, SNOW)
	box(0, 247, w, 30, Color("5a6a76"))
	for x: int in range(0, w, 38):
		box(x + 2, 257, 17, 2, ICE)
	box(0, 277, w, 19, Color("c1ccd0"))
	box(0, 295, w, 80, Color("617380"))
	for x: int in range(0, w, 28):
		box(x, 296, 20, 2, Color("dbe5e8"))
		box(x + 3, 284 + x % 8, 8, 1, SHADE)
		box(x + 9, 324 + x % 17, 11, 1, SHADE.darkened(0.12))


func _building(asset: Texture2D, x: float, base: float, title: String, sign_x: float, sign_y: float,
		sign_width: float, sign_height: float, points: int, color: Color = SNOW) -> void:
	sprite(asset, x, base)
	sign_text(title, Rect2(x + sign_x, base - asset.get_height() + sign_y, sign_width, sign_height), points, color)


func _kristall(x: float, base: float) -> void:
	_building(FACADES.KRISTALL, x, base, "К Р И С Т А Л Л", 169, 12, 220, 17, 16, Color("793781"))
	sign_text("БИЛЬЯРД  •  БОУЛИНГ  •  КИНОТЕАТР", Rect2(x + 145, base - FACADES.KRISTALL.get_height() + 55, 202, 17), 9, GOLD)


func _bus_window(x: float, y: float, w: float, h: float, scroll: float, kristall: bool, arrived: bool) -> void:
	box(x, y, w, h, Color("9fb9ca"))
	box(x, y + h * 0.66, w, h * 0.34, Color("c7d5db"))
	if arrived:
		var pane: Rect2 = Rect2(x, y + 4, w, h - 8)
		_window_facade(FACADES.ONPZ, pane, 55, 0.83)
		_window_facade(FACADES.REFINERY_GATE, pane, 117, 0.92)
		if pane.has_point(Vector2(349, y + 41)):
			sign_text("ОМСКИЙ НПЗ", Rect2(315, y + 41, 68, 9), 7, Color("316e98"))
		box(x, y, w, h, Color(0.55, 0.76, 0.82, 0.07))
	elif kristall:
		# Project the very same facade into the three individual window openings.
		const SCALE: float = 0.59
		var asset: Texture2D = FACADES.KRISTALL
		var start: float = 121.0 - scroll
		var left: float = maxf(x, start)
		var right: float = minf(x + w, start + asset.get_width() * SCALE)
		if right > left:
			draw_texture_rect_region(asset, Rect2(left, y + 5, right - left, h - 9),
				Rect2((left - start) / SCALE, 0, (right - left) / SCALE, asset.get_height()))
		var sign_world: float = start + 126.0
		if sign_world >= x and sign_world + 74 <= x + w:
			sign_text("КРИСТАЛЛ", Rect2(sign_world, y + 6, 74, 11), 11, VIOLET)
		box(x, y, w, h, Color(0.55, 0.76, 0.82, 0.07))
	else:
		_window_view(x, y, w, h, scroll, 0.36)


func _window_facade(asset: Texture2D, pane: Rect2, start: float, scale_x: float) -> void:
	var left: float = maxf(pane.position.x, start)
	var right: float = minf(pane.end.x, start + asset.get_width() * scale_x)
	if right > left:
		draw_texture_rect_region(asset, Rect2(left, pane.position.y, right - left, pane.size.y),
			Rect2((left - start) / scale_x, 0, (right - left) / scale_x, asset.get_height()))


func _saloon() -> void:
	var ride: int = chapter.ride
	var arrived: bool = ride == chapter.Ride.ARRIVED
	var bump: float = 0.0 if arrived else roundf(sin(chapter.clock * 38) * chapter.scene_bump * 0.5)
	box(-120, -100, 880, 520, Color("596a74"))
	box(0, 92, 640, 176, Color("a7b4b3"))
	box(0, 100, 640, 19, Color("415860"))
	box(0, 212, 640, 61, Color("72908e"))
	box(0, 271, 640, 110, Color("475460"))
	var glimpse: bool = ride == chapter.Ride.PHANTOM and chapter.ride_age > 0.75 and chapter.ride_age < 2.37
	var university: bool = ride == chapter.Ride.REQUEST or (ride == chapter.Ride.PHANTOM and chapter.ride_age <= 0.75)
	for x: int in [57, 232, 414]:
		box(x, 127 + bump, 159, 92, CHARCOAL)
		_bus_window(x + 4, 133 + bump, 151, 79,
			(chapter.ride_age - 1.25) * 32 if glimpse else chapter.clock * 18, glimpse, arrived)
		if university and x == 232:
			draw_texture_rect(FACADES.MAIN, Rect2(x + 4, 157 + bump, 151, 53), false)
		box(x + 75, 130 + bump, 3, 86, GLASS)
		box(x - 5, 227, 31, 34, DUSK)
		box(x - 3, 229, 26, 26, Color("618a8d"))
		box(x - 4, 257, 40, 8, Color("355964"))
	for x: int in [35, 150, 264, 310, 379, 493, 554, 611]:
		box(x, 113, 3, 176, GOLD.darkened(0.22))
		box(x - 1, 112, 5, 3, SNOW)
	box(113, 113, 391, 2, GOLD)
	box(563, 131, 64, 136, CHARCOAL)
	var door_open: bool = ride == chapter.Ride.ARRIVED
	box(567, 134, 55, 128, Color("9db2bd") if door_open else Color("557480"))
	if not door_open:
		box(593, 134, 4, 129, DUSK)
		box(570, 145, 21, 58, Color("8aa8b6"))
		box(599, 145, 20, 58, Color("8aa8b6"))
	box(556, 215, 8, 11, INK)
	box(558, 217, 4, 5, RED)
	box(185, 92, 270, 27, INK)
	var display: PackedStringArray = chapter.bus_display().split("|")
	if display.size() == 2:
		sign_text(display[0], Rect2(185, 94, 270, 10), 9, GOLD)
		sign_text(display[1], Rect2(185, 105, 270, 10), 9, GOLD)
	else:
		sign_text(display[0], Rect2(185, 92, 270, 27), 11, GOLD)
	if chapter.bus_braking:
		box(98, 97, 76, 17, RED)
		sign_text("ТОРМОЖЕНИЕ", Rect2(98, 97, 76, 17), 8, SNOW)
	if ride == chapter.Ride.SEAT:
		_hero_pose(Vector2(300, 286), -1, Color.WHITE, true)
	if ride == chapter.Ride.PHANTOM and chapter.ride_age < 1.55:
		var phantom_t: float = clampf((chapter.ride_age - 0.12) / 1.43, 0.0, 1.0)
		var reflected_x: float = lerpf(300.0, 554.0, smoothstep(0.0, 1.0, phantom_t))
		# Hide the reflection as it passes the wall between the panes.
		if reflected_x < 375.0 or reflected_x > 433.0:
			_reflection(reflected_x, 186 + bump + sin(phantom_t * TAU * 3) * 2, phantom_t < 0.035)
	elif not chapter.left_reflection:
		var still_seated: bool = ride == chapter.Ride.SEAT or (ride == chapter.Ride.HOLD and chapter.ride_age < 1.0)
		_reflection(300, 186 + bump, still_seated)
	if ride == chapter.Ride.PHANTOM and chapter.ride_age > 1.2 and chapter.ride_age < 1.95:
		_penguin(470 - (chapter.ride_age - 1.2) * 39, 203, 2, chapter.clock, -1)
	for i: int in 3:
		var px: float = chapter.RIDER_SHELTERS[i] + sin(chapter.clock * 2 + i) * 2.0
		if ride == chapter.Ride.EVADE and i == chapter.hidden_count:
			draw_arc(Vector2(px, 291), 19, PI, TAU, 12, GOLD, 2)
		var passenger: int = (i + chapter.hidden_count) % 3
		_person(px, 286, [Color("656278"), Color("7a4d59"), Color("776345")][passenger], INK)
	if ride >= chapter.Ride.APPROACH and ride < chapter.Ride.ARRIVED:
		_draw_controller()


func _draw_controller() -> void:
	var x: float = roundf(chapter.controller_x)
	var facing: float = chapter.controller_facing
	var phase: float = chapter.controller_stride * TAU / 37.0
	var swing: float = sin(phase) * facing if chapter.controller_moving else 0.0
	var bob: float = absf(cos(phase)) if chapter.controller_moving else 0.0
	var y: float = F - 3
	var coat: Color = Color("425264")
	line([Vector2(x + 3, y - 14 - bob), Vector2(x + 3 - swing * 7, y - 1 - maxf(0, -swing) * 4)], GLASS, 5)
	line([Vector2(x - 3, y - 14 - bob), Vector2(x - 3 + swing * 7, y - 1 - maxf(0, swing) * 4)], INK, 5)
	box(x - 8, y - 34 - bob, 16, 20, coat)
	box(x - 6, y - 43 - bob, 12, 9, Color("ce9e85"))
	box(x - 7, y - 47 - bob, 14, 6, INK)
	box(x + facing * 5 - 2, y - 44 - bob, 6, 3, INK)
	box(x + facing * 3, y - 39 - bob, 1, 1, INK)
	line([Vector2(x - 6, y - 30 - bob), Vector2(x - 7 - swing * 4, y - 20 - bob)], coat.darkened(0.12), 4)
	line([Vector2(x + 6, y - 30 - bob), Vector2(x + 7 + swing * 4, y - 20 - bob)], coat.lightened(0.13), 4)
	box(x + facing * 4 - 1, y - 30 - bob, 3, 4, GOLD)


func _reflection(x: float, y: float, sit: bool) -> void:
	_hero_pose(Vector2(x, y), -1, Color(0.67, 0.85, 0.91, 0.53), sit)
	box(x - 7, y - (13 if sit else 16), 1, 6, Color(0.88, 0.77, 0.56, 0.75))
	for i: int in 3:
		box(x - 9, y - (13 if sit else 16) + i * 2, 3, 1, Color(0.95, 0.90, 0.78, 0.70))


func _hero_pose(at: Vector2, facing: float, tint: Color, sit: bool = false) -> void:
	var size_y: float = 24 if sit else 32
	var rect: Rect2 = Rect2(at.x - facing * 16, at.y - size_y, 32 * facing, size_y)
	draw_texture_rect_region(HERO, rect, Rect2(0, 0, 32, 32), tint)


func _factory(x: float, base: float) -> void:
	sprite(FACADES.ONPZ, x, base)


func _refinery_stop() -> void:
	_factory(0, 246)
	_factory(660, 241)
	_building(FACADES.REFINERY_GATE, 483, 246, GATE_SIGN, 31, 75, 321, 14, 9, Color("316e98"))
	sprite(BUS, 220, 275)
	sign_text("73", Rect2(235, 186, 25, 12), 9, GOLD)
	box(572, 208, 164, 68, Color(0.38, 0.56, 0.66, 0.52))
	box(577, 211, 154, 60, Color(0.67, 0.75, 0.79, 0.43))
	box(583, 215, 46, 52, Color(0.53, 0.62, 0.65, 0.57))
	box(694, 229, 24, 37, Color(0.53, 0.62, 0.65, 0.57))
	box(568, 203, 171, 7, DUSK)
	box(567, 202, 172, 3, SNOW)
	box(575, 208, 4, 70, CHARCOAL)
	box(731, 208, 4, 70, CHARCOAL)
	box(641, 221, 45, 17, INK)
	sign_text("1 мин", Rect2(641, 221, 45, 17), 10, GOLD if int(chapter.bird_age) % 2 == 0 else Color("ead592"))
	_branch_sign("Омский НПЗ", 595, 181)
	_drift(567, F, 49, 10)
	box(695, 245, 12, 10, DUSK)
	box(696, 245, 10, 2, SNOW)
	if chapter.bird == chapter.Bird.THIEF:
		var t: float = clampf(chapter.bird_age / 1.10, 0.0, 1.0)
		_magpie(Vector2(449, 176).lerp(Vector2(641, 201), t) - Vector2(0, 55 * sin(t * PI)))
	elif chapter.bird == chapter.Bird.DISTRACTED:
		_magpie(Vector2(641 + minf(chapter.bird_age * 82, 246), 201 - minf(chapter.bird_age * 55, 90)))
		if chapter.stole_coin:
			draw_circle(Vector2(chapter.BIRD_DROP, 277), 7, GOLD)
		else:
			polygon([Vector2(727, 280), Vector2(733, 271), Vector2(740, 280)], PALE)
	if chapter.bird == chapter.Bird.RETURNED:
		_branch_sign("Нефтезаводская", 861)


func _magpie(at: Vector2) -> void:
	draw_set_transform(at.round())
	polygon([Vector2(-16, 3), Vector2(-6, -2), Vector2(6, -5), Vector2(9, 0), Vector2(3, 7), Vector2(-5, 7)], INK)
	polygon([Vector2(-10, -4), Vector2(4, -1), Vector2(4, 4), Vector2(-2, 2)], SNOW)
	box(6, -6, 5, 5, Color("343e53"))
	box(10, -3, 4, 1, GOLD)
	draw_set_transform(Vector2.ZERO)


func _yard_fence(left: int, right: int) -> void:
	box(left, 214, right - left, 52, Color("607783"))
	box(left, 214, right - left, 4, Color("82949b"))
	box(left, 248, right - left, 3, DUSK)
	for x: int in range(left + 4, right - 1, 18):
		box(x, 219, 2, 47, Color("495e68"))
	box(left, 265, right - left, 2, SNOW)


func _driveway(left: float, width: float) -> void:
	box(left, 247, width, 49, Color("65777f"))
	box(left, 247, 3, 49, ICE)
	box(left + width - 3, 247, 3, 49, ICE)
	for x: int in range(int(left + 10), int(left + width - 8), 18):
		box(x, 283, 10, 2, GOLD.darkened(0.10))


func _nefte() -> void:
	for x: int in [30, 662]:
		_factory(x, 246)
	_yard_fence(0, 412)
	_yard_fence(480, 953)
	for x: int in [620, 665, 715]:
		_crow_post(x, 244 - (x - 620) * 0.16)
	_driveway(952, 185)
	_branch_sign("К переправе", 1140)


func _crossing() -> void:
	for x: int in [0, 608, 1210, 1660]:
		_factory(x, 242)
	_yard_fence(0, 307)
	_yard_fence(903, 1180)
	_yard_fence(1226, 1465)
	_yard_fence(1535, 1745)
	_yard_fence(1815, 2040)
	_driveway(307, 110)
	_driveway(865, 145)
	_chasm(HAZARDS.BRIDGE, 278.0)
	_branch_sign("Посадка на крышу", 328, 223)
	_branch_sign("Сход на тротуар", 928, 225)
	for post: Vector2 in [Vector2(1185, 242), Vector2(1234, 226), Vector2(1510, 233), Vector2(1571, 226)]:
		_crow_post(post.x, post.y)
	for gap: Vector2 in HAZARDS.HOLES:
		_stepanych_mark(gap)
	var curb: Rect2 = HAZARDS.CURB
	box(curb.position.x, curb.position.y, curb.size.x, curb.size.y, SNOW)
	box(curb.position.x, curb.end.y, curb.size.x, 2, SHADE)
	_branch_sign("Проспект Мира", 1982)


func _mira() -> void:
	sprite(LONG_BLOCK, 12, 240, 0.72)
	sprite(BLOCK, 563, 245, 0.72)
	sprite(BLOCK, 1025, 241, 0.59)
	for x: int in [282, 705, 988]:
		_tree(x, 268, 93)
	_driveway(777, 139)
	box(658, 217, 103, 60, DUSK)
	box(662, 221, 95, 50, ICE)
	box(653, 214, 111, 4, SNOW)
	_bench(709, 275)
	_branch_sign("Карман остановки", 715)
	_direction(476, 288, -1)
	_direction(1004, 288, 1)
	_branch_sign("К «Кристаллу»", 1298)


func _mira_glide() -> void:
	sprite(LONG_BLOCK, 6, 241, 0.70)
	_yard_fence(396, 605)
	for post: Vector2 in [Vector2(432, 229), Vector2(478, 214), Vector2(523, 215)]:
		_crow_post(post.x, post.y)
	_driveway(404, 149)
	_stepanych_mark(HAZARDS.FIRST_HOLE)
	_chasm(HAZARDS.FIRST_FLIGHT, 278.0)
	_branch_sign("Крылья · держи прыжок", 659, 227)
	_landing(HAZARDS.FIRST_FLIGHT.y)
	_kristall(974, 246)
	_branch_sign("Дальше по Мира", 1454)


func _mira_flight() -> void:
	sprite(BLOCK, 6, 242, 0.81)
	sprite(BLOCK, 940, 246, 0.56)
	_yard_fence(317, 445)
	_yard_fence(760, 860)
	_yard_fence(928, 1090)
	_crow_post(840, 183)
	_crow_post(812, 171)
	var deck: Rect2 = HAZARDS.LAUNCH
	_chasm(HAZARDS.SECOND_FLIGHT, 278.0)
	box(deck.position.x, deck.position.y, deck.size.x, deck.size.y, CHARCOAL)
	box(deck.position.x, deck.position.y, deck.size.x, 4, ICE)
	for x: int in range(int(deck.position.x) + 10, int(deck.end.x) - 5, 18):
		box(x, deck.position.y + 9, 5, 14, DUSK)
	_branch_sign("Помост · взлёт", 545, 204)
	_landing(HAZARDS.SECOND_FLIGHT.y)
	box(HAZARDS.SECOND_FLIGHT.y + 12, 254, 88, 21, CHARCOAL)
	sign_text("Посадка →", Rect2(HAZARDS.SECOND_FLIGHT.y + 12, 254, 88, 21), 10, SNOW)
	_branch_sign("Кампус ОмГТУ", 1130)


func _chasm(gap: Vector2, edge_y: float) -> void:
	var width: float = gap.y - gap.x
	box(gap.x, edge_y - 1, width, 376 - edge_y, Color("293d4d"))
	polygon([Vector2(gap.x, edge_y), Vector2(gap.x + 10, edge_y + 17),
		Vector2(gap.x + 6, edge_y + 38), Vector2(gap.x + 17, 375), Vector2(gap.x, 375)], DUSK)
	polygon([Vector2(gap.y, edge_y), Vector2(gap.y - 14, edge_y + 24),
		Vector2(gap.y - 9, edge_y + 48), Vector2(gap.y - 20, 375), Vector2(gap.y, 375)], DUSK)
	for x: int in range(int(gap.x) + 24, int(gap.y) - 14, 31):
		box(x, 347 + x % 15, 13, 2, SHADE.darkened(0.2))
	for edge: float in [gap.x - 14, gap.y + 2]:
		box(edge, edge_y - 10, 12, 3, CHARCOAL)
		box(edge + 2, edge_y - 10, 7, 3, GOLD)


func _stepanych_mark(gap: Vector2) -> void:
	box(gap.x, 296, gap.y - gap.x, 21, CHARCOAL)
	box(gap.x - 4, 294, 4, 4, GOLD)
	box(gap.y, 294, 4, 4, GOLD)


func _crow_post(x: float, y: float) -> void:
	box(x - 2, y, 4, 268 - y, CHARCOAL)
	box(x - 6, y, 12, 2, SHADE)


func _direction(x: float, y: float, heading: float) -> void:
	for dx: int in [0, 14]:
		var origin: Vector2 = Vector2(x + dx, y)
		polygon([origin + Vector2(-5 * heading, -4), origin + Vector2(5 * heading, 0),
			origin + Vector2(-5 * heading, 4)], DUSK)


func _landing(x: float) -> void:
	box(x, 295, 75, 4, Color("397b9b"))
	for i: int in 3:
		_direction(x + 17 + 20 * i, 286, 1)


func _campus() -> void:
	_building(FACADES.BUILDING6, 14, 245, "УЛК-6", 142, 118, 21, 7, 6)
	_building(FACADES.MAIN, 465, 245, "ОМСКИЙ ГОСУДАРСТВЕННЫЙ ТЕХНИЧЕСКИЙ УНИВЕРСИТЕТ", 39, 35, 272, 14, 8)
	for bounds: Rect2 in [Rect2(506, 244, 105, 7), Rect2(665, 246, 101, 7)]:
		box(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y, Color("807367"))
		box(bounds.position.x, bounds.position.y - 2, bounds.size.x, 3, SNOW)
	_building(FACADES.BUILDING1, 889, 263, "УЛК-1", 182, 119, 29, 9, 7, Color("4b5361"))
	box(822, 181, 68, 28, Color("9faba6"))
	box(825, 183, 64, 13, GLASS)
	for x: int in range(826, 890, 11):
		box(x, 183, 2, 13, ICE)
	_driveway(424, 274)
	for x: int in [840, 1230]:
		_tree(x, 268, 82)
	_crow_post(1100, 235)
	_crow_post(1144, 225)
	_branch_sign("К «Терминалу»", 1598)


func _terminal() -> void:
	_building(FACADES.TERMINAL, 188, 244, "ТОРГОВЫЙ КОМПЛЕКС «ТЕРМИНАЛ»", 68, 20, 285, 16, 11, Color("e8edf0"))
	_tree(136, 272, 94)
	_tree(644, 264, 85)
	box(174, 245, 396, 3, ICE)
	_branch_sign("Двор УЛК-8", 719)


func _campus_court() -> void:
	box(0, 245, 1130, 36, SNOW)
	box(0, 281, 1130, 15, Color("bac8ce"))
	_building(FACADES.BUILDING8, 460, 280, "ПРИЁМНАЯ КОМИССИЯ", 434, 117, 175, 13, 10, Color("314442"))
	box(893, 280, 175, 15, Color("b0bfc1"))
	box(905, 282, 144, 2, Color("dbe5e8"))
	for x: int in [150, 328, 749, 1095]:
		_tree(x, 278, 98)
	_bench(chapter.BENCH, F)
	var phase: int = chapter.double.phase
	if phase <= chapter.double.Phase.COFFEE:
		_slush(chapter.double.COFFEE.x, chapter.double.COFFEE.y, Color("8ba4ba"))
		if phase == chapter.double.Phase.COFFEE:
			_mark(571)
	if phase == chapter.double.Phase.ICE:
		if chapter.double.ice_released:
			_slush(chapter.double.FALLEN_ICE.x, chapter.double.FALLEN_ICE.y, Color("94bccd"))
			_mark(714)
		else:
			var ice: Vector2 = chapter.double.ICE_TARGET
			box(ice.x - 23, ice.y - 5, 40, 4, DUSK)
			polygon([ice - Vector2(11, 1), ice + Vector2(12, 1), ice + Vector2(7, 15),
				ice + Vector2(0, 9), ice + Vector2(-4, 18)], Color("a5d1de"))
		_drift(422, F, 60, 9)
	if phase >= chapter.double.Phase.BOARD:
		var board: Vector2 = chapter.double.BOARD
		if phase == chapter.double.Phase.WON:
			polygon([Vector2(board.x - 3, F - 1), Vector2(board.y, F + 6), Vector2(board.y + 2, F + 11),
				Vector2(board.x - 3, F + 4)], WOOD)
		else:
			box(board.x - 3, F - 3, board.y - board.x + 3, 5, WOOD)
			box(board.x, F - 3, board.y - board.x - 6, 1, GOLD)
			_mark(823)
	var shadow: Vector2 = chapter.double.position
	var waiting: bool = phase == chapter.double.Phase.WAIT
	var statue: bool = phase == chapter.double.Phase.WON
	_hero_pose(shadow + Vector2(0, 12), chapter.double.facing, BRONZE if statue else Color("c2bdcb"), waiting or statue)
	box(shadow.x - 13, shadow.y - 6, 4, 23, BRONZE if statue else DUSK)
	for i: int in 3:
		box(shadow.x - 9, shadow.y - 2 + i * 2, 4, 1, GOLD)
	if waiting:
		_key(chapter.BENCH - 16, 267, false)
		box(shadow.x + 6, shadow.y - 2, 8, 4, Color("dfd0b0"))
	if chapter.seated:
		_hero_pose(Vector2(chapter.BENCH - 8, F), 1, Color.WHITE, true)
	if statue:
		_branch_sign("Вход в УЛК-8", chapter.DOOR - 97, 242)
	if chapter.door_open > 0.0:
		var opening: float = 29.0 * chapter.door_open
		box(chapter.DOOR - opening * 0.5, 252, opening, 20, Color("273d42"))
		box(chapter.DOOR - opening * 0.5 + 1, 253, 2, 18, Color("674031"))
		box(chapter.DOOR + opening * 0.5 - 2, 253, 2, 18, Color("d8ad74"))


func _slush(left: float, right: float, tint: Color) -> void:
	polygon([Vector2(left - 4, F), Vector2(left + 3, F - 6), Vector2(right - 6, F - 5),
		Vector2(right + 6, F - 1), Vector2(right, F + 2)], tint)
	box(left + 6, F - 4, right - left - 14, 1, SNOW)


func _mark(x: float) -> void:
	box(x - 9, F - 4, 18, 4, GOLD)
	box(x - 4, F - 4, 8, 1, SNOW)


func _lobby(w: int) -> void:
	box(0, -10, w, 386, Color("b4aca0"))
	box(0, 108, w, 170, Color("c2b5aa"))
	box(0, 277, w, 19, Color("8a6f61"))
	box(0, 296, w, 79, Color("7b7b78"))
	for x: int in range(0, w, 41):
		box(x, 298, 1, 77, Color("6b6967"))
	box(58, 164, 132, 113, INK)
	for x: int in [63, 104, 145]:
		box(x, 169, 36, 106, DUSK)
		box(x + 2, 173, 31, 61, Color("91aebe"))
	box(229, 152, 254, 28, DUSK)
	sign_text("УЛК-8  /  ОМГТУ", Rect2(229, 152, 254, 28), 16, SNOW)
	box(314, 239, 190, 39, Color("786359"))
	box(311, 234, 196, 7, DUSK)
	_person(419, 273, Color("635458"), INK)
	box(317, 242, 184, 36, Color("786359"))
	box(311, 234, 196, 7, DUSK)
	_door(619, 162, 78, false)
	box(607, 140, 102, 16, CHARCOAL)
	sign_text("В КОРПУС", Rect2(607, 140, 102, 16), 9)
