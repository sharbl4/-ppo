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


func _draw() -> void:
	if actors:
		_live()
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


func _live() -> void:
	match chapter.place:
		chapter.Place.STANDS:
			_damir(Vector2(860, 283), false)
			_clipboard(Vector2(874, 252), 1.0)
			if chapter.puck_flew and not chapter.puck_picked:
				var t: float = chapter.puck_flight
				var pos := Vector2(874, 273).lerp(Vector2(805, 290), t)
				pos.y -= sin(t * PI) * 60.0
				_puck(pos)
			if not chapter.ticket_received:
				for i: int in 3:
					var pos := Vector2(734 + fposmod(chapter.clock * 29.0 + i * 84.0, 206.0), 282.0)
					_damir(pos, true)
		chapter.Place.ICE:
			var game: RefCounted = chapter.duel
			var dy: float = 18.0 if game.phase == 1 and game.released else 0.0
			_damir(game.damir - Vector2(0.0, dy), false)
			_goal_net(game.goal_y)
			_puck(game.puck)

			# Фаза 1: Линия прицела и дуга замаха Дамира
			if game.phase == 1 and not game.practice and not game.released:
				# Линия траектории будущего щелчка
				var warning := Color(0.9, 0.22, 0.24, 0.45)
				line([Vector2(game.LEFT, game.shot_lane), Vector2(game.damir.x - 12.0, game.shot_lane)], warning, 2)
				# Дуга таймера замаха над головой Дамира
				var arc_frac: float = minf(1.0, game.windup / 1.8)
				draw_arc(game.damir - Vector2(0.0, 32.0), 18.0, -PI, -PI + TAU * 0.5 * arc_frac, 24, ACCENT_GOLD, 3.0)
				_glow_at(game.damir.x - 14.0, game.shot_lane, 14.0)

			# Фаза 2: Упреждающий маркер движения створа
			if game.phase == 2:
				line([Vector2(game.GOAL_LINE + 14.0, game.goal_y), Vector2(game.GOAL_LINE + 14.0, game.next_goal_y)], Color("397ca3"), 2)
				polygon([Vector2(game.GOAL_LINE + 10.0, game.next_goal_y), Vector2(game.GOAL_LINE + 18.0, game.next_goal_y - 4.0), Vector2(game.GOAL_LINE + 18.0, game.next_goal_y + 4.0)], Color("397ca3"))

			# Линия клюшки Гены при удержании шайбы
			if game.held:
				line([game.skater + Vector2(2.0, -10.0), game.puck], Color("544237"), 3)
				# Легкий ориентир направления броска
				line([game.puck, game.puck + game.aim_direction * 18.0], Color(1.0, 1.0, 1.0, 0.35), 1.5)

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
		chapter.Place.PLATFORM:
			_train_at_platform()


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
	sign_text("%d:0" % chapter.score, Rect2(sx - 34, 62, 68, 20), 18, Color("ffea88"))
	draw_set_transform(Vector2.ZERO)


func _stands() -> void:
	backdrop(Color("0e121a"))
	_trusses(980)
	_sectors(980, 245)

	# Ледовая поверхность за бортом
	box(610, 242, 370, 54, Color("d2e7f0"))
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
	box(778, 275, 54, 21, Color("484b55"))
	box(782, 282, 6, 2, SILVER)

	# Защитное стекло над бортом
	for x: int in range(724, 980, 42):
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
	var net_x: float = 580.0
	var net_w: float = 26.0
	var net_h: float = 32.0
	# Сетка
	box(net_x, y - 16.0, net_w, net_h, Color(0.2, 0.3, 0.38, 0.55))
	for x: int in range(int(net_x) + 3, int(net_x + net_w), 4):
		line([Vector2(x, y - 15), Vector2(x, y + 15)], Color("ffffff"), 0.8)
	for dy: int in range(-14, 16, 4):
		line([Vector2(net_x + 1, y + dy), Vector2(net_x + net_w - 1, y + dy)], Color("ffffff"), 0.8)

	# Каркас ворот (красные металлические трубы)
	line([Vector2(net_x, y - 17), Vector2(net_x + net_w, y - 17), Vector2(net_x + net_w, y + 17), Vector2(net_x, y + 17)], AVANGARD_RED, 2.8)
	# Вертикальные стойки
	draw_circle(Vector2(net_x, y - 17), 2.2, Color("ffffff"))
	draw_circle(Vector2(net_x, y + 17), 2.2, Color("ffffff"))
	line([Vector2(net_x, y - 17), Vector2(net_x, y + 17)], Color("7a1a22"), 1.0)


