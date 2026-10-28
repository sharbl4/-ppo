class_name JumpModel
extends RefCounted

## Физика прыжка героя для проверки уровней: дальность и высота прыжка покадрово,
## как в игре, по параметрам героя из player.tscn (ObjectMetrics) и скорости игры.
## На ней держатся LevelValidator и таблица провалов в CLAUDE.md (gap_table —
## одна и та же арифметика, поэтому цифры нигде не расходятся).
##
## *_max — прыжок точно с края: на эту дальность можно рассчитывать.
## *_far — прыжок в последний кадр «койота»: дальше этого не перелететь никак.
## Дальность — полный прыжок (кнопка зажата), с шириной героя.

## Запас: 1 тайл
const MARGIN: float = 16.0
## Провал «только с кофе» без кофе физически не перепрыгнуть, поэтому снизу
## хватает полтайла запаса (с тайлом для кофе не осталось ни одной ширины)
const COFFEE_LOW_MARGIN: float = 8.0
## Люк: у дальнего края дыры бегущий герой уже ниже дороги хотя бы на столько —
## тогда он упирается в стенку и падает, а не проезжает по краю
const MANHOLE_DROP: float = 3.0
## Дольше этого прыжок не считаем (защита от вечного цикла при странных параметрах)
const MAX_AIR_TIME: float = 10.0
## Скорости игры, для которых верна таблица провалов
const TABLE_SPEEDS: Array[float] = [1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6]
## Сколько тайлов перебирать в таблице провалов
const TABLE_MAX_TILES: int = 40
const TILE: float = 16.0

## Скорость игры и длина физического шага в игровых секундах
var game_speed: float = 1.0
var dt: float = 1.0 / 60.0
## Параметры героя
var speed: float = 0.0
var fast: float = 0.0
var gravity: float = 0.0
var jump_velocity: float = 0.0
var coyote_time: float = 0.0
var glide_fall_speed: float = 0.0
var stomp_bounce_high: float = 0.0
var width: float = 0.0
## Дальности, px
var normal_max: float = 0.0
var coffee_max: float = 0.0
var glide_max: float = 0.0
var both_max: float = 0.0
var normal_far: float = 0.0
var coffee_far: float = 0.0
var glide_far: float = 0.0
var both_far: float = 0.0
## Высота прыжка с земли, px
var climb: float = 0.0


func _init(speed_of_game: float) -> void:
	game_speed = speed_of_game
	dt = game_speed / float(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60))
	var hero: Dictionary = ObjectMetrics.values(LevelCatalog.START_TYPE)
	speed = hero["speed"]
	fast = speed * float(hero["coffee_speed_multiplier"])
	gravity = hero["gravity"]
	jump_velocity = hero["jump_velocity"]
	coyote_time = hero["coyote_time"]
	glide_fall_speed = hero["glide_fall_speed"]
	stomp_bounce_high = hero["stomp_bounce_high"]
	width = ObjectMetrics.shape_size(LevelCatalog.START_TYPE).x
	var coyote: int = coyote_frames()
	normal_max = speed * air_time(false, 0) + width
	coffee_max = fast * air_time(false, 0) + width
	glide_max = speed * air_time(true, 0) + width
	both_max = fast * air_time(true, 0) + width
	normal_far = speed * air_time(false, coyote) + width
	coffee_far = fast * air_time(false, coyote) + width
	glide_far = speed * air_time(true, coyote) + width
	both_far = fast * air_time(true, coyote) + width
	climb = jump_height(jump_velocity, true)


## Время в воздухе прыжка до той же высоты (покадрово, как в игре), считая от кадра,
## когда герой ещё на краю. coyote — сколько кадров после схода с края он ещё бежит
## и падает, прежде чем прыгнуть (0 — прыжок прямо с края).
## В кадре прыжка гравитации нет: герой сразу летит со скоростью прыжка
func air_time(glide: bool, coyote: int) -> float:
	var vy: float = 0.0
	var y: float = 0.0
	var t: float = 0.0
	if coyote > 0:
		# Кадр, в котором герой сходит с края, потом падение без прыжка
		t = dt
		for i in coyote - 1:
			vy += gravity * dt
			y += vy * dt
			t += dt
	vy = jump_velocity
	y += vy * dt
	t += dt
	# Летим, пока не вернёмся на высоту края (на подъёме герой может быть и ниже её)
	while (y < 0.0 or vy < 0.0) and t < MAX_AIR_TIME:
		vy += gravity * dt
		if glide and vy > 0.0:
			vy = minf(vy, glide_fall_speed)
		y += vy * dt
		t += dt
	return t


## Сколько кадров после схода с края ещё можно прыгнуть (как coyote_timer у героя).
## Сложение времени неточное, поэтому считаем с запасом в кадр — для наибольшей
## дальности лишний кадр безопасен
func coyote_frames() -> int:
	var frames: int = 0
	while frames * dt < coyote_time + 0.000001:
		frames += 1
	return frames


## Высота прыжка с начальной скоростью velocity. from_floor — прыжок с земли
## (в первом кадре без гравитации); отскок от врага — уже в воздухе, гравитация сразу
func jump_height(velocity: float, from_floor: bool) -> float:
	var vy: float = velocity
	var y: float = 0.0
	if from_floor:
		y = vy * dt
	var top: float = y
	while vy < 0.0:
		vy += gravity * dt
		y += vy * dt
		top = minf(top, y)
	return -top


