extends "res://levels/story/neftyaniki_view.gd"

const EXERCISE = preload("res://levels/story/campus_exam.gd")
const CAST = preload("res://levels/story/campus_cast.gd")
const CHALK: Color = Color("e6eee2")
const GREEN: Color = Color("9edac4")
const AMBER: Color = Color("f3c784")
const BLUE_WAVE: Color = Color("9bcbea")
const BOARD: Color = Color("294744")
const STONE: Color = Color("777975")
const GLASS_DUSK: Color = Color("536a85")

var dynamic: bool = false
var cctv: bool = false
var animate_porch: bool = false:
	set(value):
		animate_porch = value
		if is_node_ready():
			_apply_graphics()
var _record_time: float = 0.0
var _porch_phase: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Settings.graphics_changed.connect(_apply_graphics)
	_apply_graphics()


func _apply_graphics() -> void:
	queue_redraw()
	set_process(dynamic or (animate_porch and Settings.background_animations))
	if animate_porch and not Settings.background_animations:
		_porch_phase = 0.0
		queue_redraw()


func _process(delta: float) -> void:
	if dynamic and cctv:
		_record_time += delta
		queue_redraw()
	elif _record_time != 0.0:
		_record_time = 0.0
		queue_redraw()

	if animate_porch:
		var phase: float = ambient_time(chapter.clock)
		if phase != _porch_phase:
			_porch_phase = phase
			queue_redraw()

func _draw() -> void:
	var width: int = chapter.WIDTHS[chapter.place]
	if dynamic:
		match chapter.place:
			chapter.Place.EXAM_ROOM: _exam_chalk()
			chapter.Place.LAB: _lab_motion()
			chapter.Place.LOBBY: _gate_motion()
		return
	if _draw_prepared_background():
		return
	match chapter.place:
		chapter.Place.FLOOR4: _fourth_floor(width)
		chapter.Place.FLOOR3: _main_interior(width, 3)
		chapter.Place.FLOOR2: _main_interior(width, 2)
		chapter.Place.EXAM_ROOM: _classroom(width)
		chapter.Place.LAB: _lab(width)
		chapter.Place.LOBBY: _main_interior(width, 1)
		chapter.Place.VESTIBULE: _vestibule(width)
		chapter.Place.PORCH: _porch(width)


func _fourth_floor(width: int) -> void:
	_main_interior(width, 4)
	for x: int in [644, 866, 1060]:
		box(x - 4, 123, 15, 168, Color("a8a498"))
		box(x, 123, 8, 168, Color("e2dbcb"))
	_door(chapter.EXAM_DOOR - 32, 149, 64, false)
	_door(chapter.LAB_DOOR - 32, 149, 64, false)
	_placard("ПЕРЕСДАЧА", chapter.EXAM_DOOR, 130, 94)
	_placard("Г‑415Г", chapter.LAB_DOOR, 130, 78)
	box(802, 167, 48, 64, Color("a6957c"))
	box(805, 170, 42, 58, Color("706d62"))
	for index: int in 5:
		box(809 + index % 2 * 14, 174 + index * 9, 16, 13, Color("e3dec7"))
		box(811 + index % 2 * 14, 177 + index * 9, 11, 1, STONE)
	if not chapter.exam_passed:
		_person(673, 294, Color("616f61"), Color("4d4237"))
		box(679, 264, 12, 8, Color("d6c49e"))
		box(685, 265, 1, 6, Color("a2917a"))
		_person(755, 294, Color("566779"), Color("303943"))
		box(744, 265, 4, 16, Color("a97a61"))


func _room_shell(width: int, tint: Color) -> void:
	backdrop(tint.darkened(0.16))
	band(103, 263, tint)
	band(263, 296, tint.darkened(0.12))
	band(296, chapter.camera.limit_bottom + 2, STONE)
	for x: int in range(-55, width + 80, 46):
		line([Vector2(x, 296), Vector2(x + (x - width * 0.5) * 0.25, 375)], STONE.darkened(0.19))
	for y: int in [298, 317, 347, 370]:
		band(y, y + 1, STONE.lightened(0.11))
	for x: int in range(76, width, 145):
		box(x, 96, 64, 4, Color("d9d8c9"))
		box(x + 3, 100, 58, 3, Color("ffefc5"))
		polygon([Vector2(x + 5, 103), Vector2(x + 59, 103), Vector2(x + 80, 261),
			Vector2(x - 16, 261)], Color(1, 0.97, 0.81, 0.055))


func _placard(caption: String, center: float, top: float, width: float, size: int = 10) -> void:
	var area := Rect2(center - width * 0.5, top, width, 16)
	draw_rect(area, DUSK)
	sign_text(caption, area, size)