func _puck(pos: Vector2) -> void:
	# Шайба с мягкой тенью и верхним бликом
	_ellipse(pos + Vector2(0, 2), Vector2(7, 3), Color(0.12, 0.18, 0.24, 0.35))
	_ellipse(pos, Vector2(5, 3), Color("16191f"))
	box(pos.x - 2, pos.y - 2, 4, 1.5, Color("8d97a5"))


func _damir(pos: Vector2, small: bool) -> void:
	# Дамир Шарипзянов в домашней форме «Авангарда» (номер 44, литера C)
	var scale_factor: float = 0.56 if small else 0.72
	draw_set_transform(pos, 0, Vector2.ONE * scale_factor)

	var windup: float = 0.0
	if chapter.place == chapter.Place.ICE and not chapter.duel.released:
		windup = minf(chapter.duel.windup / 1.8, 1.0)

	# Тень на льду
	_ellipse(Vector2(0, 1), Vector2(16, 4), Color(0.15, 0.22, 0.28, 0.30))

	# Коньки с белыми стаканами и стальными лезвиями
	box(-9, -8, 6, 8, AVANGARD_DARK)
	box(3, -8, 6, 8, AVANGARD_DARK)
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
	text_at("44", Vector2(-8, -31), 9, Color("ffffff"))
	text_at("C", Vector2(5, -36), 6, Color("ffffff"))

	# Руки и краги (перчатки)
	box(-15, -40, 5, 14, AVANGARD_RED)
	box(10, -39, 5, 14, AVANGARD_RED)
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
	draw_set_transform(pos)

	# Палитра Омской Птицы (в точности по картине Heiko Müller «Winged Doom»)
	var robe_base := Color("9a131b")
	var robe_light := Color("be1d26")
	var robe_dark := Color("5d0910")
	var robe_shadow := Color("360408")
	var face_dark := Color("0a0406")
	var eye_rim := Color("cc1822")
	var eye_glow := Color("ff3338")
	var eye_core := Color("ffa0a0")
	var beak_top := Color("d89832")
	var beak_light := Color("ebb248")
	var beak_bot := Color("9c6418")
	var beak_seam := Color("381f08")
	var pack_color := Color("422a18")
	var pack_strap := Color("26170d")

	var breathe: float = sin(chapter.clock * 2.2) * 1.0

	# 1. Рюкзак за спиной (виден слева)
	polygon([
		Vector2(-19, -42 + breathe), Vector2(-7, -44 + breathe),
		Vector2(-6, -18), Vector2(-20, -20)
	], pack_strap)
	box(-20, -40 + breathe, 13, 20, pack_color)
	# Клапан рюкзака и пряжка
	polygon([
		Vector2(-21, -41 + breathe), Vector2(-7, -42 + breathe),
		Vector2(-9, -32 + breathe), Vector2(-21, -32 + breathe)
	], pack_strap)
	box(-16, -33 + breathe, 4, 3, GOLD)
	# Ремни рюкзака
	line([Vector2(-13, -42 + breathe), Vector2(-2, -37 + breathe), Vector2(-2, -24)], pack_strap, 2.0)

	# 2. Крылья
	if carrying:
		# В полете — большие раскинутые алые крылья Омской Птицы
		var wing: float = sin(flap) * 15.0
		# Дальнее крыло (левое/заднее)
		polygon([
			Vector2(-10, -38), Vector2(-46, -60.0 - wing), Vector2(-86, -44.0 - wing),
			Vector2(-72, -18.0 - wing * 0.5), Vector2(-20, -22)
		], robe_dark)
		for i: int in 7:
			var fx: float = -22.0 - i * 8.5
			var fy: float = -28.0 - wing * 0.4
			line([Vector2(fx, fy), Vector2(fx - 14.0, -8.0 - i * 2.5 - wing * 0.6)], robe_shadow, 3.0)
			line([Vector2(fx, fy), Vector2(fx - 12.0, -10.0 - i * 2.5 - wing * 0.6)], robe_base, 1.5)

		# Ближнее крыло (правое/переднее)
		polygon([
			Vector2(6, -38), Vector2(44, -64.0 - wing), Vector2(92, -40.0 - wing),
			Vector2(76, -12.0 - wing * 0.5), Vector2(16, -18)
		], robe_light)
		for i: int in 7:
			var fx: float = 24.0 + i * 9.0
			var fy: float = -32.0 - wing * 0.4
			line([Vector2(fx, fy), Vector2(fx + 16.0, -6.0 - i * 2.5 - wing * 0.6)], robe_dark, 3.0)
			line([Vector2(fx, fy), Vector2(fx + 14.0, -8.0 - i * 2.5 - wing * 0.6)], robe_light, 1.5)
	else:
		# В стойке — сложенные рукава балахона / опущенные крылья
		# Дальний край плаща
		polygon([
			Vector2(-16, -38 + breathe), Vector2(-22, -18),
			Vector2(-18, 0), Vector2(-12, 0)
		], robe_dark)

	# 3. Основной объем тела и балахона (ниспадающий алый плащ)
	# Теневая подложка
	polygon([
		Vector2(-16, -42 + breathe), Vector2(14, -42 + breathe),
		Vector2(19, 2), Vector2(-19, 2)
	], robe_shadow)

	# Объем плаща со складками
	polygon([
		Vector2(-15, -40 + breathe), Vector2(-4, -40 + breathe),
		Vector2(-7, 1), Vector2(-18, 1)
	], robe_dark)
	polygon([
		Vector2(-5, -40 + breathe), Vector2(8, -40 + breathe),
		Vector2(10, 1), Vector2(-7, 1)
	], robe_base)
	polygon([
		Vector2(7, -40 + breathe), Vector2(14, -40 + breathe),
		Vector2(18, 1), Vector2(9, 1)
	], robe_light)

	# Вертикальные светотеневые складки ткани
	line([Vector2(-6, -38 + breathe), Vector2(-8, 0)], robe_dark, 2.0)
	line([Vector2(0, -38 + breathe), Vector2(-1, 0)], robe_light, 1.5)
	line([Vector2(6, -38 + breathe), Vector2(7, 0)], robe_dark, 2.0)
	line([Vector2(11, -38 + breathe), Vector2(14, 0)], robe_light, 1.5)

	# Подол плаща
	polygon([
		Vector2(-19, 1), Vector2(-11, -1), Vector2(-2, 2),
		Vector2(7, -1), Vector2(15, 2), Vector2(19, 0),
		Vector2(18, 3), Vector2(-18, 3)
	], robe_shadow)

	# Если стоит — выраженный рукав на переднем плане
	if not carrying:
		polygon([
			Vector2(5, -36 + breathe), Vector2(16, -34 + breathe),
			Vector2(16, -14), Vector2(7, -12)
		], robe_light)
		polygon([
			Vector2(7, -12), Vector2(16, -14),
			Vector2(14, -10), Vector2(9, -10)
		], robe_shadow)
		# Складки локтя
		line([Vector2(7, -24 + breathe), Vector2(14, -22 + breathe)], robe_dark, 1.5)

	# 4. Пелерина / плечи капюшона
	polygon([
		Vector2(-18, -36 + breathe), Vector2(16, -36 + breathe),
		Vector2(17, -28 + breathe), Vector2(-19, -28 + breathe)
	], robe_base)
	line([Vector2(-19, -28 + breathe), Vector2(17, -28 + breathe)], robe_dark, 1.5)

	# 5. Капюшон с характерными остроконечными гребнями (как у Heiko Müller's Winged Doom)
	polygon([
		Vector2(-16, -38 + breathe), Vector2(-17, -52 + breathe),
		Vector2(-14, -66 + breathe), # левый верхний зубец
		Vector2(-8, -58 + breathe),
		Vector2(-2, -72 + breathe),  # центральный высокий зубец
		Vector2(4, -59 + breathe),
		Vector2(10, -68 + breathe),  # правый зубец
		Vector2(12, -54 + breathe),
		Vector2(16, -42 + breathe),
		Vector2(15, -34 + breathe), Vector2(-16, -34 + breathe)
	], robe_base)

	# Светотень на гребнях капюшона
	polygon([
		Vector2(-17, -52 + breathe), Vector2(-14, -66 + breathe),
		Vector2(-8, -58 + breathe), Vector2(-12, -48 + breathe)
	], robe_dark)
	polygon([
		Vector2(-8, -58 + breathe), Vector2(-2, -72 + breathe),
		Vector2(2, -60 + breathe), Vector2(-3, -50 + breathe)
	], robe_light)
	polygon([
		Vector2(4, -59 + breathe), Vector2(10, -68 + breathe),
		Vector2(12, -54 + breathe), Vector2(6, -48 + breathe)
	], robe_light)

	# 6. Чёрная зловещая пустота лица внутри капюшона
	polygon([
		Vector2(-7, -54 + breathe), Vector2(8, -54 + breathe),
		Vector2(11, -44 + breathe), Vector2(8, -36 + breathe),
		Vector2(-6, -36 + breathe), Vector2(-9, -44 + breathe)
	], face_dark)
	_ellipse(Vector2(1, -45 + breathe), Vector2(17, 17), face_dark)

	# Окантовка капюшона вокруг лица
	line([
		Vector2(-8, -36 + breathe), Vector2(-11, -45 + breathe),
		Vector2(-7, -55 + breathe), Vector2(8, -55 + breathe),
		Vector2(12, -45 + breathe), Vector2(8, -36 + breathe)
	], robe_dark, 2.0)

	# 7. Зловещие светящиеся красные глаза
	var eye_l := Vector2(-2.5, -47.0 + breathe)
	var eye_r := Vector2(5.5, -46.0 + breathe)

	# Ореол свечения
	_ellipse(eye_l, Vector2(7, 7), Color(0.9, 0.1, 0.1, 0.3))
	_ellipse(eye_r, Vector2(7, 7), Color(0.9, 0.1, 0.1, 0.3))

	# Глазные диски
	_ellipse(eye_l, Vector2(4.5, 4.5), eye_rim)
	_ellipse(eye_r, Vector2(4.5, 4.5), eye_rim)
	_ellipse(eye_l, Vector2(3.0, 3.0), eye_glow)
	_ellipse(eye_r, Vector2(3.0, 3.0), eye_glow)
	# Светящаяся яркая сердцевина
	_ellipse(eye_l + Vector2(0.5, -0.5), Vector2(1.5, 1.5), eye_core)
	_ellipse(eye_r + Vector2(0.5, -0.5), Vector2(1.5, 1.5), eye_core)

	# 8. Длинный мощный птичий клюв (направлен вправо-вперед)
	polygon([
		Vector2(3, -45 + breathe),
		Vector2(26, -42 + breathe),
		Vector2(28, -40 + breathe),
		Vector2(3, -41 + breathe)
	], beak_top)
	line([Vector2(4, -44 + breathe), Vector2(26, -42 + breathe)], beak_light, 1.5)
	line([Vector2(3, -41 + breathe), Vector2(28, -40 + breathe)], beak_seam, 1.5)
	polygon([
		Vector2(3, -41 + breathe),
		Vector2(28, -40 + breathe),
		Vector2(22, -37 + breathe),
		Vector2(4, -37 + breathe)
	], beak_bot)
	line([Vector2(4, -37 + breathe), Vector2(22, -37 + breathe)], beak_seam, 1.0)

	# 9. Гена на спине (в полете)
	if carrying:
		polygon([
			Vector2(-22, -48 + breathe), Vector2(-10, -48 + breathe),
			Vector2(-9, -32 + breathe), Vector2(-22, -32 + breathe)
		], Color("506346"))
		line([Vector2(-14, -42 + breathe), Vector2(-5, -40 + breathe)], Color("506346"), 3.0)
		box(-6, -42 + breathe, 3, 3, Color("252a30"))
		box(-19, -57 + breathe, 8, 8, Color("d4af8f"))
		box(-21, -64 + breathe, 11, 7, Color("4a3934"))
		box(-22, -58 + breathe, 13, 3, Color("7d6b63"))
		var flutter: float = sin(chapter.clock * 9.0) * 5.0
		line([Vector2(-21, -48 + breathe), Vector2(-34, -46 + flutter), Vector2(-48, -50 - flutter)], AVANGARD_RED, 3.0)
		line([Vector2(-23, -47 + breathe), Vector2(-36, -45 + flutter)], INK, 2.5)

	draw_set_transform(Vector2.ZERO)


