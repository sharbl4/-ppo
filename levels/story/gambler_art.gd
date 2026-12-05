extends "res://levels/story/demons_art.gd"
## Высокодетализированная процедурная 2D-графика главы 6 «Игрок».
## Воссоздает G-Drive Арену, ледовый поединок, полёт над Иртышом, вход в метро у библиотеки Пушкина и платформу.

const SILVER := Color("aebbc1")
const ACCENT_GOLD := Color("f4ce38")
const ICE_REFLECT := Color(0.85, 0.94, 0.98, 0.35)
const AVANGARD_RED := Color("c82432")
const AVANGARD_DARK := Color("1c1e24")
const GLASS_TINT := Color(0.72, 0.88, 0.95, 0.22)
const GLASS_FRAME := Color("7a94a6")
const PUSHKIN_LIBRARY: Texture2D = preload("res://assets/sprites/central/pushkin.svg")
const BIRD_POSES: Texture2D = preload("res://assets/sprites/central/omsk-bird-poses.png")
const WARMUP_SPRITES: Texture2D = preload("res://assets/sprites/central/arena-warmup.png")
var warmup_overlay := false
var score_overlay := false
var bake_train_strip := false
var _train_strip: Texture2D
const TRAIN_STRIP_PATH := "res://assets/sprites/performance/metro-train-strip.png"


func _draw() -> void:
	if bake_train_strip:
		draw_set_transform(Vector2(0, -100))
		for i: int in 18:
			for repeat: int in [-780, 0, 780]:
				_train_lamp(fposmod(i * 68.0, 780.0) + repeat)
		draw_set_transform(Vector2.ZERO)
		return
	if warmup_overlay:
		if chapter.place == chapter.Place.STANDS and not chapter.ticket_received:
			_warmup(false)
		elif chapter.place == chapter.Place.ICE and Settings.background_animations:
			_warmup(true)
		return
	if score_overlay:
		match chapter.place:
			chapter.Place.STANDS: _arena_score(Vector2(820, 70))
			chapter.Place.ICE: _arena_score(Vector2(321, 151))
		return
	if actors:
		_live()
		return
	if chapter.place == chapter.Place.METRO and route_background != null and not _draw_native_scenery():
		_draw_background_texture(route_background)
		return
	if _draw_prepared_background() or _draw_cached_background(chapter.place):
		return
	match chapter.place:
		chapter.Place.FOYER:
			_arena_foyer(640)
			box(500, 147, 100, 137, INK)
			sign_text("НА ТРИБУНЫ →", Rect2(480, 124, 130, 21), 11)
		chapter.Place.STANDS: _stands()
		chapter.Place.ICE: _rink()
		chapter.Place.EXIT: _arena_approach(1320)
		chapter.Place.FLIGHT: _flight()
		chapter.Place.METRO: _metro_entry()
		chapter.Place.PASSAGE: _passage()
		chapter.Place.PLATFORM: _metro_platform()
		chapter.Place.TRAIN: _train_ride()
		chapter.Place.BUS: _bus_cabin()
		chapter.Place.HOME: _home()


func _uses_static_background(stage: int) -> bool:
	if _draw_native_scenery() or (stage == chapter.Place.METRO and route_background != null):
		return false
	return stage in [chapter.Place.STANDS, chapter.Place.ICE, chapter.Place.EXIT,
		chapter.Place.FLIGHT, chapter.Place.METRO, chapter.Place.PASSAGE]


func _live() -> void:
	match chapter.place:
		chapter.Place.STANDS:
			if chapter.puck_flew and not chapter.puck_picked:
				var pos := Vector2(874, 275).lerp(Vector2(805, 291), chapter.puck_flight)
				_puck(pos)
		chapter.Place.ICE:
			var game: RefCounted = chapter.duel
			_goal_net(game.goal_y)
			_damir(game.damir, false, 44, 0.85, chapter.clock, game.damir_stick_angle)
			_puck(game.puck)
			if game.phase == 1 and not game.practice and not game.released:
				var direction: Vector2 = game.shot_direction
				var start: Vector2 = game.puck
				var end := start + direction * 385
				var warning := Color(0.9, 0.17, 0.22, 0.57)
				if game.bank_attack and direction.y > 0.001:
					var board: Vector2 = start + direction * ((game.BOTTOM - game.RADIUS - start.y) / direction.y)
					end = board + Vector2(direction.x, -direction.y) * 240
					line([start, board, end], warning, 2)
				else:
					line([start, end], warning, 2)
				var arc_frac: float = minf(1.0, game.windup / game.WINDUP_TIME)
				draw_arc(game.damir - Vector2(0, 35), 18, -PI, -PI + PI * arc_frac, 24, ACCENT_GOLD, 3)
			if game.phase == 2:
				var x: float = game.GOAL_LINE + 28
				line([Vector2(x, game.goal_y), Vector2(x, game.next_goal_y)], Color("397ca3"), 2)
				draw_circle(Vector2(x, game.next_goal_y), 3, Color("397ca3"))
			if game.held:
				line([game.skater + Vector2(2, -10), game.puck], Color("544237"), 3)
				var start: Vector2 = game.puck
				var direction: Vector2 = game.aim_direction
				var end := start + direction * 104
				if absf(direction.y) > 0.01:
					var board_y: float = game.TOP + game.RADIUS if direction.y < 0 else game.BOTTOM - game.RADIUS
					var distance := (board_y - start.y) / direction.y
					if distance < 104:
						var rebound := start + direction * distance
						line([start, rebound], Color("216f8d"), 2)
						start = rebound
						end = start + Vector2(direction.x, -direction.y) * (104 - distance)
				line([start, end], Color("216f8d"), 2)

		chapter.Place.EXIT:
			if chapter.bird_visible:
				_bird(Vector2(902, 277), 0.35, false)
		chapter.Place.FLIGHT:
			var x: float = chapter.player.position.x
			var pos := Vector2(x, 165.0 - sin(chapter.flight_progress * PI) * 32.0)
			_bird(pos, chapter.clock * 4.0, true)
		chapter.Place.METRO:
			if chapter.bird_visible:
				_bird(chapter.BIRD_STEP, 0.35, false)
			if chapter.bus_open:
				_street_bus()
		chapter.Place.PLATFORM:
			_train_at_platform()
		chapter.Place.BUS:
			_bus_actions()
		chapter.Place.HOME:
			_home_actions()