func _window(x: float, y: float, w: float, h: float, evening: bool = false) -> void:
	box(x - 4, y - 4, w + 8, h + 10, Color("9a9788"))
	box(x, y, w, h, Color("e3dfcc"))
	box(x + 4, y + 4, w - 8, h - 8, GLASS_DUSK if evening else Color("8ea6ae"))
	box(x + 4, y + h * 0.53, w - 8, h * 0.41, Color("ae8c88") if evening else Color("a8b8b5"))
	box(x + w * 0.49, y + 2, 3, h - 4, Color("e3dfcc"))
	box(x + 2, y + h * 0.5, w - 4, 3, Color("e3dfcc"))


func _classroom(width: int) -> void:
	_room_shell(width, Color("c9c3ae"))
	_window(131, 128, 101, 105)
	_door(39, 151, 49, false)
	_placard("В КОРИДОР", 64, 130, 82, 8)
	box(254, 123, 329, 104, Color("917660"))
	box(259, 128, 319, 94, BOARD)
	box(259, 215, 319, 3, Color("54726b"))
	box(250, 226, 336, 6, Color("796658"))
	box(548, 223, 19, 3, CHALK)
	_desk(565, 268, 48, 28, Color("807060"))
	box(575, 265, 20, 3, Color("af746a"))
	_cast_member(625, 296, CAST.TEACHER)
	_desk(161, 258, 78, 38, Color("9e815e"))
	_desk(369, 268, 75, 28, Color("aa8b69"))


func _desk(x: float, y: float, w: float, h: float, tint: Color) -> void:
	box(x + 6, y + 6, 4, h - 6, Color("515856"))
	box(x + w - 10, y + 6, 4, h - 6, Color("515856"))
	box(x, y, w, 7, tint)
	box(x, y + 6, w, 3, tint.darkened(0.27))
	box(x + 10, y + 9, w - 20, 7, tint.darkened(0.18))


func _exam_chalk() -> void:
	var state: RefCounted = chapter.exam
	var desk: Rect2 = EXERCISE.DESK
	match state.phase:
		EXERCISE.Phase.DERIVATIVE:
			_desk(desk.position.x, desk.position.y, desk.size.x, desk.size.y, Color("b0956c"))
			_placard("УКРЫТИЕ", desk.get_center().x, 244, 81, 8)
			sign_text("ПРОИЗВОДНАЯ  /  f(x) = x²", Rect2(270, 132, 298, 22), 15, CHALK)
			sign_text("f′(1) = 2   →   y = 2x − 1", Rect2(270, 152, 207, 23), 13, CHALK)
			var curve: Array[Vector2] = []
			for sample: int in range(-9, 10):
				curve.append(Vector2(522 + sample * 3, 204 - sample * sample * 0.53))
			line(curve, CHALK, 2)
			line([Vector2(527, 209), Vector2(558, 155)], AMBER, 2)
			draw_circle(Vector2(537, 191), 3.0, AMBER)
			var target: float = state.target
			if state.beat() < 2:
				var fill := Color(0.95, 0.55, 0.28, 0.40 if state.beat() == 1 else 0.19)
				box(target - 34, 255, 68, 41, fill)
				box(target - 34, 293, 68, 3, AMBER)
				line([Vector2(554, 172), Vector2(target, 280)], AMBER, 5 if state.beat() == 1 else 1)
				sign_text("!", Rect2(target - 10, 230, 20, 20), 17, AMBER)
			else:
				marker(EXERCISE.BOARD_X, 246, "СТЕРЕТЬ", GREEN)
		EXERCISE.Phase.LIMIT:
			sign_text("ПРЕДЕЛ  /  f(x) = (x² − 4)/(x − 2)", Rect2(263, 130, 313, 24), 13, CHALK)
			sign_text("x → 2⁻ : 4     =     4 : x → 2⁺", Rect2(262, 154, 316, 20), 13, GREEN)
			var wave: Rect2 = state.wave()
			if wave.has_area():
				var left: bool = state.beat() == 1
				draw_rect(wave, BLUE_WAVE if left else AMBER)
				sign_text("2⁻ →" if left else "← 2⁺", wave, 12, BOARD)
			elif state.beat() in [0, 3]:
				var left: bool = state.beat() == 0
				marker(100 if left else 554, 247 if left else 202, "→ СЛЕВА" if left else "СПРАВА ←", BLUE_WAVE if left else AMBER)
			else:
				marker(EXERCISE.BOARD_X, 113, "ПАУЗА", GREEN)
		EXERCISE.Phase.DISCONTINUITY, EXERCISE.Phase.PASSED:
			var restored: bool = state.phase == EXERCISE.Phase.PASSED
			sign_text("РАЗРЫВ  /  f(x) = x, x ≠ 2", Rect2(265, 131, 306, 22), 15, CHALK)
			sign_text("f(2) = 2 · ЗАЧТЕНО" if restored else "lim f(x) = 2    •    f(2) не задана",
				Rect2(265, 153, 306, 22), 12, GREEN if restored else CHALK)
			var piece := Vector2(359, 224)
			draw_arc(piece, 5, 0, TAU, 16, AMBER, 2)
			if restored:
				line([Vector2(330, 222), Vector2(388, 222)], GREEN, 4)
				draw_circle(piece, 4, GREEN)
			else:
				if state.has_piece:
					marker(EXERCISE.BOARD_X, 113, "ВЕРНУТЬ ТОЧКУ", GREEN)
				else:
					draw_circle(Vector2(303, 213 + sin(chapter.clock * 4) * 2), 5, AMBER)
	for panel: Rect2 in state.platforms():
		draw_rect(panel, Color("526f68"))
		box(panel.position.x, panel.position.y, panel.size.x, 2, GREEN)
		box(panel.position.x + 4, panel.position.y + 4, panel.size.x - 8, 1, Color("759287"))


