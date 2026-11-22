extends SceneTree

## Генератор кадров героя: скин «Студент» (омич в пуховике, шапке и с рюкзаком)
## и его перекраски для магазина (SKINS, папки — как в ShopCatalog).
## Одноразовый: запускается, когда меняешь кадры ниже; PNG коммитятся.
##   timeout 90 <godot> --headless --path . -s tools/generators/make_hero_sprites.gd [-- snegir]
## «-- имя» — только один скин. Потом открыть проект в редакторе (или --editor --quit),
## чтобы появились .import.
## Если Антон нарисует кадры сам — просто положить его PNG поверх, генератор не запускать.
##
## Скин — перекраска цветов студента (colors: роль детали -> цвет) плюс, по желанию,
## другой головной убор (hat — вместо шапки) и что-то на шее (neck — поверх пуховика).
## Кадр 32×32, герой смотрит вправо, ноги на нижней строке (y = 31).
## Прямоугольник — [x, y, w, h, цвет]. Рисуются по порядку, следующий поверх.
## Верх (шапка, голова, рюкзак, пуховик, пояс джинсов) сдвигается целиком,
## рука и ноги — ломаные из точек: по ним «штампуется» прямоугольник.

const OUT_ROOT: String = "res://assets/sprites/characters/hero/"
const SIZE: int = 32
const T = preload("res://ui/design/tokens.gd")

# Палитра
const OUTLINE: StringName = &"outline"
const POMPOM: StringName = &"pompom"
const CAP: StringName = &"cap"
const CAP_SHADE: StringName = &"cap_shade"
const CAP_RIM: StringName = &"cap_rim"
const HAIR: StringName = &"hair"
const SKIN: StringName = &"skin"
const SKIN_SHADE: StringName = &"skin_shade"
const PACK: StringName = &"pack"
const PACK_POCKET: StringName = &"pack_pocket"
const JACKET: StringName = &"jacket"
const JACKET_LIGHT: StringName = &"jacket_light"
const JACKET_SHADE: StringName = &"jacket_shade"
const JACKET_DARK: StringName = &"jacket_dark"
const ZIPPER: StringName = &"zipper"
# Рукава темнее куртки, чтобы рука читалась на её фоне
const SLEEVE: StringName = &"sleeve"
const FAR_SLEEVE: StringName = &"far_sleeve"
const JEANS_BACK: StringName = &"jeans_back"
const JEANS_FRONT: StringName = &"jeans_front"
const SHOE_BACK: StringName = &"shoe_back"
const SHOE_FRONT: StringName = &"shoe_front"
const SHOE_STRIPE: StringName = &"shoe_stripe"
const SOLE: StringName = &"sole"
const WHITE: StringName = &"white"
const SCARF: StringName = &"scarf"
const SCARF_STRIPE: StringName = &"scarf_stripe"

# Базовые цвета деталей могут совпадать: роль остаётся отдельной.
const PALETTE: Dictionary = {
	OUTLINE: T.NIGHT_GRAPHITE,
	POMPOM: T.SNOW_SILVER,
	CAP: T.IRTYSH_BLUE,
	CAP_SHADE: T.BLUE_DARK,
	CAP_RIM: Color("65a0b8"),
	HAIR: T.GRAPHITE_LIGHT,
	SKIN: T.GOLD_LIGHT,
	SKIN_SHADE: T.GOLD_DARK,
	PACK: T.GRAPHITE_LIGHT,
	PACK_POCKET: T.GRAPHITE_DARK,
	JACKET: T.FORTRESS_RED,
	JACKET_LIGHT: Color("d96c6c"),
	JACKET_SHADE: T.RED_DARK,
	JACKET_DARK: T.RED_DARK,
	ZIPPER: T.SNOW_SILVER,
	SLEEVE: T.RED_DARK,
	FAR_SLEEVE: Color("5a2026"),
	JEANS_BACK: T.BLUE_DARK,
	JEANS_FRONT: T.IRTYSH_BLUE,
	SHOE_BACK: T.DISABLED,
	SHOE_FRONT: T.SNOW_SILVER,
	SHOE_STRIPE: T.IRTYSH_BLUE,
	SOLE: T.GRAPHITE_LIGHT,
	WHITE: T.SNOW_SILVER,
	SCARF: T.FORTRESS_RED,
	SCARF_STRIPE: T.SNOW_SILVER,
}

