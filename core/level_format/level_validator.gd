class_name LevelValidator
extends RefCounted

## Проверка уровня по правилам (CLAUDE.md, «Правила уровней») — общая для check_level
## и редактора уровней. Работает с LevelData, без сцены: провалы, подъёмы, бонусы перед
## провалами, транспорт, люки, туристы, уступы у наземных врагов, подсказки, старт
## и финиш, лимиты и пределы свойств из каталога. Дальности прыжков — JumpModel для
## заданной скорости игры.
##
##   var validator: LevelValidator = LevelValidator.new(1.2)
##   var issues: Array[LevelIssue] = validator.validate(data)
##   validator.notes — справка для отчёта (дальности прыжка, куда ведёт финиш…)
##
## strict — уровень игрока: свойство вне пределов редактора и свойство «только для
## наших уровней» (hidden) — ошибки; у наших уровней (.tscn) — предупреждения.

## Правило уровней: ~6 с бега с кофе
const COFFEE_RULE_TIME: float = 6.0
## Падение: на столько ниже низа земли (как fall_margin в level.gd)
const FALL_MARGIN: float = 64.0
## Рекомендуемый максимум подъёма, тайлов
const COMFORT_CLIMB_TILES: int = 2
const TILE: float = 16.0

## Уровень игрока (строгие пределы свойств)
var strict: bool = false
## Источник уровня — для порядка уровней в Levels.LIST (next_level финиша). Пусто — не сверять
var level_path: String = ""
## Справка последней проверки — строки для отчёта
var notes: PackedStringArray = []
## Физика прыжка для этой скорости игры
var jump: JumpModel

var _issues: Array[LevelIssue] = []


func _init(game_speed: float) -> void:
	jump = JumpModel.new(game_speed)


## Проверить уровень: список проблем (ошибки и предупреждения), справка — в notes
func validate(data: LevelData) -> Array[LevelIssue]:
	_issues = []
	notes = PackedStringArray()
	_check_catalog(data)
	var starts: Array[Dictionary] = data.objects_of(LevelCatalog.START_TYPE)
	var finishes: Array[Dictionary] = _objects_in_group(data, "finish")
	_check_groups(data)
	for finish: Dictionary in finishes:
		_check_next_level(finish)
	if data.size == Vector2i.ZERO:
		_error(&"no_ground", "земля не нарисована")
		return _issues
	_check_terrain(data, starts, finishes)
	return _issues


# ---------- Каталог: типы, свойства, лимиты ----------

func _check_catalog(data: LevelData) -> void:
	if data.size.x > LevelCatalog.MAX_SIZE.x or data.size.y > LevelCatalog.MAX_SIZE.y:
		_error(&"level_too_big", "уровень %d × %d клеток, а можно не больше %d × %d"
				% [data.size.x, data.size.y, LevelCatalog.MAX_SIZE.x, LevelCatalog.MAX_SIZE.y])
	var all: Array[Dictionary] = data.all_objects()
	if all.size() > LevelCatalog.MAX_OBJECTS:
		_error(&"too_many_objects", "объектов %d, а можно не больше %d" % [all.size(), LevelCatalog.MAX_OBJECTS])
	var per_type: Dictionary = {}
	for item: Dictionary in all:
		var type: String = item["type"]
		if not LevelCatalog.has_type(type):
			_error(&"unknown_type", "неизвестный объект «%s» в клетке (%d, %d)"
					% [type, item["at"].x, item["at"].y], item["at"])
			continue
		per_type[type] = per_type.get(type, 0) + 1
		_check_props(item)
	for type: String in per_type:
		var limit: int = LevelCatalog.get_entry(type).get("limit", 0)
		if limit > 0 and per_type[type] > limit:
			_error(&"type_limit", "%s: %d, а можно не больше %d"
					% [LevelCatalog.get_entry(type)["title"], per_type[type], limit])