## Самая узкая дыра люка (в тайлах), в которую бегущий без прыжка герой точно падает:
## у дальнего края он ниже дороги хотя бы на MANHOLE_DROP. Худший случай — бег с кофе
## и потерянный кадр: герой сначала проходит шаг над дырой и только потом начинает падать
func manhole_min_tiles() -> int:
	var step: float = fast * dt
	var tiles: int = 1
	while tiles < 10:
		# Сколько целых кадров герой падает, пока передний край не дошёл до дальнего края
		var frames: int = maxi(0, floori((tiles * TILE - width - step) / step))
		var drop: float = gravity * dt * dt * frames * (frames + 1) / 2.0
		if drop >= MANHOLE_DROP:
			return tiles
		tiles += 1
	return tiles


## Строка для отчёта: дальности и высота прыжка
func describe() -> String:
	return "Прыжок с края / с опозданием (coyote): обычный %.0f / %.0f, с кофе %.0f / %.0f, с птицей %.0f / %.0f, кофе+птица %.0f / %.0f px, высота %.1f px" \
			% [normal_max, normal_far, coffee_max, coffee_far, glide_max, glide_far,
			both_max, both_far, climb]


## Таблица провалов для CLAUDE.md (Markdown): категории по тайлам, верные при любой
## скорости игры из TABLE_SPEEDS. Категория — то, что проверка (LevelValidator)
## пропускает без ошибок и предупреждений на каждой из этих скоростей
static func gap_table() -> String:
	var models: Array[JumpModel] = []
	for table_speed: float in TABLE_SPEEDS:
		models.append(JumpModel.new(table_speed))
	var lowest: Dictionary = {}
	var highest: Dictionary = {}
	for key: String in ["normal_max", "coffee_max", "glide_max", "both_max",
			"normal_far", "coffee_far", "glide_far", "both_far"]:
		lowest[key] = INF
		highest[key] = -INF
		for model: JumpModel in models:
			lowest[key] = minf(lowest[key], model.get(key))
			highest[key] = maxf(highest[key], model.get(key))
	var lines: PackedStringArray = [
		"| Провал, тайлов | px | Чем проходится (с края / наибольшая) |",
		"|---|---|---|",
	]
	var first_tiles: int = 1
	var current: String = _gap_category(TILE, lowest, highest)
	for tiles: int in range(2, TABLE_MAX_TILES + 2):
		var category: String = _gap_category(tiles * TILE, lowest, highest)
		if category == current and tiles <= TABLE_MAX_TILES:
			continue
		if current == "transport":
			lines.append(_table_row("≥ %d" % first_tiles, "≥ %d" % int(first_tiles * TILE),
					_category_text(current, lowest, highest)))
			break
		var last_tiles: int = tiles - 1
		var range_text: String = str(first_tiles) if last_tiles == first_tiles \
				else "%d–%d" % [first_tiles, last_tiles]
		var px_text: String = "%d" % int(first_tiles * TILE) if last_tiles == first_tiles \
				else "%d–%d" % [int(first_tiles * TILE), int(last_tiles * TILE)]
		lines.append(_table_row(range_text, px_text, _category_text(current, lowest, highest)))
		first_tiles = tiles
		current = category
	return "\n".join(lines) + "\n"


## Категория провала шириной gap: normal, coffee, glide, transport или avoid
static func _gap_category(gap: float, lowest: Dictionary, highest: Dictionary) -> String:
	if gap <= lowest["normal_max"] - MARGIN:
		return "normal"
	if gap >= highest["normal_far"] + COFFEE_LOW_MARGIN and gap <= lowest["coffee_max"] - MARGIN:
		return "coffee"
	if gap >= highest["coffee_far"] + MARGIN and gap <= lowest["glide_max"] - MARGIN:
		return "glide"
	if gap > highest["glide_far"] + MARGIN:
		return "transport"
	return "avoid"


## Текст третьего столбца таблицы для категории
static func _category_text(category: String, lowest: Dictionary, highest: Dictionary) -> String:
	match category:
		"normal":
			return "обычным прыжком (%d / %d)" % [lowest["normal_max"], ceili(highest["normal_far"])]
		"coffee":
			return "только с кофе (%d / %d); без кофе не перепрыгнуть" \
					% [lowest["coffee_max"], ceili(highest["coffee_far"])]
		"glide":
			return "только с птицей (%d / %d); кофе не хватает" \
					% [lowest["glide_max"], ceili(highest["glide_far"])]
		"transport":
			# Транспорт, когда у провала могут быть и кофе, и птица: не перелететь с обоими
			# Порог — первая ширина в целых тайлах, превышающая максимальную дальность.
			var both_tiles: int = floori(highest["both_far"] / TILE) + 1
			return "только транспорт. Если у провала могут быть активны и кофе, и птица (%d / %d) — уже ≥ %d тайлов (%d)" \
					% [lowest["both_max"], ceili(highest["both_far"]), both_tiles, int(both_tiles * TILE)]
	return "не использовать: между категориями, нет запаса в тайл"


static func _table_row(tiles: String, px: String, text: String) -> String:
	return "| %s | %s | %s |" % [tiles, px, text]