# Шапка с помпоном (студент) и кепка с козырьком (вместо шапки)
const BEANIE: Array = [
	[15, 4, 2, 2, POMPOM],
	[12, 6, 8, 1, OUTLINE], [12, 7, 8, 3, CAP], [13, 8, 6, 1, CAP_SHADE],
	[11, 7, 1, 4, OUTLINE], [20, 7, 1, 4, OUTLINE], [11, 10, 10, 1, CAP_RIM],
]
const BASEBALL_CAP: Array = [
	[12, 7, 8, 1, OUTLINE], [12, 8, 8, 2, CAP], [11, 8, 1, 3, OUTLINE], [20, 8, 1, 2, OUTLINE],
	[11, 10, 10, 1, CAP_SHADE], [20, 10, 4, 1, CAP_RIM], [21, 11, 3, 1, OUTLINE],
]
# Лицо и волосы
const FACE: Array = [
	[11, 11, 1, 3, OUTLINE], [12, 11, 2, 3, HAIR], [14, 11, 6, 4, SKIN],
	[14, 12, 1, 1, SKIN_SHADE], [18, 12, 1, 1, OUTLINE], [20, 12, 1, 2, SKIN],
	[18, 14, 2, 1, SKIN_SHADE],
]
const BACKPACK: Array = [
	[8, 15, 3, 1, PACK], [7, 16, 4, 7, PACK], [8, 19, 2, 2, PACK_POCKET],
]
# Шарф: вокруг шеи и хвост за спиной
const SCARF_RECTS: Array = [
	[12, 15, 9, 2, SCARF], [16, 15, 1, 2, SCARF_STRIPE], [19, 15, 1, 2, SCARF_STRIPE],
	[10, 17, 3, 4, SCARF], [10, 19, 3, 1, SCARF_STRIPE], [10, 21, 1, 1, SCARF], [12, 21, 1, 1, SCARF],
]

# Скины: папка -> перекраска и детали. student — как нарисовано выше
const SKINS: Dictionary = {
	"student": {},
	# Красный пуховик, графитовая шапка
	"snegir": {"colors": {
		JACKET: T.FORTRESS_RED, JACKET_LIGHT: PALETTE[JACKET_LIGHT], JACKET_SHADE: T.RED_DARK,
		JACKET_DARK: T.RED_DARK, ZIPPER: T.SNOW_SILVER, SLEEVE: T.RED_DARK,
		FAR_SLEEVE: PALETTE[FAR_SLEEVE], CAP: T.NIGHT_GRAPHITE, CAP_SHADE: T.GRAPHITE_DARK,
		CAP_RIM: T.GRAPHITE_LIGHT, POMPOM: T.GRAPHITE_LIGHT,
	}},
	# Графитовый пуховик, золотая шапка
	"partizan": {"colors": {
		JACKET: T.NIGHT_GRAPHITE, JACKET_LIGHT: T.GRAPHITE_LIGHT, JACKET_SHADE: T.GRAPHITE_DARK,
		JACKET_DARK: T.GRAPHITE_DARK, ZIPPER: T.SNOW_SILVER, SLEEVE: T.GRAPHITE_LIGHT,
		FAR_SLEEVE: T.GRAPHITE_DARK, CAP: T.STEPPE_GOLD, CAP_SHADE: T.GOLD_DARK,
		CAP_RIM: T.GOLD_LIGHT, POMPOM: T.GOLD_LIGHT,
	}},
	# Светлая «зимняя» куртка и шарф
	"morzh": {"neck": SCARF_RECTS, "colors": {
		JACKET: T.SNOW_SILVER, JACKET_LIGHT: T.GOLD_LIGHT, JACKET_SHADE: T.DISABLED,
		JACKET_DARK: T.BORDER, ZIPPER: T.GRAPHITE_LIGHT, SLEEVE: T.DISABLED,
		FAR_SLEEVE: T.BORDER,
	}},
	# Спортивный костюм: синий с серебряными полосами (вместо швов пуховика), кепка
	"chetkiy": {"hat": BASEBALL_CAP, "colors": {
		JACKET: T.BLUE_DARK, JACKET_LIGHT: T.IRTYSH_BLUE, JACKET_SHADE: T.SNOW_SILVER,
		JACKET_DARK: T.GRAPHITE_DARK, ZIPPER: T.SNOW_SILVER, SLEEVE: T.BLUE_DARK,
		FAR_SLEEVE: T.GRAPHITE_DARK, JEANS_BACK: T.BLUE_DARK, JEANS_FRONT: T.IRTYSH_BLUE,
		CAP: T.BLUE_DARK, CAP_SHADE: T.GRAPHITE_DARK, CAP_RIM: T.SNOW_SILVER,
	}},
}