func _check_props(item: Dictionary) -> void:
	var type: String = item["type"]
	var props: Dictionary = item["props"]
	for name: String in props:
		var spec: Dictionary = LevelCatalog.prop_spec(type, name)
		var label: String = _label(item)
		if spec.is_empty():
			_error(&"unknown_prop", "%s: неизвестное свойство «%s»" % [label, name], item["at"])
			continue
		var problem: String = LevelCatalog.type_error(spec, props[name])
		if problem != "":
			_error(&"bad_prop_value", "%s: «%s» — %s" % [label, spec["title"], problem], item["at"])
			continue
		if strict and spec.get("hidden", false) and props[name] != spec["default"]:
			_error(&"hidden_prop", "%s: «%s» — только для уровней игры" % [label, spec["title"]], item["at"])
		if not LevelCatalog.in_range(spec, props[name]):
			var text: String = "%s: «%s» = %s — вне пределов редактора" % [label, spec["title"], props[name]]
			if spec.has("min"):
				text += " (%s..%s)" % [spec["min"], spec["max"]]
			if strict:
				_error(&"prop_range", text, item["at"])
			else:
				_warning(&"prop_range", text, item["at"])


## Группы каталога: старт и финиш — ровно по одному, остальные — не больше max
func _check_groups(data: LevelData) -> void:
	for group: String in LevelCatalog.GROUPS:
		var rule: Dictionary = LevelCatalog.GROUPS[group]
		var count: int = _objects_in_group(data, group).size()
		if count < rule.get("min", 0):
			_error(StringName("no_" + group), rule.get("missing", "нет: " + rule["title"]))
		elif rule.get("max", 0) == 1 and count > 1:
			_error(StringName("many_" + group), "%s: %d, а нужен ровно один" % [rule["title"], count])
		elif rule.has("max") and count > rule["max"]:
			_error(&"group_limit", "%s: %d, а можно не больше %d" % [rule["title"], count, rule["max"]])


## Следующий уровень: по умолчанию — из Levels.LIST, next_level финиша — переопределение.
## Указан — файл должен быть, а с порядком в списке — лучше совпадать
func _check_next_level(finish: Dictionary) -> void:
	var next: String = LevelCatalog.scene_value(finish, "next_level")
	if level_path == "":
		return
	var by_list: String = Levels.next_in_list(level_path)
	var index: int = Levels.find(level_path)
	if index >= 0 and Levels.is_wip(index):
		notes.append("Уровень в работе (wip в Levels.LIST): в обычной сборке — «в разработке»,"
				+ " не сыграть; готов — убери флаг")
	if next == "":
		if index < 0:
			notes.append("Следующий уровень: уровня нет в Levels.LIST — после итогов финал")
			return
		# Уровни в работе играбельны только в отладочной сборке: следующий — для обеих
		var keep: bool = Levels.show_wip
		Levels.show_wip = true
		var debug_target: String = Levels.next_main(level_path)
		Levels.show_wip = false
		var release_target: String = Levels.next_main(level_path)
		Levels.show_wip = keep
		if debug_target == release_target:
			notes.append("Следующий уровень: %s (по Levels.LIST)" % _next_name(release_target))
		else:
			notes.append("Следующий уровень: в отладочной сборке %s, в обычной %s (уровни в работе"
					% [_next_name(debug_target), _next_name(release_target)]
					+ " пропускаются; по Levels.LIST)")
		return
	var label: String = _label(finish)
	if not ResourceLoader.exists(next) and not FileAccess.file_exists(next):
		_error(&"next_level_missing", "%s: next_level — нет такого файла: %s" % [label, next], finish["at"])
		return
	if index < 0:
		_warning(&"next_level_unlisted",
				"%s: next_level указан, а уровня нет в Levels.LIST — порядок не сверить" % label, finish["at"])
	elif next != by_list:
		var expected: String = by_list if by_list != "" else "ничего (дальше финал)"
		_warning(&"next_level_order",
				"%s: next_level %s расходится с порядком в Levels.LIST (там дальше %s). Если не нарочно — оставь пустым"
				% [label, next, expected], finish["at"])
	else:
		notes.append("Следующий уровень: %s (next_level совпадает с Levels.LIST — можно не указывать)" % next)