func text_at(text: String, point: Vector2, size: int, color: Color) -> void:
	draw_string(FONT, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


# -----------------------------------------------------------------------------
# ТРИБУНЫ И АРЕНА
# -----------------------------------------------------------------------------

func _trusses(width: int) -> void:
	# Металлоконструкции купола G-Drive Арены
	box(0, 0, width, 95, Color("0f141d"))
	for x: int in range(-80, width + 80, 110):
		line([Vector2(x, 6), Vector2(x + 110, 78), Vector2(x + 220, 6)], Color("44505f"), 2)
		line([Vector2(x, 42), Vector2(x + 220, 42)], Color("323c48"), 2)
		line([Vector2(x + 55, 6), Vector2(x + 55, 78)], Color("28323e"), 1)
		# Спортивные софиты заливающего света
		for i: int in 4:
			var lamp_x: int = x + i * 28
			box(lamp_x, 75, 10, 4, Color("eef4ff"))
			_glow_at(lamp_x + 5, 80, 22)


func _sectors(width: int, bottom: float) -> void:
	# Секторы трибун G-Drive Арены: чередование красных и графитовых кресел
	box(0, 90, width, bottom - 90, Color("1e222a"))
	for row: int in 8:
		var y: float = 104.0 + row * 13.0
		for x: int in range(8, width, 16):
			if posmod(x, 192) < 28:
				# Лестничный проход
				box(x, y, 14, 8, Color("4a525d"))
				box(x + 1, y, 12, 1, Color("768291"))
			else:
				# Кресла
				var is_red: bool = ((row + int(x / 16)) % 4 < 2)
				var seat_col: Color = AVANGARD_RED if is_red else Color("2c3038")
				var rim_col: Color = Color("e04550") if is_red else Color("454a55")
				box(x, y, 12, 9, seat_col)
				box(x + 1, y, 10, 2, rim_col)
				box(x + 3, y + 2, 6, 1, Color(1, 1, 1, 0.15))

	# Порталы выходов на секторы с красной окантовкой
	for x: int in range(65, width, 192):
		box(x, 145, 48, 38, Color("0f141c"))
		line([Vector2(x - 2, 183), Vector2(x - 2, 143), Vector2(x + 50, 143), Vector2(x + 50, 183)], AVANGARD_RED, 3)
		text_at(str(105 + int(x / 192)), Vector2(x + 12, 139), 9, Color("eef1f4"))

	# Медиалента по парапету
	box(0, 118, width, 8, Color("0b0e14"))
	box(0, 119, width, 6, AVANGARD_RED)
	for x: int in range(20, width, 120):
		text_at("АВАНГАРД", Vector2(x, 125), 6, Color("fff0e6"))


func _scoreboard(center: Vector2) -> void:
	# Восьмигранный медиакуб G-Drive Арены
	draw_set_transform(Vector2(0, center.y - 70.0))
	var sx: float = center.x
	# Каркас табло
	polygon([Vector2(sx - 48, 48), Vector2(sx + 48, 48), Vector2(sx + 42, 95), Vector2(sx - 42, 95)], Color("141820"))
	# Тросы подвеса
	line([Vector2(sx - 32, 0), Vector2(sx - 32, 48)], SILVER, 2)
	line([Vector2(sx + 32, 0), Vector2(sx + 32, 48)], SILVER, 2)
	# Красные полосы брендинга
	box(sx - 46, 49, 92, 10, AVANGARD_RED)
	box(sx - 40, 85, 80, 8, AVANGARD_RED)
	sign_text("G-DRIVE АРЕНА", Rect2(sx - 45, 50, 90, 8), 7, Color("ffffff"))
	# Табло счета
	box(sx - 36, 61, 72, 22, Color("080a0e"))
	draw_set_transform(Vector2.ZERO)


func _arena_score(center: Vector2) -> void:
	sign_text("%d:0" % chapter.score, Rect2(center.x - 34, center.y - 8, 68, 20), 18, Color("ffea88"))


func _stands() -> void:
	backdrop(Color("0e121a"))
	_trusses(980)
	_sectors(980, 245)

	# Ледовая поверхность за бортом
	polygon([Vector2(346, 255), Vector2(450, 210), Vector2(980, 208),
		Vector2(980, 294), Vector2(362, 294)], Color("d2e7f0"))
	line([Vector2(448, 210), Vector2(980, 210)], AVANGARD_RED, 3)
	line([Vector2(549, 212), Vector2(527, 288)], Color("477ea8"), 2)
	line([Vector2(779, 212), Vector2(785, 290)], AVANGARD_RED, 2)
	line([Vector2(610, 264), Vector2(975, 264)], Color("5c84a8"), 2)

	# Спуск по лестнице к борту
	for row: int in 9:
		var x: float = 200.0 + row * 55.0
		var y: float = 174.0 + row * 13.55
		polygon([Vector2(0, y), Vector2(x, y), Vector2(x + 54, y + 14), Vector2(0, y + 14)], Color("323742"))
		line([Vector2(0, y), Vector2(x, y)], Color("5a6473"), 1.5)
		# Кресла на сходе
		for seat: int in range(12, int(x) - 20, 22):
			var is_red: bool = ((row + seat / 22) % 3 == 0)
			box(seat, y - 10, 15, 10, AVANGARD_RED if is_red else Color("2a2d36"))
			box(seat + 2, y - 9, 11, 2, Color("e5424c") if is_red else Color("454a55"))

	# Металлические перила спуска
	line([Vector2(225, 150), Vector2(714, 273)], SILVER, 2.5)
	for x: int in range(225, 725, 55):
		line([Vector2(x, chapter.floor_y(x) - 26), Vector2(x, chapter.floor_y(x) - 2)], SILVER, 1.5)

	# Борт катка
	box(725, 275, 255, 21, Color("f2f0ea"))
	box(725, 274, 255, 3, AVANGARD_RED)
	box(725, 293, 255, 3, GOLD)
	# Калитка выхода на лёд
	box(778, 274, 54, 22, Color("b8cfd8"))
	line([Vector2(832, 275), Vector2(852, 282), Vector2(852, 296)], SILVER, 2)

	# Защитное стекло над бортом
	for x: int in range(724, 980, 42):
		if x == 808:
			continue
		box(x, 230, 40, 44, GLASS_TINT)
		line([Vector2(x, 230), Vector2(x, 274)], GLASS_FRAME, 1.5)
		line([Vector2(x + 3, 232), Vector2(x + 18, 272)], Color(1, 1, 1, 0.12), 1.5)

	_scoreboard(Vector2(820, 70))


# -----------------------------------------------------------------------------
# ХОККЕЙНЫЙ КАТОК ПОЕДИНКА
# -----------------------------------------------------------------------------

func _rink() -> void:
	backdrop(Color("0e121a"))
	_trusses(640)
	_sectors(640, 192)
	_scoreboard(Vector2(321, 151))
	if not Settings.background_animations:
		_warmup(true)

	# Зеркало льда катка
	box(23, 205, 588, 90, Color("d5e8f2"))
	# Текстура свежего льда с бликами прожекторов
	for x: int in range(40, 600, 28):
		line([Vector2(x, 212 + x % 37), Vector2(x + 24, 214 + x % 37)], ICE_REFLECT, 1.0)
	# Мягкие пятна света софитов на льду
	_glow_at(160, 248, 48)
	_glow_at(320, 250, 56)
	_glow_at(480, 248, 48)

	# 1. Центральный круг вбрасывания и центральная красная линия КХЛ
	draw_arc(Vector2(320, 250), 34, 0, TAU, 48, Color("326da8"), 2.0)
	draw_circle(Vector2(320, 250), 4.0, AVANGARD_RED)
	line([Vector2(320, 207), Vector2(320, 293)], AVANGARD_RED, 3.0)

	# 2. Синие линии зон атаки и защиты
	for x: int in [176, 453]:
		line([Vector2(x, 207), Vector2(x, 293)], Color("2d6cb0"), 3.5)

	# 3. Вратарская площадь (голубой полукруг перед воротами)
	draw_arc(Vector2(579, 250), 22.0, -PI * 0.5, PI * 0.5, 32, AVANGARD_RED, 1.5)
	# Заливка площади вратаря
	var crease_pts: Array[Vector2] = [Vector2(579, 228)]
	for i: int in 17:
		var a: float = -PI * 0.5 + PI * i / 16.0
		crease_pts.append(Vector2(579 - cos(a) * 20.0, 250 + sin(a) * 20.0))
	crease_pts.append(Vector2(579, 272))
	polygon(crease_pts, Color(0.55, 0.78, 0.90, 0.40))

	# 4. Красная линия ворот
	line([Vector2(579, 207), Vector2(579, 293)], AVANGARD_RED, 1.8)

	# Дальний борт катка
	box(20, 188, 595, 17, Color("f0ede6"))
	box(20, 187, 595, 3, AVANGARD_RED)
	box(20, 202, 595, 3, GOLD)
	# Реклама G-DRIVE на бортах
	for x: int in range(35, 600, 110):
		text_at("G-DRIVE", Vector2(x, 200), 8, Color("4a3a44"))

	# Защитное остекление над дальним бортом
	for x: int in range(25, 616, 38):
		box(x, 164, 36, 23, GLASS_TINT)
		line([Vector2(x, 163), Vector2(x, 187)], GLASS_FRAME, 1.2)
		line([Vector2(x + 2, 166), Vector2(x + 14, 185)], Color(1, 1, 1, 0.14), 1.0)

	# Ближний борт катка (на переднем плане)
	box(20, 295, 596, 18, Color("cbd3dc"))
	box(20, 295, 596, 3, AVANGARD_RED)
	# Боковые закругления бортов
	box(20, 206, 8, 90, Color("c3c8cf"))
	box(608, 206, 8, 90, Color("c3c8cf"))


func _goal_net(y: float) -> void:
	# Хоккейные ворота КХЛ
	var net_x: float = 579.0
	var net_w: float = 26.0
	var net_h: float = 32.0
	# Сетка
	box(net_x, y - 16.0, net_w, net_h, Color(0.2, 0.3, 0.38, 0.55))
	for x: int in range(int(net_x) + 3, int(net_x + net_w), 4):
		line([Vector2(x, y - 15), Vector2(x, y + 15)], Color("ffffff"), 0.8)
	for dy: int in range(-14, 16, 4):
		line([Vector2(net_x + 1, y + dy), Vector2(net_x + net_w - 1, y + dy)], Color("ffffff"), 0.8)

	# Каркас ворот (красные металлические трубы)
	line([Vector2(net_x, y - 16), Vector2(net_x + net_w, y - 16), Vector2(net_x + net_w, y + 16), Vector2(net_x, y + 16)], AVANGARD_RED, 2.8)
	# Вертикальные стойки
	draw_circle(Vector2(net_x, y - 16), 2.2, Color("ffffff"))
	draw_circle(Vector2(net_x, y + 16), 2.2, Color("ffffff"))
	line([Vector2(net_x, y - 16), Vector2(net_x, y + 16)], Color("7a1a22"), 1.0)


func _puck(pos: Vector2) -> void:
	# Шайба с мягкой тенью и верхним бликом
	_ellipse(pos + Vector2(0, 2), Vector2(7, 3), Color(0.12, 0.18, 0.24, 0.35))
	_ellipse(pos, Vector2(5, 3), Color("16191f"))
	box(pos.x - 2, pos.y - 2, 4, 1.5, Color("8d97a5"))


func _damir(pos: Vector2, small: bool, number: int, facing: float, age: float, stick_angle: float = 0.0) -> void:
	# Дамир Шарипзянов в домашней форме «Авангарда» (номер 44, литера C)
	var scale_factor: float = 0.36 if small else (0.78 if chapter.place == chapter.Place.STANDS else 0.90)
	draw_set_transform(pos, facing * 0.08, Vector2.ONE * scale_factor)

	var windup := clampf(-stick_angle / 1.3, 0, 1)
	var stride := sin(age * 8.0) * 4.0 if not is_zero_approx(facing) else 0.0

	# Тень на льду
	_ellipse(Vector2(0, 1), Vector2(16, 4), Color(0.15, 0.22, 0.28, 0.30))

	# Коньки с белыми стаканами и стальными лезвиями
	box(-9 + stride, -8, 6, 8, AVANGARD_DARK)
	box(3 - stride, -8, 6, 8, AVANGARD_DARK)
	line([Vector2(-12, 1), Vector2(-1, 1)], SILVER, 2.0)
	line([Vector2(3, 1), Vector2(14, 1)], SILVER, 2.0)
	box(-10, -2, 8, 2, Color("ffffff"))
	box(4, -2, 8, 2, Color("ffffff"))

	# Хоккейные гамаши с красно-белыми полосками
	box(-9, -16, 6, 8, AVANGARD_RED)
	box(3, -16, 6, 8, AVANGARD_RED)
	box(-9, -13, 6, 2, Color("ffffff"))
	box(3, -13, 6, 2, Color("ffffff"))

	# Хоккейные трусы (черные с красной лампасой)
	polygon([Vector2(-11, -26), Vector2(10, -26), Vector2(12, -15), Vector2(-12, -15)], AVANGARD_DARK)
	line([Vector2(-11, -25), Vector2(-11, -15)], AVANGARD_RED, 2.0)
	line([Vector2(10, -25), Vector2(10, -15)], AVANGARD_RED, 2.0)

	# Свитер «Авангарда» (черный с красной грудью и белой отделкой)
	polygon([Vector2(-12, -42), Vector2(11, -42), Vector2(12, -26), Vector2(-12, -26)], AVANGARD_DARK)
	box(-12, -37, 24, 7, AVANGARD_RED)
	box(-12, -30, 24, 2, Color("ffffff"))

	# Номер 44 и капитанская нашивка «C»
	text_at(str(number), Vector2(-10, -29), 14, Color("ffffff"))
	if number == 44:
		text_at("C", Vector2(5, -40), 6, Color("ffffff"))

	# Руки и краги (перчатки)
	box(-15, -40, 5, 14, AVANGARD_RED)
	box(10, -39, 6, 14, AVANGARD_RED)
	text_at(str(number), Vector2(-16, -32), 5, Color.WHITE)
	text_at(str(number), Vector2(10, -32), 5, Color.WHITE)
	if number == 54:
		box(-13, -21, 9, 19, Color("ece9db"))
		box(5, -21, 9, 19, Color("ece9db"))
		box(-20, -26, 9, 11, Color("ece9db"))
		box(11, -29, 8, 13, Color("ece9db"))
	box(-16, -28, 6, 6, AVANGARD_DARK)
	box(10, -27, 6, 6, AVANGARD_DARK)

	# Голова и хоккейный шлем
	box(-6, -50, 12, 10, Color("cfa78b"))
	box(-7, -54, 14, 7, AVANGARD_DARK)
	# Прозрачный визор шлема
	box(-8, -48, 8, 3, Color(0.7, 0.9, 1.0, 0.45))

	# Хоккейная клюшка с замахом
	var stick_x: float = -24.0 - 16.0 * windup
	var stick_y: float = -2.0 - 32.0 * windup
	line([Vector2(-13, -26), Vector2(stick_x, stick_y)], Color("9c8b77"), 2.5)
	# Крюк клюшки с белой обмоткой
	line([Vector2(stick_x, stick_y), Vector2(stick_x - 10.0, stick_y + (4.0 if windup < 0.2 else -6.0))], Color("ffffff"), 3.0)

	draw_set_transform(Vector2.ZERO)


func _warmup(duel_zone: bool) -> void:
	var t: float = chapter.clock if Settings.background_animations else 2.0
	var players: Array[Vector2] = []
	var origin := Vector2(56, 179) if duel_zone else Vector2(444, 227)
	var width := 228.0 if duel_zone else 475.0
	var height := 9.0 if duel_zone else 12.0
	var play := fposmod(t, 6.8)
	var shot := clampf((play - 5.35) / 0.8, 0, 1)
	var goalie := origin + Vector2(width, 0)
	goalie.y -= sin(shot * PI) * height
	if not duel_zone:
		var back := origin + Vector2(width + 21, 0)
		var frame: Array[Vector2] = [back + Vector2(-11, -23), back + Vector2(17, -18), back + Vector2(17, 9),
			back + Vector2(-11, 12), back + Vector2(-11, -23)]
		polygon(frame.slice(0, 4), Color(0.79, 0.84, 0.86, 0.65))
		line(frame, AVANGARD_RED, 2.0)
		for dx: int in range(-8, 17, 4):
			line([back + Vector2(dx, -19), back + Vector2(dx, 9)], SILVER)
	_damir(goalie, duel_zone, 54, 0.0, 0.0, -sin(shot * PI) * 0.9)
	for i: int in 5:
		var angle := t * 0.66 + i * TAU / 5.0
		var center := width * (0.09 + i * 0.165)
		var pos := origin + Vector2(center + cos(angle) * width * 0.078, sin(angle) * height)
		players.append(pos + Vector2(0, 1.0))
		_warmup_skater(pos, duel_zone, i, -sin(angle), t + i * 0.7)
	for i: int in 5:
		if i == 0 and duel_zone:
			continue
		var angle := -t * 0.55 + i * TAU / 5.0
		var center := width * (0.30 + i * 0.102)
		var pos := origin + Vector2(center + cos(angle) * width * 0.053, 45.0 + sin(angle) * 6)
		if duel_zone:
			var clear := smoothstep(0, 1.5, t)
			pos = pos.lerp(Vector2(347 + i * 26, 186), clear)
		elif i == 0:
			var captain := smoothstep(0, 1, clampf((chapter.player.position.x - 565) / 162, 0, 1))
			pos = pos.lerp(Vector2(860, 282), captain)
			if captain > 0.92:
				_clipboard(Vector2(874, 251), 1.0)
		_warmup_skater(pos, duel_zone, i + 5, sin(angle), t + i * 0.7)
	var passing := play / 1.07
	var passer := mini(4, floori(passing))
	var warm_puck := players[passer].lerp(players[(passer + 1) % 5], smoothstep(0.12, 0.86, fposmod(passing, 1.0)))
	if play >= 5.35:
		warm_puck = players[4].lerp(goalie, shot)
		if play > 6.15:
			warm_puck = goalie.lerp(goalie - Vector2(width * 0.25, -height), (play - 6.15) / 0.65)
	_puck(warm_puck)
	if not duel_zone:
		for x: int in [724, 766, 850, 892, 934, 976]:
			line([Vector2(x, 230), Vector2(x, 275)], Color(0.48, 0.61, 0.68, 0.65), 1)
		var coach_phase := sin(t * 2.4) * 0.5 + 0.5
		_coat_walker(746, 289, Color("30333d"), 0)
		line([Vector2(746, 260), Vector2(760 + coach_phase * 13, 251)], Color("181c25"), 4)


func _warmup_skater(pos: Vector2, distant: bool, row: int, facing: float, age: float) -> void:
	var cell := Vector2(64, 64)
	var frame := posmod(int(age * 64.0 / TAU), 8)
	var ratio := 0.36 / 0.78 if distant else 1.0
	draw_set_transform(pos, (facing - 1.0) * 0.08, Vector2.ONE * ratio)
	draw_texture_rect_region(WARMUP_SPRITES, Rect2(Vector2(-32, -57), cell),
		Rect2(Vector2(frame, row) * cell, cell))
	draw_set_transform(Vector2.ZERO)


func _clipboard(pos: Vector2, zoom: float) -> void:
	# Тренерский планшет с тем самым билетом Двойника
	draw_set_transform(pos, -0.12, Vector2.ONE * zoom)
	box(-9, -12, 18, 25, Color("6b4d3c"))
	box(-7, -10, 14, 20, Color("e3d6b8"))
	box(-4, -13, 8, 3, SILVER)
	# Сложенный билет Двойника с характерным сгибом
	box(-5, -4, 12, 2, Color("8f7556"))
	line([Vector2(0, -9), Vector2(-1, 8)], Color("7d654c"), 1.2)
	draw_set_transform(Vector2.ZERO)


# -----------------------------------------------------------------------------
# ОМСКАЯ ПТИЦА (WINGED DOOM / WELCOME TO OMSK)
# Легендарный маскот города: фигура в алом балахоне с капюшоном, остроконечными гребнями,
# черной теневой впадиной лица, зловещими светящимися красными глазами и длинным желтым клювом.
# -----------------------------------------------------------------------------

func _bird(pos: Vector2, flap: float, carrying: bool) -> void:
	var frame := 12
	if carrying:
		frame = posmod(floori(flap * 12.0 / TAU), 12)
	elif Settings.background_animations:
		frame += posmod(floori(chapter.clock * 2.2 * 4.0 / TAU), 4)
	var cell := Vector2(224, 120)
	var origin := Vector2(frame % 4, floori(frame / 4.0)) * cell
	draw_texture_rect_region(BIRD_POSES, Rect2(pos - Vector2(112, 98), cell), Rect2(origin, cell))
	if carrying:
		_gena(pos + Vector2(-15, -34), 30)


func _flight() -> void:
	backdrop(Color("283951"))
	for y: int in range(0, 226, 6):
		var blend: float = pow(y / 226.0, 1.6)
		box(0, y, 2200, 6, Color("26384f").lerp(Color("ad7e77"), blend))
	# The lower left bank opens into the river. The right embankment rises toward Frunze.
	polygon([Vector2(0, 229), Vector2(364, 217), Vector2(547, 223), Vector2(651, 243),
		Vector2(738, 360), Vector2(0, 360)], Color("a0a8af"))
	polygon([Vector2(471, 228), Vector2(1544, 227), Vector2(1505, 250), Vector2(1584, 360),
		Vector2(681, 360), Vector2(631, 268)], Color("35475f"))
	polygon([Vector2(1454, 238), Vector2(1538, 217), Vector2(1723, 190),
		Vector2(1954, 184), Vector2(2200, 195), Vector2(2200, 360),
		Vector2(1590, 360), Vector2(1529, 296)], Color("8e9da8"))
	line([Vector2(1482, 248), Vector2(1553, 266), Vector2(1580, 314),
		Vector2(1624, 360)], Color("697983"), 9.0)
	line([Vector2(1485, 245), Vector2(1558, 263), Vector2(1587, 312),
		Vector2(1631, 360)], Color("bec8cc"), 3.0)
	for i: int in 25:
		var x: float = 595 + i * 41
		var y: float = 240 + posmod(i * 39, 110)
		line([Vector2(x, y), Vector2(x + 23 + i % 9, y + 1)], Color("65788d"), 1.25)
	for x: int in [85, 187, 311, 487]:
		_panel_block(x, 171 + x % 21, 48, 49, 5, 4, Color("717d90"))
	for x: int in [1590, 1665, 1860, 1960, 2023, 2140]:
		_panel_block(x, 136 - x % 26, 55 + x % 13, 58, 5, 4, Color("6b778d"))
	for x: int in [13, 97, 228, 337, 409, 490, 574]:
		_bare_tree(x, 256, 24 + x % 30, Color("65727e"))
	# Upper road deck and the continuous enclosed metro deck below it.
	var parapet: Array[Vector2] = [Vector2(298, 291), Vector2(570, 272), Vector2(834, 267),
		Vector2(1204, 261), Vector2(1515, 251), Vector2(1744, 231), Vector2(2084, 220)]
	for x: int in [655, 884, 1134, 1383, 1599]:
		var y: float = 287 - (x - 600) * 0.025
		for offset: int in [-17, 17]:
			var xx: float = x + offset
			box(xx - 12, y, 24, 334 - y, Color("75838c"))
			box(xx + 4, y, 8, 334 - y, Color("536571"))
			box(xx - 13, 333, 26, 6, Color("54616c"))
	var deck: Array[Vector2] = parapet.duplicate()
	for i: int in range(parapet.size() - 1, -1, -1):
		deck.append(parapet[i] + Vector2(0, 22))
	polygon(deck, Color("899aa7"))
	var fascia: Array[Vector2] = []
	for point: Vector2 in parapet:
		fascia.append(point + Vector2(0, 13))
	line(fascia, Color("4a5c6c"), 10)
	line(parapet, Color("b8c4ca"), 4)
	for i: int in range(parapet.size() - 1):
		var from: Vector2 = parapet[i]
		var to: Vector2 = parapet[i + 1]
		line([from - Vector2(0, 5), to - Vector2(0, 5)], Color("354656"), 1.0)
		for x: int in range(0, int(to.x - from.x), 14):
			var at: Vector2 = from.lerp(to, x / (to.x - from.x))
			line([at, at - Vector2(0, 5)], Color("4c5b6a"), 1.0)
			draw_circle(at + Vector2(5, 7), 2.0, Color("354452"))
			line([at + Vector2(3, 10), at + Vector2(14, 21)], Color("6b7b86"), 1.0)
			if x % 70 == 0:
				line([at, at - Vector2(0, 23)], Color("536373"), 1.5)
				line([at + Vector2(-7, -25), at - Vector2(0, 21),
					at + Vector2(7, -25)], Color("536373"), 1.5)
				box(at.x - 8, at.y - 26, 3, 2, GOLD)
				box(at.x + 6, at.y - 26, 3, 2, GOLD)
	draw_texture_rect(PUSHKIN_LIBRARY, Rect2(1795, 137, 260, 107), false, Color("c6b5b1"))
	_evening_library_steps()

func _evening_library_steps() -> void:
	for step: int in 5:
		box(1799 - step * 4, 227 + step * 3, 186 + step * 8, 2, Color("aaa8a6"))
	draw_arc(Vector2(2050, 243), 23, PI, TAU, 16, Color("b8a58d"), 4)
	draw_arc(Vector2(2050, 244), 19, PI, TAU, 16, Color("546573"), 3)


func _metro_entry() -> void:
	backdrop(Color("32435a"))
	box(0, 168, 960, 128, Color("5c697c"))

	draw_texture_rect(PUSHKIN_LIBRARY, Rect2(-35, 85, 414, 171), false, Color("c0b1b0"))

	# Эстакада улицы Фрунзе вдалеке
	for x: int in range(310, 960, 85):
		box(x, 172, 8, 88, Color("76808e"))
	line([Vector2(302, 170), Vector2(960, 170)], Color("aab2ba"), 8)

	# Заснеженная площадь
	floor_band(296, 506, Color("a8b2bf"))
	for x: int in range(0, 480, 24):
		line([Vector2(x, 296), Vector2(x - 26, 485)], Color("959fae"), 0.8)

	# Каменная площадка имеет ту же верхнюю ступеньку при прилёте и возвращении.
	for step: int in 3:
		box(426 - step * 3, 281 + step * 4, 43 + step * 8, 4, Color("a59d93").darkened(step * 0.1))
		line([Vector2(426 - step * 3, 281 + step * 4), Vector2(469 + step * 5, 281 + step * 4)], Color("c5bdb1"), 1.2)

	# Павильон Омского метро (арочный навес и лестница вниз)
	polygon([Vector2(498, 296), Vector2(800, 422), Vector2(845, 438), Vector2(845, 500), Vector2(497, 500)], Color("56545c"))
	for x: int in range(500, 800, 15):
		var y: float = chapter.floor_y(x + 7.5)
		box(x, y - 1, 15, 4, Color("b0ac9f"))
		line([Vector2(x, y + 3), Vector2(x + 15, y + 3)], Color("3d3d46"), 1.2)

	# Гранитный парапет лестницы
	polygon([Vector2(477, 270), Vector2(508, 270), Vector2(818, 396), Vector2(849, 396), Vector2(849, 425), Vector2(477, 292)], Color("868280"))
	for x: int in range(488, 843, 28):
		var y: float = lerpf(272.0, 400.0, (x - 488.0) / 355.0)
		line([Vector2(x, y), Vector2(x, y + 21)], Color("68656a"))
	line([Vector2(493, 268), Vector2(813, 400)], Color("dcdcd2"), 2.5)
	line([Vector2(489, 259), Vector2(809, 391)], Color("94a0a5"), 2.0)
	for x: int in range(500, 809, 42):
		var y: float = chapter.floor_y(x)
		line([Vector2(x, y - 31), Vector2(x, y - 6)], Color("c0c3bf"), 1.5)

	# Арочный навес с остеклением и поперечными рёбрами.
	var roof: Array[Vector2] = []
	var eave: Array[Vector2] = []
	for i: int in 30:
		var t: float = i / 29.0
		var p := Vector2(472.0 + t * 354.0, 267.0 - sin(t * PI) * 88.0 + t * 106.0)
		roof.append(p)
		eave.append(p + Vector2(11.0, 12.0 + sin(t * PI) * 33.0))
	var glazing: Array[Vector2] = roof.duplicate()
	for i: int in range(eave.size() - 1, -1, -1):
		glazing.append(eave[i])
	polygon(glazing, Color("60717b"))
	line(roof, Color("b9b3a1"), 7)
	line(eave, Color("38434a"), 4)
	for ratio: float in [0.27, 0.58, 0.8]:
		var rail: Array[Vector2] = []
		for i: int in roof.size():
			rail.append(roof[i].lerp(eave[i], ratio))
		line(rail, Color("3e4d56"), 1.5)
	for i: int in range(2, 29, 2):
		line([roof[i], eave[i]], Color("3e4b53"), 2)
		if i % 4 == 0:
			var light: Vector2 = eave[i] + Vector2(-1, 4)
			box(light.x - 4, light.y, 8, 2, Color("fff1b8"))
			_glow_at(light.x, light.y + 3, 13)

	# Полированная тёмная облицовка и боковые стойки у лестничного портала.
	for x: int in [486, 505, 819, 841]:
		var y: float = chapter.floor_y(x)
		box(x, y - 48, 5, 45, Color("3b4549"))
		line([Vector2(x + 1, y - 45), Vector2(x + 1, y - 5)], Color("6b7475"))

	# Входной портал в переход
	box(811, 368, 54, 58, Color("1e2834"))
	box(808, 350, 62, 14, Color("cda84b"))
	sign_text("ПЕРЕХОД", Rect2(808, 351, 62, 12), 8, INK)

	# Уличные фонари
	for x: int in [333, 920]:
		_avenue_lamp(x, 291, 92)



# -----------------------------------------------------------------------------
# ПЕРЕХОД И ПЛАТФОРМА МЕТРО
# -----------------------------------------------------------------------------

func _passage() -> void:
	backdrop(Color("bfbdba"))
	box(0, 123, 960, 173, Color("b2a99f"))
	band(112, 123, Color("6d7174"))
	# Керамическая плитка на стенах
	for y: int in range(134, 289, 20):
		line([Vector2(0, y), Vector2(960, y)], Color("928a80"), 1.0)
		for x: int in range(0, 960, 40):
			line([Vector2(x, y), Vector2(x, y + 20)], Color("978f84"), 1.0)

	# Светильники и стенды «Проект М»
	for x: int in range(20, 960, 110):
		box(x, 122, 68, 4, Color("f4efd8"))
		_glow_at(x + 34, 125, 20)
	for index: int in 8:
		var x: float = 29.0 + index * 103.0
		var colors: Array[Color] = [Color("ad624c"), Color("536c7d"), Color("a08454"), Color("665b72")]
		var tint: Color = colors[index % colors.size()]
		var top: float = 175.0 + index % 2 * 5.0
		box(x, top, 82, 55, Color("e0d9cc"))
		box(x + 4, top + 4, 74, 39, tint.darkened(0.37))
		draw_circle(Vector2(x + 46, top + 21), 13, tint)
		polygon([Vector2(x + 8, top + 42), Vector2(x + 28, top + 21),
			Vector2(x + 60, top + 41)], tint.lightened(0.3))
		box(x + 4, top + 47, 43 - index % 3 * 5, 2, Color("6d6866"))

	floor_band(296, 360, Color("656365"))
	band(279, 296, Color("7b746d"))
	for x: int in range(0, 960, 30):
		line([Vector2(x, 298), Vector2(x - 30, 360)], Color("8a847a"), 1.0)

	text_at("ПРОЕКТ М", Vector2(313, 165), 18, Color("2d3542"))
	text_at("БИБЛИОТЕКА ИМ. ПУШКИНА →", Vector2(663, 148), 11, Color("2d3542"))
	box(858, 157, 84, 139, Color("1d2732"))
	text_at("ПЛАТФОРМА →", Vector2(835, 151), 9, Color("eee3b9"))


func _metro_platform() -> void:
	# Идентичный вид платформы ДО и ПОСЛЕ поездки!
	backdrop(Color("2c3845"))
	box(0, 105, 640, 180, Color("aba494"))

	# Облицовка стен плиткой
	for y: int in range(112, 275, 20):
		line([Vector2(0, y), Vector2(640, y)], Color("938c82"), 1.0)
		for x: int in range(0, 641, 40):
			line([Vector2(x, y), Vector2(x, y + 20)], Color("969085"), 1.0)

	# Плафоны освещения на потолке
	for x: int in [80, 284, 544]:
		box(x, 108, 96, 5, Color("f4f0d6"))
		_glow_at(x + 48, 112, 28)

	# Пол платформы и тактильная полоса безопасности
	floor_band(276, 360, Color("6a6a6e"))
	box(0, 294, 640, 4, GOLD)
	for x: int in range(0, 640, 28):
		line([Vector2(x, 299), Vector2(x - 24, 360)], Color("828085"), 1.0)

	# Выход в город
	box(0, 155, 60, 121, Color("28333e"))
	sign_text("ВЫХОД", Rect2(1, 138, 57, 13), 8, Color("e7e0be"))

	# Станционная лавочка
	var bench: Vector2 = chapter.PLATFORM_BENCH
	box(bench.x - 42, bench.y - 17, 84, 6, Color("7a5a42"))
	for y: int in range(-32, -18, 4):
		box(bench.x - 42, bench.y + y, 84, 3, Color("9a7856"))
	for x: int in [-30, 30]:
		box(bench.x + x, bench.y - 19, 4, 24, Color("343a43"))

	# Табличка «БИБЛИОТЕКА ИМЕНИ ПУШКИНА» над лавочкой
	box(88, 177, 266, 26, Color("283949"))
	box(88, 177, 266, 2, SILVER)
	box(88, 201, 266, 2, SILVER)
	sign_text("БИБЛИОТЕКА ИМЕНИ ПУШКИНА", Rect2(90, 180, 262, 20), 11, Color("f4ecda"))

	# КЛЮЧЕВОЙ ОРИЕНТИР 1: Сколотая бирюзовая плитка на стене
	var mark: Vector2 = chapter.PLATFORM_MARK
	box(mark.x, mark.y, 20, 19, Color("488289"))
	# Трещина и обнажившийся серый бетон
	polygon([mark, mark + Vector2(10, 0), mark + Vector2(0, 8)], Color("cfc4ad"))
	line([mark + Vector2(3, 3), mark + Vector2(12, 14)], Color("2d5257"), 1.5)

	# КЛЮЧЕВОЙ ОРИЕНТИР 2: Красная варежка у лавочки
	box(185, 248, 9, 6, AVANGARD_RED)
	box(191, 245, 5, 7, AVANGARD_RED)
	box(185, 253, 9, 2, Color("ffffff"))

	# Мраморные пилоны платформы
	box(366, 112, 14, 164, Color("c2bcac"))
	box(369, 112, 8, 164, Color("dcd7c8"))
	box(621, 112, 14, 164, Color("c2bcac"))
	box(624, 112, 8, 164, Color("dcd7c8"))


func _train_at_platform() -> void:
	# Номерной вагон метро у платформы (тип 81-717)
	var offset: float = chapter.train_offset
	draw_set_transform(Vector2(offset, 0.0))
	box(398, 156, 244, 120, Color("2b4860"))
	# Белая фирменная полоса
	box(398, 246, 244, 9, Color("e5ecea"))
	# Окна салона со светящимся интерьером
	box(404, 174, 36, 38, Color("202e3c"))
	box(532, 174, 92, 38, Color("202e3c"))
	_glow_at(422, 193, 22)
	_glow_at(578, 193, 28)

	# Раздвижные двери вагона
	box(444, 168, 79, 107, Color("3b5569"))
	if chapter.train_open:
		# Открытые двери
		box(449, 172, 68, 104, Color("141b24"))
		box(451, 172, 64, 3, Color("f4eccf"))
		box(449, 270, 68, 8, Color("baa88b"))
		# Теплый свет из открытого вагона
		_glow_at(483, 220, 36)
	else:
		line([Vector2(483, 168), Vector2(483, 275)], Color("1e2f3d"), 2.5)

	# Колесные тележки внизу
	for x: int in [422, 608]:
		draw_circle(Vector2(x, 278), 8.0, INK)
		draw_circle(Vector2(x, 278), 4.0, SILVER)

	draw_set_transform(Vector2.ZERO)


func _train_lamp(x: float) -> void:
	box(x, 110, 8, 114, Color("45525a"))
	box(x - 6, 142, 20, 3, Color("f4df96"))
	_glow_at(x + 4, 143, 14)


func _train_ride() -> void:
	# Движение поезда в тоннеле Омского метро
	backdrop(Color("161a22"))
	box(0, 90, 640, 158, Color("25303a"))
	var spd: float = sin(chapter.ride_progress * PI) * 2.0 + 0.4
	var travel: float = chapter.clock * 420.0 * spd if Settings.background_animations else 0.0
	var baked_strip := not _draw_native_scenery()
	if baked_strip and _train_strip == null and ResourceLoader.exists(TRAIN_STRIP_PATH):
		_train_strip = load(TRAIN_STRIP_PATH) as Texture2D
	if baked_strip and _train_strip != null:
		_draw_periodic_strip(_train_strip, Rect2(0, 100, 640, 124), travel + 80.0)
	else:
		for i: int in 18:
			_train_lamp(fposmod(i * 68.0 - travel, 780.0) - 80.0)

	# Колонны тоннеля
	for x: int in [2, 220, 438]:
		box(x, 78, 10, 184, Color("8f968e"))

	# Интерьер вагона
	floor_band(248, 360, Color("4a545a"))
	box(0, 76, 640, 8, Color("dedac9"))
	for x: int in [46, 118, 486, 556]:
		box(x, 246, 58, 28, Color("4f6276"))
		box(x, 224, 58, 22, Color("5b7289"))

	box(276, 231, 55, 21, Color("5b7289"))
	_gena(Vector2(302, 246), 47)
	line([Vector2(335, 78), Vector2(335, 265)], SILVER, 3)
	text_at("ОМСК", Vector2(290, 58), 14, Color("f2edd9"))


# -----------------------------------------------------------------------------
# АВТОБУС «ОМСК — ОМСК»
# -----------------------------------------------------------------------------

func _street_bus() -> void:
	# Городской автобус ЛиАЗ/ПАЗ маршрута «Омск — Омск»
	box(38, 214, 240, 75, Color("b8b49e"))
	box(40, 211, 238, 5, Color("dfd2b2"))
	box(39, 266, 239, 11, AVANGARD_RED)
	# Окна автобуса
	for x: int in [52, 92, 132, 246]:
		box(x, 225, 31, 28, Color("2d3d4d"))
		_glow_at(x + 15, 239, 14)

	# Открытая передняя дверь со светящимся теплым входом
	box(186, 224, 48, 64, Color("1d2632") if chapter.bus_open else COLD_GLASS)
	box(192, 279, 40, 4, Color("a89a80"))
	box(196, 285, 38, 3, Color("847a70"))

	# Колеса автобуса
	for x: int in [78, 252]:
		draw_circle(Vector2(x, 288), 13.0, Color("1d232c"))
		draw_circle(Vector2(x, 288), 6.0, Color("838885"))

	# Маршрутоуказатель «ОМСК — ОМСК»
	box(75, 213, 118, 13, Color("1f2732"))
	sign_text("24 · Омск — Омск", Rect2(76, 214, 116, 11), 9, GOLD)
	# Светящиеся передние фары
	box(40, 264, 4, 8, Color("fff8d2"))
	_glow_at(36, 268, 18)


func _bus_cabin() -> void:
	_paz_shell()
	_bus_24_night_windows()
	sign_text("24 · Омск — Омск", Rect2(204, 117, 232, 17), 11, INK)
	for x: int in [120, 205, 345, 392]:
		_paz_seat(x)
	for x: int in [43, 213, 289, 382, 551]:
		_paz_rail(x)


func _bus_24_night_windows() -> void:
	for x: int in [57, 227, 397]:
		box(x, 139, 148, 82, INK)
		for band_index: int in 8:
			var tone := Color("11182f").lerp(Color("304157"), band_index / 7.0)
			box(x + 4, 143 + band_index * 9, 140, 9, tone)
		for star: int in 12:
			var sx := x + 8 + posmod(x + star * 47, 132)
			var sy := 147 + posmod(x + star * 19, 53)
			var side := 2 if star % 4 == 0 else 1
			box(sx, sy, side, side, Color("c8d6e7") if side == 2 else Color("8091ab"))
		if x == 227:
			draw_circle(Vector2(x + 105, 165), 10, Color("e7e6d3"))
			draw_circle(Vector2(x + 109, 161), 9, Color("19223a"))
		box(x + 58, 141, 3, 77, Color("7d8c9c"))


func _bus_actions() -> void:
	if chapter.fare_paid == 3 and not chapter.reflection_ride:
		_paz_door(1.0)
		sign_text("ВОКЗАЛ", Rect2(569, 219, 53, 18), 8, INK)
	elif chapter.fare_paid == 2 and chapter.door_age >= 0:
		_paz_door(1.0 - clampf(chapter.door_age / 4.0, 0, 1))
	else:
		_paz_door(0.0)
	if not chapter.fare_started:
		return
	_coat_walker(443, 285, Color("86566f"), 0.0)
	if chapter.fare_paid >= 1:
		_coat_walker(214 if chapter.fare_paid == 1 else 171, 283, Color("547482"), 0.0)
		_coat_walker(495, 282, Color("765486"), 0.0)
	if chapter.fare_paid >= 2:
		_coat_walker(574, 288, Color("5d6661"), 0.0)
	if chapter.fare_pass_progress >= 0.0:
		var t: float = chapter.fare_pass_progress
		var token := Vector2(lerpf(chapter.fare_pass_origin, 495.0, t), 260.0 - sin(t * PI) * 23.0)
		draw_circle(token, 4, GOLD)
	if chapter.fare_paid == 0 and chapter.rail_held and absf(chapter.player.position.x - 289.0) < 42.0:
		var hand: Vector2 = chapter.player.position + Vector2(5, -9)
		if not Settings.background_animations:
			hand = hand.round()
		line([hand, Vector2(292, 260)], Color("dec3ac"), 3)
	if chapter.fare_paid < 3 and not chapter.fare_token_held and chapter.fare_pass_progress < 0.0:
		var token := Vector2(chapter.FARE_TOKEN_X[chapter.fare_paid], 282)
		draw_circle(token, 7, GOLD)
		draw_arc(token, 4, 0, TAU, 12, Color("8b6831"), 1.0)
	elif chapter.fare_paid >= 3:
		_gena(Vector2(376, 274), 39, Color("a7abb6"))
		line([Vector2(363, 253), Vector2(369, 247)], Color("decbaa"), 2.0)
	if chapter.reflection_ride:
		_gena(Vector2(348, 274), 39)
		var sway: float = sin(chapter.clock * 4.0) * 2.0
		if not Settings.background_animations:
			sway = roundf(sway)
		_gena(Vector2(348 + sway, 208), 34, Color(0.65, 0.8, 0.95, 0.45))
		_gena(Vector2(376 + sway, 208), 34, Color(0.62, 0.72, 0.89, 0.45))


func _gena(feet: Vector2, height: float, tint: Color = Color.WHITE) -> void:
	var frame: Texture2D = chapter.player.pose.frame_texture(&"idle")
	if frame == null:
		return
	var size: Vector2 = frame.get_size() * (height / frame.get_height())
	draw_texture_rect(frame, Rect2(feet - Vector2(size.x * 0.5, size.y), size), false, tint)


func _home() -> void:
	backdrop(Color("d8c8ad"))
	box(0, 196, 640, 100, Color("8d9b89"))
	floor_band(296, 360, Color("928171"))
	box(36, 129, 143, 95, Color("a9c8cc"))
	for x: int in [33, 102, 177]:
		box(x, 124, 5, 103, Color("656858"))
	box(33, 173, 149, 5, Color("656858"))
	box(405, 118, 144, 178, Color("4f4646"))


func _home_actions() -> void:
	box(413, 125, 128, 171, Color("191e29") if chapter.complete else Color("55493e"))
	if not chapter.complete:
		box(498, 211, 20, 3, GOLD)
		box(503, 219, 4, 6, INK)
		sign_text("15", Rect2(455, 147, 45, 22), 14, GOLD)
	var bag: Vector2 = chapter.player.position + Vector2(12, -1)
	box(bag.x, bag.y, 9, 10, Color("e4bc85"))
	draw_circle(bag + Vector2(2, 0), 2.5, Color("ba7e41"))
	draw_circle(bag + Vector2(7, 0), 2.5, Color("ba7e41"))