# Пуховик до руки
const JACKET_TOP: Array = [
	[10, 16, 12, 8, JACKET], [19, 16, 2, 7, JACKET_LIGHT],
	[10, 18, 12, 1, JACKET_SHADE], [10, 21, 12, 1, JACKET_SHADE],
	[13, 15, 7, 1, JACKET_DARK], [18, 16, 1, 7, ZIPPER], [13, 16, 1, 6, PACK],
]
# Низ пуховика и пояс джинсов — после руки
const JACKET_HEM: Array = [[10, 23, 12, 1, JACKET_DARK], [11, 24, 9, 1, JEANS_BACK]]

# Моргание и глаз «X» (поверх головы)
const EYE_BLINK: Array = [[18, 12, 1, 1, SKIN_SHADE]]
const EYE_X: Array = [
	[18, 12, 1, 1, OUTLINE], [17, 11, 1, 1, OUTLINE], [19, 11, 1, 1, OUTLINE],
	[17, 13, 1, 1, OUTLINE], [19, 13, 1, 1, OUTLINE],
]

# Рука: точки — левый верхний угол квадрата 3×3, кисть 2×2 — отдельно
const ARM_DOWN: Dictionary = {"points": [Vector2i(15, 17), Vector2i(15, 19)], "hand": Vector2i(16, 22)}
const ARM_BACK: Dictionary = {"points": [Vector2i(15, 17), Vector2i(13, 19)], "hand": Vector2i(12, 21)}
const ARM_MID: Dictionary = {"points": [Vector2i(15, 17), Vector2i(16, 19)], "hand": Vector2i(17, 21)}
const ARM_FORWARD: Dictionary = {"points": [Vector2i(15, 17), Vector2i(16, 19), Vector2i(18, 19)], "hand": Vector2i(21, 19)}
const ARM_FORWARD_UP: Dictionary = {"points": [Vector2i(15, 17), Vector2i(17, 16), Vector2i(19, 15)], "hand": Vector2i(22, 14)}
const ARM_UP: Dictionary = {"points": [Vector2i(15, 16), Vector2i(18, 15), Vector2i(20, 14)], "hand": Vector2i(23, 13)}
const ARM_SIDE: Dictionary = {"points": [Vector2i(15, 16), Vector2i(19, 16)], "hand": Vector2i(22, 16)}
const ARM_SIDE_UP: Dictionary = {"points": [Vector2i(15, 16), Vector2i(19, 15)], "hand": Vector2i(22, 14)}
# Дальняя рука (планирование) — за пуховиком, торчит назад над рюкзаком
const FAR_ARM_SIDE: Dictionary = {"points": [Vector2i(12, 16), Vector2i(5, 16)], "hand": Vector2i(3, 16)}
const FAR_ARM_SIDE_UP: Dictionary = {"points": [Vector2i(12, 16), Vector2i(5, 15)], "hand": Vector2i(3, 14)}