## Куда ведёт финиш — для сообщений: путь или «финал»
func _next_name(path: String) -> String:
	return path if path != "" else "финал"


# ---------- Земля, провалы, объекты ----------

func _check_terrain(data: LevelData, starts: Array[Dictionary], finishes: Array[Dictionary]) -> void:
	var used: Rect2i = Rect2i(data.origin, data.size)
	var cells: Dictionary = data.used_cells()
	var left: float = used.position.x * TILE
	var right: float = used.end.x * TILE
	var fall_limit: float = used.end.y * TILE + FALL_MARGIN
	notes.append("Земля: x %.0f..%.0f, падение ниже y %.0f" % [left, right, fall_limit])

	# Объекты вне уровня
	for item: Dictionary in data.all_objects():
		var pos: Vector2 = _pos(item)
		if pos.x < left or pos.x > right or pos.y > fall_limit:
			_error(&"out_of_bounds", "%s вне границ уровня" % _label(item), item["at"])

	# Зоны подсказок: целиком в уровне и не в земле
	for zone: Dictionary in data.hints:
		_check_hint_zone(zone, cells, used, left, right, fall_limit)

	if starts.is_empty():
		return
	notes.append(jump.describe())

	# Верхний тайл в каждом столбце
	var top_of: Dictionary = {}
	for cell: Vector2i in cells:
		if not top_of.has(cell.x) or cell.y < top_of[cell.x]:
			top_of[cell.x] = cell.y

	# Провалы: подряд идущие пустые столбцы
	var gaps: Array[Vector2i] = []
	var x: int = used.position.x
	while x < used.end.x:
		if top_of.has(x):
			x += 1
			continue
		var start: int = x
		while x < used.end.x and not top_of.has(x):
			x += 1
		gaps.append(Vector2i(start, x))

	var cups: Array[Dictionary] = data.objects_of("coffee_cup")
	var birds: Array[Dictionary] = data.objects_of("omsk_bird")
	var transports: Array[Dictionary] = []
	for item: Dictionary in data.objects:
		if LevelCatalog.get_entry(item["type"]).get("category") == LevelCatalog.Category.TRANSPORT:
			transports.append(item)

	# Туристы: весь путь по ровной земле
	for tourist: Dictionary in data.objects_of("tourist"):
		_check_tourist(tourist, cells, used)
	# Люки: стоят ровно над своей дырой. Закрытый люк для самоката — дорога
	var manholes: Array[Dictionary] = data.objects_of("manhole")
	var manhole_min: int = jump.manhole_min_tiles()
	if not manholes.is_empty():
		notes.append("Люк: бегущий герой точно падает в дыру от %d тайл." % manhole_min)
	for manhole: Dictionary in manholes:
		_check_manhole(manhole, gaps, top_of, cells, manhole_min)
	# Наземные враги (самокат, голубь): где ездят и на что с отскока от них можно запрыгнуть
	var bounce: float = jump.jump_height(jump.stomp_bounce_high, false)
	# Докуда в сторону долетает герой, пока взлетает с отскока (+ тайл запаса).
	# При скорости 120 это 4 тайла, при 192 — 6
	var rise_time: float = -jump.stomp_bounce_high / jump.gravity
	var side_tiles: int = ceili((jump.speed * rise_time + TILE) / TILE)
	for scooter: Dictionary in data.objects_of("scooter"):
		_check_scooter(scooter, cells, used, bounce, side_tiles)
	for pigeon: Dictionary in data.objects_of("pigeon"):
		_check_pigeon(pigeon, cells, used, bounce, side_tiles)
	for transport: Dictionary in transports:
		_check_transport(transport, cells)

	for gap: Vector2i in gaps:
		_check_gap(gap, top_of, cups, birds, transports)
	_check_rises(cells, used, finishes)