func marker(x: float, y: float, text: String, tint: Color) -> void:
	var width: float = maxf(62, FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 12)
	var region := Rect2(x - width * 0.5, y, width, 16)
	draw_rect(region, INK)
	box(region.position.x, y + 15, width, 1, tint)
	sign_text(text, region, 9, tint)


func _lab(width: int) -> void:
	_room_shell(width, Color("c9cec4"))
	_door(36, 151, 50, false)
	_placard("Г‑415Г", 62, 130, 74)
	for x: int in [121, 251, 382]:
		_window(x, 124, 103, 100, true)
		for offset: int in range(6, 100, 11):
			box(x + offset, 126, 2, 90, Color("c3c8bd"))
		box(x + 9, 231, 84, 15, Color("c4c1af"))
		for fin: int in range(14, 90, 8):
			box(x + fin, 234, 2, 10, Color("a4a59a"))
	box(563, 121, 98, 82, Color("7b877e"))
	box(568, 126, 88, 69, Color("d5dace"))
	sign_text("Г‑415Г", Rect2(568, 126, 88, 69), 16, Color("697a76"))
	for x: int in [108, 235, 362]:
		_desk(x, 231, 116, 29, Color("a79577"))
		_computer(x + 17, 230, 30, false)
		_computer(x + 68, 230, 30, false)
	for x: int in [116, 242, 450, 576]:
		_desk(x, 265, 109, 32, Color("ab9476"))
		_computer(x + 4, 264, 28, false)
		_computer(x + 47, 264, 55 if x >= 450 else 34, x == 450)
	_cast_member(431, 296, "Август")
	_cast_member(569, 296, "Антон")


func _cast_member(x: float, floor_y: float, speaker: String) -> void:
	var sprite: Texture2D = CAST.SPRITES[speaker]
	box(x - 8, floor_y - 1, 16, 2, Color(0.12, 0.15, 0.16, 0.24))
	draw_texture(sprite, Vector2(x - sprite.get_width() / 2.0, floor_y - sprite.get_height()))


func _computer(x: float, y: float, w: float, active: bool) -> void:
	box(x, y - 31, w, 24, Color("333b3d"))
	box(x + 3, y - 28, w - 6, 17, Color("7c8983") if active else Color("212b31"))
	box(x + w * 0.48, y - 7, 4, 7, INK)
	box(x + 3, y - 2, w - 6, 2, Color("67706a"))
	box(x + w - 7, y - 10, 2, 2, GREEN if active else Color("59635d"))
	box(x + w + 4, y - 17, 6, 17, Color("4c554f"))


func _lab_motion() -> void:
	box(501, 236, 47, 17, Color("c9c2af"))
	box(505, 238, 7, 8, Color("839da7"))
	box(517, 240, 5, 10, Color("866a55"))
	box(541, 239, 5, 11, Color("657b6d"))
	box(501, 250, 18, 3, STONE)
	box(531, 250, 17, 3, STONE)
	if Progress.campus_editor_completed:
		box(519, 250, 12, 3, STONE)
	box(513, 244, 3, 6, Color("a24d41"))
	box(514, 242, 2, 2, INK)
	_penguin(615, 264, 0, chapter.clock, 1)
	if fmod(chapter.clock, 3.3) < 0.29:
		box(627, 260, 10, 2, CHALK)
		line([Vector2(618, 256), Vector2(632, 260)], INK, 3)


func _checkpoint_is_passive() -> bool:
	return false