# Ноги: точки — левый край полоски 4×1 джинсов (бедро → колено → щиколотка)
const BACK_HIP: int = 11
const FRONT_HIP: int = 16
# На бегу бёдра ближе друг к другу
const RUN_BACK_HIP: int = 12
const RUN_FRONT_HIP: int = 15

# Скин, который рисуем сейчас
var skin: Dictionary = {}


func _initialize() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for skin_name: String in SKINS:
		if only.is_empty() or skin_name in only:
			make_skin(skin_name)
	quit(0)


func make_skin(skin_name: String) -> void:
	skin = SKINS[skin_name]
	var out_dir: String = OUT_ROOT + skin_name + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var anims: Array = [
		{"name": "idle", "frames": idle_frames()},
		{"name": "run", "frames": run_frames()},
		{"name": "crouch", "frames": crouch_frames()},
		{"name": "jump", "frames": jump_frames()},
		{"name": "fall", "frames": fall_frames()},
		{"name": "glide", "frames": glide_frames()},
		{"name": "hurt", "frames": hurt_frames()},
	]
	for anim: Dictionary in anims:
		save_sheet(out_dir + anim["name"] + ".png", anim["frames"])
	print("Готово: листы в ", out_dir)


# ---------- Анимации ----------

func idle_frames() -> Array:
	var stand: Dictionary = {}
	# Вдох: верх опускается на 1 px, ноги стоят. Последний кадр — моргнул
	return [
		draw_hero(stand),
		draw_hero({"up": Vector2i(0, 1)}),
		draw_hero(stand),
		draw_hero({"eye": EYE_BLINK}),
	]


func run_frames() -> Array:
	# Корпус стоит: подпрыгивание на бегу делает игра.
	# Ближняя (светлая) нога и рука — в противофазе
	var f: int = RUN_FRONT_HIP
	var b: int = RUN_BACK_HIP
	return [
		run_frame(leg_forward(f), leg_back(b), ARM_BACK),
		run_frame(leg_planted(f), leg_kick(b), ARM_MID),
		run_frame(leg_under(f), leg_pass(b), ARM_FORWARD),
		run_frame(leg_back(f), leg_forward(b), ARM_FORWARD),
		run_frame(leg_kick(f), leg_planted(b), ARM_MID),
		run_frame(leg_pass(f), leg_under(b), ARM_BACK),
	]


func run_frame(front: Array, back: Array, arm: Dictionary) -> Image:
	return draw_hero({"front_leg": front, "back_leg": back, "arm": arm})


func crouch_frames() -> Array:
	return [
		draw_hero({"up": Vector2i(-1, 5), "arm": ARM_FORWARD,
			"front_leg": [Vector2i(15, 26), Vector2i(21, 26), Vector2i(17, 28)],
			"back_leg": [Vector2i(10, 26), Vector2i(14, 27), Vector2i(11, 28)]}),
		draw_hero({"up": Vector2i(0, 5), "arm": ARM_MID,
			"front_leg": [Vector2i(16, 26), Vector2i(19, 27), Vector2i(13, 28)],
			"back_leg": [Vector2i(11, 26), Vector2i(18, 26), Vector2i(17, 28)]}),
	]


func jump_frames() -> Array:
	return [
		# Отрыв: ближняя нога толкается, дальняя уже подтянута, рука вперёд-вверх
		draw_hero({
			"front_leg": [Vector2i(16, 25), Vector2i(15, 27), Vector2i(14, 28)],
			"back_leg": leg_kick(RUN_BACK_HIP),
			"arm": ARM_FORWARD_UP,
		}),
		# Вершина: ноги поджаты, рука вверх
		draw_hero({
			"front_leg": [Vector2i(16, 25), Vector2i(18, 26), Vector2i(17, 27)],
			"back_leg": [Vector2i(12, 25), Vector2i(14, 26), Vector2i(12, 27)],
			"arm": ARM_UP,
		}),
	]