func _check_gap(gap: Vector2i, top_of: Dictionary, cups: Array[Dictionary],
		birds: Array[Dictionary], transports: Array[Dictionary]) -> void:
	var gap_left: float = gap.x * TILE
	var gap_right: float = gap.y * TILE
	var w: float = gap_right - gap_left
	var label: String = "провал x %.0f..%.0f (%d тайл., %.0f px)" % [gap_left, gap_right, gap.y - gap.x, w]
	var cell: Vector2i = Vector2i(gap.x, top_of.get(gap.x - 1, 0))
	var margin: float = JumpModel.MARGIN

	# Высота краёв: >0 — дальний край выше
	var rise: int = top_of[gap.x - 1] - top_of[gap.y]
	if rise != 0:
		var rise_px: float = rise * TILE
		if rise_px > jump.climb:
			_error(&"gap_edge_too_high", "%s: дальний край выше на %.0f px, а прыжок только %.0f"
					% [label, rise_px, jump.climb], cell)
		else:
			_warning(&"gap_edges_uneven",
					"%s: края на разной высоте (%+d тайл.), дальность прыжка посчитана для ровных краёв"
					% [label, rise], cell)

	# Какие бонусы могут быть активны у края
	var coffee_near: bool = false
	for cup: Dictionary in cups:
		var d: float = gap_left - _pos(cup).x
		if d >= 0.0 and d <= jump.fast * COFFEE_RULE_TIME:
			coffee_near = true
	var bird_near: bool = false
	var bird_duration: float = ObjectMetrics.value("omsk_bird", "duration")
	for bird: Dictionary in birds:
		var d: float = gap_left - _pos(bird).x
		var bird_speed: float = jump.fast if coffee_near else jump.speed
		if d >= 0.0 and d <= bird_speed * bird_duration:
			bird_near = true
	# can — докуда точно долетит, can_far — дальше не долетит никак
	var can: float = jump.normal_max
	var can_far: float = jump.normal_far
	var with: String = "без бонусов"
	if coffee_near and bird_near:
		can = jump.both_max
		can_far = jump.both_far
		with = "с кофе и птицей"
	elif bird_near:
		can = jump.glide_max
		can_far = jump.glide_far
		with = "с птицей"
	elif coffee_near:
		can = jump.coffee_max
		can_far = jump.coffee_far
		with = "с кофе"

	# Транспорт над провалом: его путь закрывает провал (остаток — обычный прыжок)
	var bridged: bool = false
	for transport: Dictionary in transports:
		var pos: Vector2 = _pos(transport)
		var offset: Vector2 = LevelCatalog.scene_value(transport, "offset")
		var half: float = ObjectMetrics.shape_size(transport["type"]).x / 2.0
		var path_left: float = pos.x + minf(0.0, offset.x) - half
		var path_right: float = pos.x + maxf(0.0, offset.x) + half
		var miss: float = maxf(0.0, path_left - gap_left) + maxf(0.0, gap_right - path_right)
		if miss <= jump.normal_max - margin:
			bridged = true

	if bridged:
		if w > jump.normal_far + margin and w <= can_far:
			_error(&"gap_transport_jumpable", "%s: задуман для транспорта, но перелетается %s (до %.0f px)"
					% [label, with, can_far], cell)
		elif w > jump.normal_far + margin and w <= can_far + margin:
			_warning(&"gap_transport_close", "%s: для транспорта, но %s до перелёта не хватает меньше тайла"
					% [label, with], cell)
		return

	if w > can:
		_error(&"gap_too_wide", "%s: не пройти %s (максимум %.0f px). Нужен бонус перед провалом или транспорт"
				% [label, with, can], cell)
	elif w > can - margin:
		_warning(&"gap_at_limit", "%s: %s на пределе, запас меньше тайла (максимум %.0f px)"
				% [label, with, can], cell)

	# Ширина между категориями (нет запаса в тайл ни к одной).
	# Снизу категории запас считаем от прыжка с опозданием: без бонуса никак не перелететь
	var in_category: bool = w <= jump.normal_max - margin \
			or (w >= jump.normal_far + JumpModel.COFFEE_LOW_MARGIN and w <= jump.coffee_max - margin) \
			or (w >= jump.coffee_far + margin and w <= jump.glide_max - margin)
	if not in_category and w <= jump.glide_far:
		if coffee_near and w > jump.normal_max - margin and w <= jump.coffee_far:
			_error(&"gap_coffee_opens", "%s: ширина между категориями, и кофе рядом его открывает. См. таблицу провалов"
					% label, cell)
		else:
			_warning(&"gap_between_categories", "%s: ширина между категориями (нет запаса в тайл). См. таблицу провалов"
					% label, cell)