func _flight() -> void:
	# Панорама вечернего Омска: закатное небо, замерзший Иртыш, метромост и библиотека Пушкина
	backdrop(Color("26384f"))
	# Закатный градиент неба
	for y: int in range(0, 240, 4):
		var t: float = pow(y / 240.0, 1.8)
		box(0, y, 2200, 4, Color("26384f").lerp(Color("ba8a8e"), t * 0.75))

	# Силуэты дальнего города и светящиеся вечерние окна
	for x: int in range(0, 2200, 72):
		var h: float = 22.0 + posmod(x * 7, 48)
		box(x, 239.0 - h, 56, h, Color("4a5468"))
		box(x + 2, 239.0 - h, 52, 2, Color("7b869d"))
		for row: int in range(4, int(h) - 6, 8):
			for dx: int in range(6, 50, 10):
				var lit: bool = ((x + dx + row) % 5 == 0)
				box(x + dx, 242.0 - h + row, 3, 3, Color("ffdf96") if lit else Color("363e4d"))

	# Берега Иртыша и река
	polygon([Vector2(0, 260), Vector2(620, 236), Vector2(760, 287), Vector2(810, 360), Vector2(0, 360)], Color("8ba0b0"))
	# Река Иртыш (темный лед с полыньями)
	polygon([Vector2(620, 236), Vector2(1260, 231), Vector2(1430, 360), Vector2(810, 360)], Color("28394e"))
	polygon([Vector2(1260, 231), Vector2(2200, 259), Vector2(2200, 360), Vector2(1430, 360)], Color("95aab8"))
	for x: int in range(710, 1380, 24):
		line([Vector2(x, 284 + x % 35), Vector2(x + 32, 284 + x % 35)], Color("455a73"), 1.5)

	# Остров на Иртыше
	polygon([Vector2(850, 241), Vector2(995, 235), Vector2(1050, 247), Vector2(915, 256)], Color("6c8088"))
	for x: int in range(860, 1040, 16):
		_fir(x, 246, 18 + x % 10)

	# Мост имени 60-летия Победы (метромост)
	for x: int in range(740, 1480, 88):
		# Опоры-быки
		polygon([Vector2(x - 5, 309), Vector2(x + 11, 309), Vector2(x + 14, 355), Vector2(x - 8, 355)], Color("5c6778"))
		box(x - 3, 309, 12, 45, Color("768294"))
	# Пролетные фермы моста
	line([Vector2(720, 309), Vector2(1490, 309)], Color("9aa5b3"), 6)
	line([Vector2(720, 303), Vector2(1490, 303)], Color("3d4b5d"), 2)
	# Огни моста
	for x: int in range(730, 1480, 32):
		_glow_at(x, 304, 8)
		box(x, 304, 2, 2, GOLD)
	text_at("МОСТ ИМ. 60-ЛЕТИЯ ПОБЕДЫ", Vector2(930, 332), 9, Color("e4e7eb"))

	# Библиотека Пушкина на правом берегу
	box(1530, 180, 220, 75, Color("b2a394"))
	for x: int in range(1542, 1735, 22):
		box(x, 188, 11, 52, Color("5a5864"))
		box(x + 12, 186, 6, 62, Color("cbb99e"))
		# Ниши со скульптурами на фасаде библиотеки
		box(x + 14, 206, 3, 24, Color("655b57"))
		draw_circle(Vector2(x + 15.5, 203), 2.5, Color("655b57"))
	box(1526, 176, 228, 6, Color("dcd0bb"))
	text_at("БИБЛИОТЕКА ИМ. ПУШКИНА", Vector2(1545, 170), 10, Color("ede6d5"))
	text_at("ИРТЫШ", Vector2(1040, 276), 16, Color("bccbd4"))
	text_at("ЛЕВЫЙ БЕРЕГ", Vector2(330, 278), 12, Color("e4e3d4"))