func fall_frames() -> Array:
	# Ноги вниз, рука в сторону, низ пуховика развевается
	var front: Array = [Vector2i(16, 25), Vector2i(17, 28)]
	var back: Array = [Vector2i(11, 25), Vector2i(10, 28)]
	return [
		draw_hero({"front_leg": front, "back_leg": back, "arm": ARM_SIDE,
				"flutter": [[9, 23, 1, 1, JACKET_DARK], [22, 21, 1, 3, JACKET_DARK], [13, 24, 2, 1, JACKET_DARK]]}),
		draw_hero({"front_leg": front, "back_leg": back, "arm": ARM_SIDE_UP,
				"flutter": [[9, 21, 1, 3, JACKET_DARK], [22, 23, 1, 1, JACKET_DARK], [17, 24, 2, 1, JACKET_DARK]]}),
	]


func glide_frames() -> Array:
	# Руки в стороны (крылья рисует игра), ноги чуть назад
	var front: Array = [Vector2i(16, 25), Vector2i(14, 28)]
	var back: Array = [Vector2i(11, 25), Vector2i(9, 27)]
	return [
		draw_hero({"front_leg": front, "back_leg": back, "arm": ARM_SIDE, "far_arm": FAR_ARM_SIDE}),
		draw_hero({"front_leg": front, "back_leg": back, "arm": ARM_SIDE_UP, "far_arm": FAR_ARM_SIDE_UP}),
	]


func hurt_frames() -> Array:
	# Откинут назад: верх сдвинут к спине, ноги вылетают вперёд, глаз «X»
	return [
		draw_hero({"up": Vector2i(-1, 0), "eye": EYE_X, "arm": ARM_FORWARD_UP,
				"front_leg": [Vector2i(16, 25), Vector2i(18, 27), Vector2i(19, 28)],
				"back_leg": [Vector2i(12, 25), Vector2i(13, 27), Vector2i(14, 28)]}),
		draw_hero({"up": Vector2i(-2, 0), "eye": EYE_X, "arm": ARM_UP,
				"front_leg": [Vector2i(16, 25), Vector2i(19, 26), Vector2i(20, 27)],
				"back_leg": [Vector2i(12, 25), Vector2i(15, 26), Vector2i(16, 27)]}),
	]


# ---------- Позы ног (hip — x бедра) ----------

# Нога вытянута вперёд, ступня на земле
func leg_forward(hip: int) -> Array:
	return [Vector2i(hip, 25), Vector2i(hip + 2, 26), Vector2i(hip + 4, 28)]


# Нога под телом, чуть впереди
func leg_planted(hip: int) -> Array:
	return [Vector2i(hip, 25), Vector2i(hip + 1, 27), Vector2i(hip + 1, 28)]


# Нога прямо под телом
func leg_under(hip: int) -> Array:
	return [Vector2i(hip, 25), Vector2i(hip, 28)]


# Нога сзади, толкается носком
func leg_back(hip: int) -> Array:
	return [Vector2i(hip, 25), Vector2i(hip - 2, 27), Vector2i(hip - 3, 28)]


# Пятка заброшена назад
func leg_kick(hip: int) -> Array:
	return [Vector2i(hip, 25), Vector2i(hip - 2, 26), Vector2i(hip - 4, 26)]


# Нога проходит под телом согнутой, колено вперёд
func leg_pass(hip: int) -> Array:
	return [Vector2i(hip, 25), Vector2i(hip + 2, 26), Vector2i(hip + 1, 27)]


# ---------- Сборка кадра ----------