## Подъём на пути вправо (до финиша): уступ, в который герой упирается, выше
## прыжка — ошибка, выше рекомендуемых 2 тайлов — предупреждение. Платформы
## не считаются (на них запрыгивают снизу), нависающая земля, под которой можно
## пройти, — тоже
func _check_rises(cells: Dictionary, used: Rect2i, finishes: Array[Dictionary]) -> void:
	var end_x: int = used.end.x
	if finishes.size() == 1:
		end_x = mini(end_x, floori(_pos(finishes[0]).x / TILE))
	var solid_top: Dictionary = {}
	for cell: Vector2i in cells:
		if cells[cell] == LevelTiles.Kind.PLATFORM:
			continue
		if not solid_top.has(cell.x) or cell.y < solid_top[cell.x]:
			solid_top[cell.x] = cell.y
	for x: int in range(used.position.x, end_x):
		if not solid_top.has(x) or not solid_top.has(x + 1):
			continue
		var floor_row: int = solid_top[x]
		var rise: int = floor_row - solid_top[x + 1]
		var face: Vector2i = Vector2i(x + 1, floor_row - 1)
		if rise <= COMFORT_CLIMB_TILES or cells.get(face) == LevelTiles.Kind.PLATFORM or not cells.has(face):
			continue
		var at: Vector2i = Vector2i(x + 1, solid_top[x + 1])
		if rise * TILE > jump.climb:
			_error(&"step_too_high", "подъём у x %.0f на %d тайл. (%.0f px), а прыжок только %.1f px — не запрыгнуть"
					% [(x + 1) * TILE, rise, rise * TILE, jump.climb], at)
		else:
			_warning(&"step_high", "подъём у x %.0f на %d тайл. — проходится на пределе, рекомендуемый максимум %d"
					% [(x + 1) * TILE, rise, COMFORT_CLIMB_TILES], at)


## Самокат едет по земле, пока впереди нет стены или края. Находим этот путь
## и ищем рядом уступы выше 2 тайлов: с отскока от самоката (его высота + отскок)
## на них можно запрыгнуть, хотя обычным прыжком нельзя
func _check_scooter(scooter: Dictionary, cells: Dictionary, used: Rect2i, bounce: float,
		side_tiles: int) -> void:
	var pos: Vector2 = _pos(scooter)
	var col: int = floori(pos.x / TILE)
	var floor_row: int = _find_floor_row(cells, used, pos)
	var floor_y: float = floor_row * TILE
	if floor_row == -1 or floor_y - pos.y > ObjectMetrics.value("scooter", "floor_snap_distance"):
		_error(&"not_on_ground", "%s не над землёй" % _label(scooter), scooter["at"])
		return

	# Путь: едем, пока под колесом земля той же высоты и впереди нет стены
	var path_left: int = col
	while _is_road(cells, path_left - 1, floor_row):
		path_left -= 1
	var path_right: int = col
	while _is_road(cells, path_right + 1, floor_row):
		path_right += 1
	var from_x: float = path_left * TILE
	var to_x: float = (path_right + 1) * TILE
	if path_right - path_left + 1 < 3:
		_warning(&"scooter_path_short", "%s: путь x %.0f..%.0f короче 3 тайлов, самокат будет дёргаться на месте"
				% [_label(scooter), from_x, to_x], scooter["at"])
	_check_ledges(scooter, from_x, to_x, path_left, path_right, floor_row, cells, used, bounce, side_tiles)