# -----------------------------------------------------------------------------
# ВХОД В МЕТРО
# -----------------------------------------------------------------------------

func _metro_entry() -> void:
	backdrop(Color("32435a"))
	box(0, 168, 960, 128, Color("5c697c"))

	# Фасад библиотеки Пушкина позади входа
	box(0, 115, 295, 148, Color("a89c90"))
	box(0, 112, 302, 8, Color("c8bcab"))
	for x: int in range(12, 290, 30):
		box(x, 132, 17, 88, Color("4c5361"))
		box(x + 19, 122, 6, 118, Color("cbb9a3"))
	text_at("БИБЛИОТЕКА ИМЕНИ ПУШКИНА", Vector2(12, 107), 10, Color("eae1cd"))

	# Эстакада улицы Фрунзе вдалеке
	for x: int in range(310, 960, 85):
		box(x, 172, 8, 88, Color("76808e"))
	line([Vector2(302, 170), Vector2(960, 170)], Color("aab2ba"), 8)

	# Заснеженная площадь
	box(0, 296, 960, 210, Color("a8b2bf"))
	for x: int in range(0, 480, 24):
		line([Vector2(x, 296), Vector2(x - 26, 485)], Color("959fae"), 0.8)

	# Павильон Омского метро (арочный навес и лестница вниз)
	polygon([Vector2(498, 296), Vector2(800, 422), Vector2(845, 438), Vector2(845, 500), Vector2(497, 500)], Color("56545c"))
	for x: int in range(500, 801, 15):
		var y: float = chapter.floor_y(x)
		box(x, y - 1, 15, 4, Color("b0ac9f"))
		line([Vector2(x, y + 3), Vector2(x + 15, y + 3)], Color("3d3d46"), 1.2)

	# Гранитный парапет лестницы
	polygon([Vector2(477, 270), Vector2(508, 270), Vector2(818, 396), Vector2(849, 396), Vector2(849, 425), Vector2(477, 292)], Color("868280"))
	line([Vector2(493, 268), Vector2(813, 400)], Color("dcdcd2"), 2.5)
	line([Vector2(489, 259), Vector2(809, 391)], Color("94a0a5"), 2.0)
	for x: int in range(500, 809, 42):
		var y: float = chapter.floor_y(x)
		line([Vector2(x, y - 31), Vector2(x, y - 6)], Color("c0c3bf"), 1.5)

	# Арочный купол перехода
	var roof: Array[Vector2] = []
	for i: int in 30:
		var t: float = i / 29.0
		roof.append(Vector2(478.0 + t * 372.0, 269.0 - sin(t * PI) * 78.0 + t * 126.0))
	line(roof, Color("b2b4a5"), 9)
	line(roof, Color("48555e"), 5)
	for i: int in range(2, 28, 3):
		var p: Vector2 = roof[i]
		line([p, p + Vector2(10, 28)], Color("8fa2a6"), 2)
		box(p.x + 4, p.y + 12, 10, 3, Color("fff1b8"))
		_glow_at(p.x + 9, p.y + 14, 16)

	# Входной портал в переход
	box(811, 368, 54, 58, Color("1e2834"))
	box(808, 350, 62, 14, Color("cda84b"))
	sign_text("ПЕРЕХОД", Rect2(808, 351, 62, 12), 8, INK)

	# Уличные фонари
	for x: int in [333, 920]:
		_avenue_lamp(x, 291, 92)

	if chapter.bus_open:
		_street_bus()