func _gate_motion() -> void:
	for index: int in chapter.GATES.size():
		_checkpoint_signal(chapter.GATES[index], chapter.gate_state(index), true)
	if not chapter.side_open:
		box(chapter.SIDE_GATE, 251, 26, 22, Color(0.43, 0.70, 0.73, 0.58))
		box(chapter.SIDE_GATE, 250, 26, 2, Color("8da29d"))
	var guard_x: float = chapter.GUARD_X + 21
	if chapter.manual_check and not chapter.side_open:
		guard_x += sin(chapter.clock * 2) * 8.0
	_checkpoint_guard(guard_x)
	if cctv:
		var center: float = chapter.camera.get_screen_center_position().x
		var left: float = center - 120
		box(left - 4, 99, 248, 146, INK)
		box(left, 103, 240, 138, Color("344b55"))
		_window(left + 22, 132, 70, 91, true)
		_window(left + 95, 132, 70, 91, true)
		var x: float = left + lerpf(204, 43, clampf(_record_time / 3.3, 0.0, 1.0))
		_hero_pose(Vector2(x, 225), -1, Color("bdc9c6"))
		box(x + 4, 208, 11, 12, Color("725351"))
		line([Vector2(x + 3, 207), Vector2(x + 10, 217)], Color("41383d"), 3)
		for seam: int in 4:
			box(x + 3 + seam * 2, 208 + seam * 2, 3, 1, CHALK)
		for scan: int in range(106, 241, 5):
			box(left, scan, 240, 1, Color(0.71, 0.83, 0.83, 0.11))
		sign_text("●  ВЫХОД   /   " + chapter.CCTV_TIME, Rect2(left + 8, 107, 224, 18), 13, CHALK)


func _vestibule(width: int) -> void:
	_room_shell(width, Color("aaa89e"))
	for x: int in [92, 171, 344, 423]:
		_window(x, 106, 73, 190, true)
		box(x + 8, 226, 56, 4, Color("384a54"))
	box(248, 104, 90, 192, Color("818581"))
	box(251, 104, 7, 192, Color("aeb0a2"))
	_placard("← ПРОСПЕКТ МИРА", 164, 93, 142)
	box(282, 299, 191, 19, Color("5e635d"))
	for stripe: int in range(284, 471, 5):
		box(stripe, 301, 1, 15, Color("777b73"))


func _porch(width: int) -> void:
	backdrop(Color("394961"))
	_winter_clouds(width, _porch_phase, 11.0)
	_sky_flock(width, _porch_phase, 0, chapter.camera.get_screen_center_position().x, 43.0)
	band(86, 222, Color("645e74"))
	band(222, 296, Color("545d6b"))
	_snow_haze(110.0, _porch_phase, 7)
	box(114, 31, width - 112, 148, Color("bdb3a6"))
	box(114, 46, width - 112, 12, Color("6a5156"))
	box(138, 77, width - 136, 79, Color("776065"))
	for x: int in range(155, width - 15, 83):
		_window(x, 86, 70, 61, true)
	for x: int in range(118, width + 1, 28):
		box(x, 32, 1, 33, Color("a29990"))
	_placard("ОМСКИЙ ГОСУДАРСТВЕННЫЙ ТЕХНИЧЕСКИЙ УНИВЕРСИТЕТ", 178, 62, 480, 8)
	box(115, 156, width - 114, 22, Color("a9a092"))
	box(107, 178, width - 105, 113, Color("393f47"))
	box(109, 178, width - 109, 15, Color("766e67"))
	for x: int in [133, 273, 430, 548, 681]:
		box(x, 181, 21, 114, Color("656867"))
		box(x + 2, 182, 5, 111, Color("979392"))
		for joint: int in range(200, 290, 9):
			box(x, joint, 21, 1, Color("52595a"))
	for x: int in [163, 202, 240]:
		box(x, 202, 28, 77, Color("565b5c"))
		for motif: int in 3:
			draw_arc(Vector2(x + 13, 216 + motif * 23), 7, -0.8, 4.4, 12, Color("777875"), 2)
	for x: int in [564, 610, 655]:
		_window(x, 199, 34, 93, true)
		box(x + 6, 241, 20, 3, Color("d4c3ab"))
	box(576, 195, 86, 4, Color("edcf9b"))
	band(296, 333, Color("a5a3a1"))
	floor_band(333, 375, Color("b7b6b4"))
	for y: int in [300, 311, 325, 350, 370]:
		band(y, y + 2, Color("878b90"))
	line([Vector2(470, 285), Vector2(381, 306), Vector2(346, 306)], Color("929898"), 3)
	for x: int in [364, 396, 426, 455]:
		box(x, 291, 2, 20, Color("798287"))
	for x: int in [173, 480]:
		box(x, 325, 127, 13, Color("797672"))
		box(x + 3, 321, 121, 6, Color("d0cecc"))
		for stone: int in range(x + 4, x + 123, 13):
			box(stone, 328, 1, 10, Color("97928a"))
			box(stone + 3, 316, 2, 5, Color("646758"))
	_placard("← К ПРОСПЕКТУ МИРА", 317, 263, 139, 8)