## Голубь ходит ±patrol_distance от точки старта (и встаёт на землю под ней)
func _check_pigeon(pigeon: Dictionary, cells: Dictionary, used: Rect2i, bounce: float,
		side_tiles: int) -> void:
	var pos: Vector2 = _pos(pigeon)
	var floor_row: int = _find_floor_row(cells, used, pos)
	var floor_y: float = floor_row * TILE
	# Не над землёй — уступы не считаем
	if floor_row == -1 or floor_y - pos.y > ObjectMetrics.value("pigeon", "floor_snap_distance"):
		return
	var half_width: float = ObjectMetrics.shape_size("pigeon").x / 2.0
	var patrol: float = LevelCatalog.scene_value(pigeon, "patrol_distance")
	var from_x: float = pos.x - patrol - half_width
	var to_x: float = pos.x + patrol + half_width
	_check_ledges(pigeon, from_x, to_x, floori(from_x / TILE), floori(to_x / TILE), floor_row,
			cells, used, bounce, side_tiles)


## Наземный враг (самокат, голубь): с отскока от него герой взлетает на его высоту + отскок.
## Предупреждаем, если рядом с путём (до side_tiles тайлов в стороны) есть такой уступ выше 2 тайлов
func _check_ledges(enemy: Dictionary, from_x: float, to_x: float, path_left: int, path_right: int,
		floor_row: int, cells: Dictionary, used: Rect2i, bounce: float, side_tiles: int) -> void:
	var reach: float = ObjectMetrics.shape_size(enemy["type"]).y + bounce
	var highest: int = 0
	var highest_x: float = 0.0
	for x: int in range(path_left - side_tiles, path_right + side_tiles + 1):
		for r: int in range(used.position.y, floor_row - 2):
			# Верх уступа: клетка, над которой пусто
			if not cells.has(Vector2i(x, r)) or cells.has(Vector2i(x, r - 1)):
				continue
			var above: int = floor_row - r
			if above * TILE <= reach + JumpModel.MARGIN and above > highest:
				highest = above
				highest_x = x * TILE
	if highest > 0:
		_warning(&"enemy_ledge", "%s: у пути x %.0f..%.0f уступ на %d тайл. выше (x %.0f). С отскока от врага можно подняться на %.0f px — проверь, что так и задумано"
				% [_label(enemy), from_x, to_x, highest, highest_x, reach], enemy["at"])


## Люк ставится точкой в левый верхний угол дыры: под ним провал ровно
## шириной width_tiles, края провала — на уровне точки люка
func _check_manhole(manhole: Dictionary, gaps: Array[Vector2i], top_of: Dictionary,
		cells: Dictionary, min_tiles: int) -> void:
	var pos: Vector2 = _pos(manhole)
	var width: int = LevelCatalog.scene_value(manhole, "width_tiles")
	var label: String = _label(manhole)
	if width < min_tiles:
		_error(&"manhole_narrow", "%s: дыра %d тайл., а бегущий герой (с кофе) точно падает только в дыру от %d тайл."
				% [label, width, min_tiles], manhole["at"])
	var col_f: float = pos.x / TILE
	var row_f: float = pos.y / TILE
	if col_f != roundf(col_f) or row_f != roundf(row_f):
		_error(&"manhole_off_grid", "%s: не по сетке. Точку люка ставь в левый верхний угол дыры (кратно %d px)"
				% [label, TILE], manhole["at"])
		return
	var col: int = int(col_f)
	var row: int = int(row_f)
	var gap: Vector2i = Vector2i(-1, -1)
	for g: Vector2i in gaps:
		if g.x <= col and col < g.y:
			gap = g
	if gap.x == -1:
		_error(&"manhole_no_hole", "%s: под люком нет дыры — сотри %d тайл. под ним" % [label, width], manhole["at"])
		return
	if gap != Vector2i(col, col + width):
		_error(&"manhole_hole_mismatch", "%s: дыра под ним x %.0f..%.0f (%d тайл.), а люк — x %.0f..%.0f (%d тайл.)"
				% [label, gap.x * TILE, gap.y * TILE, gap.y - gap.x, pos.x, pos.x + width * TILE, width],
				manhole["at"])
		return
	if top_of.get(col - 1, -1) != row or top_of.get(col + width, -1) != row:
		_error(&"manhole_not_on_road", "%s: не на уровне дороги — края дыры должны быть на высоте y %.0f"
				% [label, pos.y], manhole["at"])
		return
	for c: int in range(col, col + width):
		cells[Vector2i(c, row)] = LevelTiles.Kind.GROUND