## Кадр героя. Ключи pose (все необязательны, по умолчанию — базовый кадр):
## up — сдвиг верха; eye — накладка на глаз; arm, far_arm — рука;
## front_leg, back_leg — точки ног; flutter — развевающийся низ пуховика
func draw_hero(pose: Dictionary) -> Image:
	var img: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var up: Vector2i = pose.get("up", Vector2i.ZERO)

	# Ноги — после пуховика: сначала дальняя, потом ближняя
	var back_leg: Array = pose.get("back_leg", [Vector2i(BACK_HIP, 25), Vector2i(BACK_HIP, 28)])
	var front_leg: Array = pose.get("front_leg", [Vector2i(FRONT_HIP, 25), Vector2i(FRONT_HIP, 28)])

	draw_rects(img, skin.get("hat", BEANIE), up)
	draw_rects(img, FACE, up)
	draw_rects(img, pose.get("eye", []), up)
	draw_rects(img, BACKPACK, up)
	if pose.has("far_arm"):
		draw_arm(img, pose["far_arm"], FAR_SLEEVE, up)
	draw_rects(img, JACKET_TOP, up)
	draw_rects(img, skin.get("neck", []), up)
	draw_arm(img, pose.get("arm", ARM_DOWN), SLEEVE, up)
	draw_rects(img, JACKET_HEM, up)
	draw_rects(img, pose.get("flutter", []), up)
	draw_leg(img, back_leg, JEANS_BACK, SHOE_BACK, -1, false)
	draw_leg(img, front_leg, JEANS_FRONT, SHOE_FRONT, 0, true)
	return img


## Цвет выбирается по роли до рисования: одинаковые RGB не связывают разные детали.
func detail_color(role: StringName) -> Color:
	var colors: Dictionary = skin.get("colors", {})
	return colors.get(role, PALETTE[role])


func draw_rects(img: Image, rects: Array, shift: Vector2i) -> void:
	for r: Array in rects:
		img.fill_rect(Rect2i(r[0] + shift.x, r[1] + shift.y, r[2], r[3]), detail_color(r[4]))


## Рука: квадраты 3×3 вдоль ломаной, в конце кисть 2×2
func draw_arm(img: Image, arm: Dictionary, color: StringName, shift: Vector2i) -> void:
	stamp_line(img, arm["points"], Vector2i(3, 3), color, shift)
	var hand: Vector2i = arm["hand"] + shift
	img.fill_rect(Rect2i(hand.x, hand.y, 2, 2), detail_color(SKIN))


## Нога: полоски 4×1 вдоль ломаной, под последней точкой — кроссовок 6×2 и подошва.
## shoe_dx — где пятка относительно щиколотки
func draw_leg(img: Image, points: Array, color: StringName, shoe: StringName, shoe_dx: int, stripe: bool) -> void:
	stamp_line(img, points, Vector2i(4, 1), color, Vector2i.ZERO)
	var ankle: Vector2i = points[points.size() - 1]
	var x: int = ankle.x + shoe_dx
	img.fill_rect(Rect2i(x, ankle.y + 1, 6, 2), detail_color(shoe))
	if stripe:
		img.fill_rect(Rect2i(x + 1, ankle.y + 1, 3, 1), detail_color(SHOE_STRIPE))
	img.fill_rect(Rect2i(x, ankle.y + 3, 6, 1), detail_color(SOLE))


## Штамп size в каждой точке ломаной, шаг — 1 пиксель
func stamp_line(img: Image, points: Array, size: Vector2i, color: StringName, shift: Vector2i) -> void:
	for i in points.size() - 1:
		var a: Vector2i = points[i]
		var b: Vector2i = points[i + 1]
		var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
		for s in steps + 1:
			var t: float = float(s) / maxf(steps, 1)
			var p: Vector2i = Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t))) + shift
			img.fill_rect(Rect2i(p, size), detail_color(color))
	if points.size() == 1:
		img.fill_rect(Rect2i(points[0] + shift, size), detail_color(color))


## Лист: кадры в ряд слева направо
func save_sheet(path: String, frames: Array) -> void:
	var sheet: Image = Image.create(SIZE * frames.size(), SIZE, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(0, 0, SIZE, SIZE), Vector2i(SIZE * i, 0))
	sheet.save_png(ProjectSettings.globalize_path(path))