# -----------------------------------------------------------------------------
# ПЕРЕХОД И ПЛАТФОРМА МЕТРО
# -----------------------------------------------------------------------------

func _passage() -> void:
	backdrop(Color("585456"))
	box(0, 123, 960, 173, Color("aba092"))
	# Керамическая плитка на стенах
	for y: int in range(134, 289, 20):
		line([Vector2(0, y), Vector2(960, y)], Color("928a80"), 1.0)
		for x: int in range(0, 960, 40):
			line([Vector2(x, y), Vector2(x, y + 20)], Color("978f84"), 1.0)

	# Светильники и стенды «Проект М»
	for x: int in range(20, 960, 110):
		box(x, 122, 68, 4, Color("f4efd8"))
		_glow_at(x + 34, 125, 20)
		box(x + 12, 165, 52, 68, Color("49505c"))
		box(x + 15, 168, 46, 62, Color("b0b2a6"))

	box(0, 296, 960, 64, Color("656365"))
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
	box(0, 276, 640, 84, Color("6a6a6e"))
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


func _train_ride() -> void:
	# Движение поезда в тоннеле Омского метро
	backdrop(Color("161a22"))
	box(0, 90, 640, 158, Color("25303a"))
	var spd: float = sin(chapter.ride_progress * PI) * 2.0 + 0.4
	# Мелькающие кабели и светильники на тюбингах тоннеля
	for i: int in 18:
		var x: float = fposmod(i * 68.0 - chapter.clock * 420.0 * spd, 780.0) - 80.0
		box(x, 110, 8, 114, Color("45525a"))
		box(x - 6, 142, 20, 3, Color("f4df96"))
		_glow_at(x + 4, 143, 14)

	# Колонны тоннеля
	for x: int in [2, 220, 438]:
		box(x, 78, 10, 184, Color("8f968e"))

	# Интерьер вагона
	box(0, 248, 640, 112, Color("4a545a"))
	box(0, 76, 640, 8, Color("dedac9"))
	for x: int in [46, 118, 486, 556]:
		box(x, 246, 58, 28, Color("4f6276"))
		box(x, 224, 58, 22, Color("5b7289"))

	# Гена сидит в вагоне
	box(290, 174, 19, 64, Color("5c6d4e"))
	box(293, 161, 14, 15, Color("cca98e"))
	box(292, 157, 16, 5, Color("58443c"))
	line([Vector2(294, 238), Vector2(293, 272)], INK, 5)
	line([Vector2(305, 238), Vector2(311, 272)], INK, 5)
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
	box(186, 224, 48, 64, Color("1d2632"))
	box(192, 279, 40, 4, Color("a89a80"))
	box(196, 285, 38, 3, Color("847a70"))
	# Кондуктор Галина Петровна в салоне у дверей
	box(202, 240, 12, 26, Color("7d5964"))
	box(202, 230, 12, 11, Color("b89a85"))
	box(202, 228, 12, 3, Color("ccbaa5"))
	_glow_at(208, 250, 26)

	# Колеса автобуса
	for x: int in [78, 252]:
		draw_circle(Vector2(x, 288), 13.0, Color("1d232c"))
		draw_circle(Vector2(x, 288), 6.0, Color("838885"))

	# Маршрутоуказатель «ОМСК — ОМСК»
	box(75, 213, 118, 13, Color("1f2732"))
	sign_text("ОМСК — ОМСК", Rect2(76, 214, 116, 11), 9, GOLD)
	# Светящиеся передние фары
	box(40, 264, 4, 8, Color("fff8d2"))
	_glow_at(36, 268, 18)


func _bus_cabin() -> void:
	_train_ride()
	box(0, 90, 640, 154, Color("2f445a"))
	box(0, 235, 640, 8, Color("947c64"))
	for x: int in [24, 199, 424, 615]:
		box(x, 84, 8, 160, Color("b9b29e"))
	text_at("ОМСК — ОМСК", Vector2(220, 148), 26, Color("fff0c8"))
	text_at("Посадка сохранена", Vector2(236, 187), 14, Color("dce4d8"))