## Транспорт на всём пути (от старта до старт + offset) не должен въезжать в землю:
## крыша над провалом — на уровне дороги, а сам он целиком внутри провала.
## Пересечение меньше полпикселя не считаем (касание краёв)
func _check_transport(transport: Dictionary, cells: Dictionary) -> void:
	var pos: Vector2 = _pos(transport)
	var offset: Vector2 = LevelCatalog.scene_value(transport, "offset")
	var label: String = _label(transport)
	# Едет по синусу: в середине пути в π/2 раза быстрее средней. Быстрее героя —
	# прыжок с крыши (герой забирает скорость платформы) летит дальше обычного
	var ratio: float = LevelCatalog.scene_value(transport, "speed_ratio")
	var peak: float = ratio * jump.speed * PI / 2.0
	if offset != Vector2.ZERO and peak > jump.speed + 0.5:
		_warning(&"transport_fast", "%s: в середине пути %.0f px/с — быстрее героя (%.0f). Прыжок с крыши улетит дальше таблицы провалов; speed_ratio не больше %.2f"
				% [label, peak, jump.speed, 2.0 / PI], transport["at"])
	var size: Vector2 = ObjectMetrics.shape_size(transport["type"])
	var top_left: Vector2 = pos + ObjectMetrics.shape_position(transport["type"]) - size / 2.0
	var swept: Rect2 = Rect2(top_left + Vector2(minf(0.0, offset.x), minf(0.0, offset.y)),
			size + offset.abs()).grow(-0.5)
	for cell: Vector2i in cells:
		var cell_rect: Rect2 = Rect2(Vector2(cell) * TILE, Vector2(TILE, TILE))
		if swept.intersects(cell_rect):
			_error(&"transport_hits_ground", "%s: на пути x %.0f..%.0f въезжает в землю (клетка x %.0f, y %.0f). Длина %.0f px — сдвинь старт или уменьши offset"
					% [label, swept.position.x - 0.5, swept.end.x + 0.5, cell_rect.position.x,
					cell_rect.position.y, size.x], transport["at"])
			return


## Турист — ступенька: комфортно до 2 тайлов, выше прыжка — не запрыгнуть.
## Края и стены он не замечает, поэтому весь его путь (±patrol_distance) — по ровной земле
func _check_tourist(tourist: Dictionary, cells: Dictionary, used: Rect2i) -> void:
	var shape: Vector2 = ObjectMetrics.shape_size("tourist")
	var label: String = _label(tourist)
	if shape.y > jump.climb:
		_error(&"tourist_too_tall", "%s: высота %.0f px, а прыжок только %.1f — на него не запрыгнуть"
				% [label, shape.y, jump.climb], tourist["at"])
	elif shape.y > COMFORT_CLIMB_TILES * TILE:
		_warning(&"tourist_tall", "%s: высота %.0f px — выше 2 тайлов, запрыгнуть на пределе"
				% [label, shape.y], tourist["at"])

	var pos: Vector2 = _pos(tourist)
	var floor_row: int = _find_floor_row(cells, used, pos)
	if floor_row == -1 or floor_row * TILE - pos.y > ObjectMetrics.value("tourist", "floor_snap_distance"):
		_error(&"not_on_ground", "%s не над землёй" % label, tourist["at"])
		return
	var patrol: float = LevelCatalog.scene_value(tourist, "patrol_distance")
	var from_x: float = pos.x - patrol - shape.x / 2.0
	var to_x: float = pos.x + patrol + shape.x / 2.0
	for col: int in range(floori(from_x / TILE), ceili(to_x / TILE)):
		if not _is_road(cells, col, floor_row):
			_error(&"tourist_path", "%s: ходит x %.0f..%.0f, а у x %.0f нет ровной земли (край или стена). Сдвинь его или уменьши patrol_distance"
					% [label, from_x, to_x, col * TILE], tourist["at"])
			return


## Зона подсказки: весь прямоугольник в границах уровня, точка не в земле,
## внутри есть воздух (иначе герой туда не попадёт)
func _check_hint_zone(zone: Dictionary, cells: Dictionary, used: Rect2i, left: float,
		right: float, fall_limit: float) -> void:
	var pos: Vector2 = _pos(zone)
	var size: Vector2 = LevelCatalog.scene_value(zone, "size")
	var rect: Rect2 = Rect2(pos.x, pos.y - size.y, size.x, size.y)
	var label: String = _label(zone)
	if LevelCatalog.json_value(zone, "preset") == "custom" and str(LevelCatalog.json_value(zone, "text")).strip_edges() == "":
		_error(&"hint_custom_no_text", "%s: своя подсказка (custom) без текста" % label, zone["at"])
	if size.x <= 0.0 or size.y <= 0.0:
		_error(&"hint_empty", "%s: размер зоны %s — герой в неё не попадёт" % [label, size], zone["at"])
		return
	if rect.position.x < left or rect.end.x > right or rect.end.y > fall_limit:
		_error(&"hint_out_of_bounds", "%s: зона x %.0f..%.0f выходит за уровень (x %.0f..%.0f)"
				% [label, rect.position.x, rect.end.x, left, right], zone["at"])
	# Клетки, которые задевает зона: воздух — не земля и не ниже низа земли
	# (там герой только падает). Воздуха нет — зона под землёй
	var from: Vector2i = Vector2i(floori(rect.position.x / TILE), floori(rect.position.y / TILE))
	var to: Vector2i = Vector2i(ceili(rect.end.x / TILE), ceili(rect.end.y / TILE))
	var air: int = 0
	for cx: int in range(from.x, to.x):
		for cy: int in range(from.y, to.y):
			if cy < used.end.y and not cells.has(Vector2i(cx, cy)):
				air += 1
	if air == 0:
		_error(&"hint_in_ground", "%s: зона в земле или под ней — герой туда не попадёт" % label, zone["at"])
	elif cells.has(Vector2i(floori(pos.x / TILE), floori((pos.y - 1.0) / TILE))):
		_error(&"hint_point_in_ground", "%s: точка зоны (левый нижний угол) под землёй — поставь её на поверхность"
				% label, zone["at"])


# ---------- Общее ----------

## Ряд тайлов земли под точкой pos (первая клетка вниз от неё), -1 — земли нет
func _find_floor_row(cells: Dictionary, used: Rect2i, pos: Vector2) -> int:
	var col: int = floori(pos.x / TILE)
	var row: int = floori(pos.y / TILE)
	for r: int in range(row, used.end.y):
		if cells.has(Vector2i(col, r)):
			return r
	return -1


## По клетке (x, row) самокат проедет: там земля, а над ней не стена
func _is_road(cells: Dictionary, x: int, row: int) -> bool:
	return cells.has(Vector2i(x, row)) and not cells.has(Vector2i(x, row - 1))


## Объекты группы каталога (start, finish, transport…)
func _objects_in_group(data: LevelData, group: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in data.all_objects():
		if LevelCatalog.get_entry(item["type"]).get("group") == group:
			result.append(item)
	return result


## Точка объекта на уровне, px
func _pos(item: Dictionary) -> Vector2:
	return LevelCatalog.world_position(item["type"], item["at"], item["off"])


## «Самокат (1278, 300)» — название и точка объекта для сообщений
func _label(item: Dictionary) -> String:
	var title: String = LevelCatalog.get_entry(item["type"]).get("title", item["type"])
	var pos: Vector2 = _pos(item)
	return "%s (%.0f, %.0f)" % [title, pos.x, pos.y]


func _error(code: StringName, text: String, cell: Vector2i = LevelIssue.NO_CELL) -> void:
	_issues.append(LevelIssue.error(code, text, cell))


func _warning(code: StringName, text: String, cell: Vector2i = LevelIssue.NO_CELL) -> void:
	_issues.append(LevelIssue.warning(code, text, cell))
