extends SceneTree

## Проверка уровня. Запуск (одна команда, см. CLAUDE.md):
##   timeout 90 <godot> --headless --path . -s tools/checks/check_level.gd -- res://levels/sandbox/level_sandbox.tscn [1.4]
## Второе число — скорость игры (game_speed), по умолчанию — как в GameState.
## Печатает ОШИБКИ и ПРЕДУПРЕЖДЕНИЯ. Код выхода 1, если есть ошибки.
## Уровень загружается, но не запускается: объекты не двигаются.
## Объекты узнаём по пути их сцены (class_name в -s скриптах не используем).

const COFFEE_RULE_TIME: float = 6.0  # правило уровней: ~6 с бега с кофе
const MARGIN: float = 16.0           # запас: 1 тайл
# Провал «только с кофе» без кофе физически не перепрыгнуть, поэтому снизу
# хватает полтайла запаса (с тайлом для кофе не осталось ни одной ширины)
const COFFEE_LOW_MARGIN: float = 8.0
# Люк: у дальнего края дыры бегущий герой уже ниже дороги хотя бы на столько —
# тогда он упирается в стенку и падает, а не проезжает по краю
const MANHOLE_DROP: float = 3.0

const PLAYER_SCENE: String = "res://characters/player/player.tscn"
const FINISH_SCRIPT: String = "res://objects/finish/finish.gd"  # флаг, Тарские ворота
const CUP_SCENE: String = "res://objects/pickups/coffee_cup.tscn"
const BIRD_SCENE: String = "res://objects/pickups/omsk_bird.tscn"
const TRANSPORT_SCRIPT: String = "res://core/moving_platform.gd"
const SCOOTER_SCENE: String = "res://characters/enemies/scooter/scooter.tscn"
const PIGEON_SCENE: String = "res://characters/enemies/pigeon/pigeon.tscn"
const TOURIST_SCENE: String = "res://characters/enemies/tourist/tourist.tscn"
const MANHOLE_SCENE: String = "res://objects/hazards/manhole.tscn"
const HINT_ZONE_SCENE: String = "res://objects/hints/hint_zone.tscn"
const LEVELS_SCRIPT: String = "res://core/levels.gd"

var errors: int = 0
var warnings: int = 0
var level: Node
# Путь проверяемого уровня (для порядка уровней в Levels.LIST)
var level_path: String = ""
# Длина физического шага в игровых секундах: при game_speed 1.4 шаг в 1.4 раза длиннее
var dt: float = 1.0 / 60.0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Укажи уровень: -- res://levels/имя.tscn")
		quit(2)
		return
	var path: String = args[0]
	level_path = path
	# Скорость игры: из командной строки или значение по умолчанию из GameState
	var game_state: Node = load("res://autoload/game_state.gd").new()
	var game_speed: float = game_state.game_speed
	game_state.free()
	if args.size() > 1:
		game_speed = float(args[1])
	dt = game_speed / ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)
	var scene: PackedScene = load(path)
	if scene == null:
		print("Не удалось загрузить ", path)
		quit(2)
		return
	level = scene.instantiate()
	print("Проверка уровня ", path, " (скорость игры ", game_speed, ")")
	check_level()
	print("Итого: ошибок %d, предупреждений %d" % [errors, warnings])
	level.free()
	quit(1 if errors > 0 else 0)


func error(text: String) -> void:
	errors += 1
	print("  ОШИБКА: ", text)


func warning(text: String) -> void:
	warnings += 1
	print("  ПРЕДУПРЕЖДЕНИЕ: ", text)


## Позиция узла в координатах уровня (уровень не в дереве, global_position нет)
func level_pos(node: Node) -> Vector2:
	var pos: Vector2 = Vector2.ZERO
	var current: Node = node
	while current != null and current != level:
		if current is Node2D:
			pos += current.position
		current = current.get_parent()
	return pos


## Все объекты, расставленные на уровне (экземпляры сцен), без их внутренних узлов
func placed_objects() -> Array[Node]:
	var result: Array[Node] = []
	var stack: Array[Node] = [level]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child: Node in node.get_children():
			if child.scene_file_path != "":
				result.append(child)
			else:
				stack.append(child)
	return result


func has_script(node: Node, script_path: String) -> bool:
	var script: Script = node.get_script()
	return script != null and script.resource_path == script_path


func is_transport(node: Node) -> bool:
	return has_script(node, TRANSPORT_SCRIPT)


func has_scene(node: Node, scene_path: String) -> bool:
	return node.scene_file_path == scene_path


## Время в воздухе прыжка до той же высоты (покадрово, как в игре), считая от кадра,
## когда герой ещё на краю. coyote — сколько кадров после схода с края он ещё бежит
## и падает, прежде чем прыгнуть (0 — прыжок прямо с края).
## В кадре прыжка гравитации нет: герой сразу летит со скоростью прыжка
func air_time(player: Node, glide: bool, coyote: int) -> float:
	var vy: float = 0.0
	var y: float = 0.0
	var t: float = 0.0
	if coyote > 0:
		# Кадр, в котором герой сходит с края, потом падение без прыжка
		t = dt
		for i in coyote - 1:
			vy += player.gravity * dt
			y += vy * dt
			t += dt
	vy = player.jump_velocity
	y += vy * dt
	t += dt
	# Летим, пока не вернёмся на высоту края (на подъёме герой может быть и ниже её)
	while (y < 0.0 or vy < 0.0) and t < 10.0:
		vy += player.gravity * dt
		if glide and vy > 0.0:
			vy = minf(vy, player.glide_fall_speed)
		y += vy * dt
		t += dt
	return t


## Сколько кадров после схода с края ещё можно прыгнуть (как coyote_timer у героя).
## Сложение времени неточное, поэтому считаем с запасом в кадр — для наибольшей
## дальности лишний кадр безопасен
func coyote_frames(player: Node) -> int:
	var frames: int = 0
	while frames * dt < player.coyote_time + 0.000001:
		frames += 1
	return frames


## Высота прыжка с начальной скоростью velocity. from_floor — прыжок с земли
## (в первом кадре без гравитации); отскок от врага — уже в воздухе, гравитация сразу
func jump_height(player: Node, velocity: float, from_floor: bool) -> float:
	var vy: float = velocity
	var y: float = 0.0
	if from_floor:
		y = vy * dt
	var top: float = y
	while vy < 0.0:
		vy += player.gravity * dt
		y += vy * dt
		top = minf(top, y)
	return -top


func check_level() -> void:
	var objects: Array[Node] = placed_objects()
	var player: Node = null
	var finishes: Array[Node] = []
	for node: Node in objects:
		if has_scene(node, PLAYER_SCENE):
			player = node
		elif has_script(node, FINISH_SCRIPT):
			finishes.append(node)
	if player == null:
		error("нет героя (старта)")
	if finishes.is_empty():
		error("нет финиша")
	for finish: Node in finishes:
		check_next_level(finish)

	var ground: TileMapLayer = level.get_node_or_null("Ground")
	if ground == null:
		warning("нет TileMapLayer «Ground» — проверка земли и провалов пропущена")
		return
	var used: Rect2i = ground.get_used_rect()
	if used.size == Vector2i.ZERO:
		error("земля (Ground) не нарисована")
		return
	var tile: float = ground.tile_set.tile_size.x
	var origin: Vector2 = level_pos(ground)
	var left: float = origin.x + used.position.x * tile
	var right: float = origin.x + used.end.x * tile
	var fall_margin: float = 64.0
	if level.get("fall_margin") != null:
		fall_margin = level.get("fall_margin")
	var fall_limit: float = origin.y + used.end.y * tile + fall_margin
	print("  Земля: x %.0f..%.0f, падение ниже y %.0f" % [left, right, fall_limit])

	# Объекты вне уровня и не в папках
	for node: Node in objects:
		var pos: Vector2 = level_pos(node)
		if pos.x < left or pos.x > right or pos.y > fall_limit:
			error("%s (%.0f, %.0f) вне границ уровня" % [node.name, pos.x, pos.y])
		var in_root: bool = node.get_parent() == level
		var is_ui: bool = node.scene_file_path.begins_with("res://ui/")
		if in_root and node != player and not finishes.has(node) and not is_ui:
			warning("%s лежит в корне уровня, а не в папке (Enemies, Pickups…)" % node.name)
		# Декор рисуется за героем, только если лежит в Decor (она первая в дереве)
		var is_decor: bool = node.scene_file_path.begins_with("res://objects/decor/")
		if is_decor and node.get_parent() != level.get_node_or_null("Decor"):
			warning("%s — декор, положи его в папку Decor" % node.name)

	# Зоны подсказок: целиком в уровне и не в земле
	var cells: Dictionary = {}
	for cell: Vector2i in ground.get_used_cells():
		cells[cell] = true
	for node: Node in objects:
		if has_scene(node, HINT_ZONE_SCENE):
			check_hint_zone(node, cells, used, origin, tile, left, right, fall_limit)

	if player == null:
		return

	# Дальности прыжков по параметрам героя этого уровня. Полный прыжок (кнопка зажата).
	# *_max — прыжок точно с края: на эту дальность можно рассчитывать.
	# *_far — прыжок с опозданием на coyote_time: дальше этого не перелететь никак
	var width: float = player.get_node("CollisionShape2D").shape.size.x
	var speed: float = player.speed
	var fast: float = speed * player.coffee_speed_multiplier
	var coyote: int = coyote_frames(player)
	var normal_max: float = speed * air_time(player, false, 0) + width
	var coffee_max: float = fast * air_time(player, false, 0) + width
	var glide_max: float = speed * air_time(player, true, 0) + width
	var both_max: float = fast * air_time(player, true, 0) + width
	var normal_far: float = speed * air_time(player, false, coyote) + width
	var coffee_far: float = fast * air_time(player, false, coyote) + width
	var glide_far: float = speed * air_time(player, true, coyote) + width
	var both_far: float = fast * air_time(player, true, coyote) + width
	var climb: float = jump_height(player, player.jump_velocity, true)
	print("  Прыжок с края / с опозданием (coyote): обычный %.0f / %.0f, с кофе %.0f / %.0f, с птицей %.0f / %.0f, кофе+птица %.0f / %.0f px, высота %.1f px" \
			% [normal_max, normal_far, coffee_max, coffee_far, glide_max, glide_far,
			both_max, both_far, climb])

	# Верхний тайл в каждом столбце
	var top_of: Dictionary = {}
	for cell: Vector2i in ground.get_used_cells():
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

	var cups: Array[Node] = []
	var birds: Array[Node] = []
	var transports: Array[Node] = []
	var scooters: Array[Node] = []
	var pigeons: Array[Node] = []
	var manholes: Array[Node] = []
	var tourists: Array[Node] = []
	for node: Node in objects:
		if has_scene(node, CUP_SCENE):
			cups.append(node)
		elif has_scene(node, BIRD_SCENE):
			birds.append(node)
		elif is_transport(node):
			transports.append(node)
		elif has_scene(node, SCOOTER_SCENE):
			scooters.append(node)
		elif has_scene(node, PIGEON_SCENE):
			pigeons.append(node)
		elif has_scene(node, TOURIST_SCENE):
			tourists.append(node)
		elif has_scene(node, MANHOLE_SCENE):
			manholes.append(node)

	# Туристы: весь путь по ровной земле
	for tourist: Node in tourists:
		check_tourist(tourist, climb, cells, used, origin, tile)
	# Люки: стоят ровно над своей дырой. Закрытый люк для самоката — дорога
	var manhole_min: int = manhole_min_tiles(player, width, tile)
	if not manholes.is_empty():
		print("  Люк: бегущий герой точно падает в дыру от %d тайл." % manhole_min)
	for manhole: Node in manholes:
		check_manhole(manhole, gaps, top_of, cells, origin, tile, manhole_min)
	# Наземные враги (самокат, голубь): где ездят и на что с отскока от них можно запрыгнуть
	var bounce: float = jump_height(player, player.stomp_bounce_high, false)
	# Докуда в сторону долетает герой, пока взлетает с отскока (+ тайл запаса).
	# При скорости 120 это 4 тайла, при 192 — 6
	var rise_time: float = -player.stomp_bounce_high / player.gravity
	var side_tiles: int = ceili((speed * rise_time + tile) / tile)
	for scooter: Node in scooters:
		check_scooter(scooter, cells, used, origin, tile, bounce, side_tiles)
	for pigeon: Node in pigeons:
		check_pigeon(pigeon, cells, used, origin, tile, bounce, side_tiles)
	for t: Node in transports:
		check_transport(t, ground, origin, tile, speed)

	for gap: Vector2i in gaps:
		var gap_left: float = origin.x + gap.x * tile
		var gap_right: float = origin.x + gap.y * tile
		var w: float = gap_right - gap_left
		var label: String = "провал x %.0f..%.0f (%d тайл., %.0f px)" % [gap_left, gap_right, gap.y - gap.x, w]

		# Высота краёв: >0 — дальний край выше
		var rise: int = top_of[gap.x - 1] - top_of[gap.y]
		if rise != 0:
			var rise_px: float = rise * tile
			if rise_px > climb:
				error("%s: дальний край выше на %.0f px, а прыжок только %.0f" % [label, rise_px, climb])
			else:
				warning("%s: края на разной высоте (%+d тайл.), дальность прыжка посчитана для ровных краёв" % [label, rise])

		# Какие бонусы могут быть активны у края
		var coffee_near: bool = false
		for cup: Node in cups:
			var d: float = gap_left - level_pos(cup).x
			if d >= 0.0 and d <= fast * COFFEE_RULE_TIME:
				coffee_near = true
		var bird_near: bool = false
		for bird: Node in birds:
			var d: float = gap_left - level_pos(bird).x
			var bird_speed: float = fast if coffee_near else speed
			if d >= 0.0 and d <= bird_speed * bird.duration:
				bird_near = true
		# can — докуда точно долетит, can_far — дальше не долетит никак
		var can: float = normal_max
		var can_far: float = normal_far
		var with: String = "без бонусов"
		if coffee_near and bird_near:
			can = both_max
			can_far = both_far
			with = "с кофе и птицей"
		elif bird_near:
			can = glide_max
			can_far = glide_far
			with = "с птицей"
		elif coffee_near:
			can = coffee_max
			can_far = coffee_far
			with = "с кофе"

		# Транспорт над провалом: его путь закрывает провал (остаток — обычный прыжок)
		var bridged: bool = false
		for t: Node in transports:
			var pos: Vector2 = level_pos(t)
			var offset: Vector2 = t.offset
			var half: float = t.get_node("CollisionShape2D").shape.size.x / 2.0
			var path_left: float = pos.x + minf(0.0, offset.x) - half
			var path_right: float = pos.x + maxf(0.0, offset.x) + half
			var miss: float = maxf(0.0, path_left - gap_left) + maxf(0.0, gap_right - path_right)
			if miss <= normal_max - MARGIN:
				bridged = true

		if bridged:
			if w > normal_far + MARGIN and w <= can_far:
				error("%s: задуман для транспорта, но перелетается %s (до %.0f px)" % [label, with, can_far])
			elif w > normal_far + MARGIN and w <= can_far + MARGIN:
				warning("%s: для транспорта, но %s до перелёта не хватает меньше тайла" % [label, with])
			continue

		if w > can:
			error("%s: не пройти %s (максимум %.0f px). Нужен бонус перед провалом или транспорт" % [label, with, can])
		elif w > can - MARGIN:
			warning("%s: %s на пределе, запас меньше тайла (максимум %.0f px)" % [label, with, can])

		# Ширина между категориями (нет запаса в тайл ни к одной).
		# Снизу категории запас считаем от прыжка с опозданием: без бонуса никак не перелететь
		var in_category: bool = w <= normal_max - MARGIN \
				or (w >= normal_far + COFFEE_LOW_MARGIN and w <= coffee_max - MARGIN) \
				or (w >= coffee_far + MARGIN and w <= glide_max - MARGIN)
		if not in_category and w <= glide_far:
			if coffee_near and w > normal_max - MARGIN and w <= coffee_far:
				error("%s: ширина между категориями, и кофе рядом его открывает. См. таблицу провалов" % label)
			else:
				warning("%s: ширина между категориями (нет запаса в тайл). См. таблицу провалов" % label)


## Самокат едет по земле, пока впереди нет стены или края. Находим этот путь
## и ищем рядом уступы выше 2 тайлов: с отскока от самоката (его высота + отскок)
## на них можно запрыгнуть, хотя обычным прыжком нельзя
## Следующий уровень: по умолчанию — из Levels.LIST, next_level финиша — переопределение.
## Указан — файл должен быть, а с порядком в списке — лучше совпадать
func check_next_level(finish: Node) -> void:
	# Не по class_name (см. CLAUDE.md): скрипт -s компилируется раньше autoload
	var levels: GDScript = load(LEVELS_SCRIPT)
	var next: String = finish.get("next_level")
	var by_list: String = levels.next_in_list(level_path)
	var index: int = levels.find(level_path)
	if index >= 0 and levels.is_wip(index):
		print("  Уровень в работе (wip в Levels.LIST): в обычной сборке — «в разработке»,"
				+ " не сыграть; готов — убери флаг")
	if next == "":
		if index < 0:
			print("  Следующий уровень: уровня нет в Levels.LIST — после итогов финал")
			return
		# Уровни в работе играбельны только в отладочной сборке: следующий — для обеих
		var keep: bool = levels.show_wip
		levels.show_wip = true
		var debug_target: String = levels.next_main(level_path)
		levels.show_wip = false
		var release_target: String = levels.next_main(level_path)
		levels.show_wip = keep
		if debug_target == release_target:
			print("  Следующий уровень: %s (по Levels.LIST)" % _next_name(release_target))
		else:
			print("  Следующий уровень: в отладочной сборке %s, в обычной %s (уровни в работе"
					% [_next_name(debug_target), _next_name(release_target)]
					+ " пропускаются; по Levels.LIST)")
		return
	if not ResourceLoader.exists(next):
		error("%s: next_level — нет такого файла: %s" % [finish.name, next])
		return
	if index < 0:
		warning("%s: next_level указан, а уровня нет в Levels.LIST — порядок не сверить" % finish.name)
	elif next != by_list:
		var expected: String = by_list if by_list != "" else "ничего (дальше финал)"
		warning("%s: next_level %s расходится с порядком в Levels.LIST (там дальше %s). Если не нарочно — оставь пустым"
				% [finish.name, next, expected])
	else:
		print("  Следующий уровень: %s (next_level совпадает с Levels.LIST — можно не указывать)" % next)



## Куда ведёт финиш — для сообщений: путь или «финал»
func _next_name(path: String) -> String:
	return path if path != "" else "финал"


func check_scooter(scooter: Node, cells: Dictionary, used: Rect2i, origin: Vector2,
		tile: float, bounce: float, side_tiles: int) -> void:
	var pos: Vector2 = level_pos(scooter)
	var col: int = floori((pos.x - origin.x) / tile)
	var floor_row: int = find_floor_row(cells, used, origin, tile, pos)
	var floor_y: float = origin.y + floor_row * tile
	if floor_row == -1 or floor_y - pos.y > scooter.floor_snap_distance:
		error("%s (%.0f, %.0f) не над землёй" % [scooter.name, pos.x, pos.y])
		return

	# Путь: едем, пока под колесом земля той же высоты и впереди нет стены
	var path_left: int = col
	while is_road(cells, path_left - 1, floor_row):
		path_left -= 1
	var path_right: int = col
	while is_road(cells, path_right + 1, floor_row):
		path_right += 1
	var from_x: float = origin.x + path_left * tile
	var to_x: float = origin.x + (path_right + 1) * tile
	if path_right - path_left + 1 < 3:
		warning("%s: путь x %.0f..%.0f короче 3 тайлов, самокат будет дёргаться на месте" \
				% [scooter.name, from_x, to_x])

	check_ledges(scooter, from_x, to_x, path_left, path_right, floor_row,
			cells, used, origin, tile, bounce, side_tiles)


## Голубь ходит ±patrol_distance от точки старта (и встаёт на землю под ней)
func check_pigeon(pigeon: Node, cells: Dictionary, used: Rect2i, origin: Vector2,
		tile: float, bounce: float, side_tiles: int) -> void:
	var pos: Vector2 = level_pos(pigeon)
	var floor_row: int = find_floor_row(cells, used, origin, tile, pos)
	var floor_y: float = origin.y + floor_row * tile
	# Не над землёй — уступы не считаем
	if floor_row == -1 or floor_y - pos.y > pigeon.floor_snap_distance:
		return
	var half_width: float = pigeon.get_node("CollisionShape2D").shape.size.x / 2.0
	var from_x: float = pos.x - pigeon.patrol_distance - half_width
	var to_x: float = pos.x + pigeon.patrol_distance + half_width
	var path_left: int = floori((from_x - origin.x) / tile)
	var path_right: int = floori((to_x - origin.x) / tile)
	check_ledges(pigeon, from_x, to_x, path_left, path_right, floor_row,
			cells, used, origin, tile, bounce, side_tiles)


## Наземный враг (самокат, голубь): с отскока от него герой взлетает на его высоту + отскок.
## Предупреждаем, если рядом с путём (до side_tiles тайлов в стороны) есть такой уступ выше 2 тайлов
func check_ledges(enemy: Node, from_x: float, to_x: float, path_left: int, path_right: int,
		floor_row: int, cells: Dictionary, used: Rect2i, origin: Vector2,
		tile: float, bounce: float, side_tiles: int) -> void:
	var height: float = enemy.get_node("CollisionShape2D").shape.size.y
	var reach: float = height + bounce
	var highest: int = 0
	var highest_x: float = 0.0
	for x in range(path_left - side_tiles, path_right + side_tiles + 1):
		for r in range(used.position.y, floor_row - 2):
			# Верх уступа: клетка, над которой пусто
			if not cells.has(Vector2i(x, r)) or cells.has(Vector2i(x, r - 1)):
				continue
			var above: int = floor_row - r
			if above * tile <= reach + MARGIN and above > highest:
				highest = above
				highest_x = origin.x + x * tile
	if highest > 0:
		warning("%s: у пути x %.0f..%.0f уступ на %d тайл. выше (x %.0f). С отскока от врага можно подняться на %.0f px — проверь, что так и задумано" \
				% [enemy.name, from_x, to_x, highest, highest_x, reach])


## Люк ставится точкой в левый верхний угол дыры: под ним провал ровно
## шириной width_tiles, края провала — на уровне точки люка
func check_manhole(manhole: Node, gaps: Array[Vector2i], top_of: Dictionary,
		cells: Dictionary, origin: Vector2, tile: float, min_tiles: int) -> void:
	var pos: Vector2 = level_pos(manhole)
	var width: int = manhole.width_tiles
	var label: String = "%s (%.0f, %.0f)" % [manhole.name, pos.x, pos.y]
	if width < min_tiles:
		error("%s: дыра %d тайл., а бегущий герой (с кофе) точно падает только в дыру от %d тайл." \
				% [label, width, min_tiles])
	var col_f: float = (pos.x - origin.x) / tile
	var row_f: float = (pos.y - origin.y) / tile
	if col_f != roundf(col_f) or row_f != roundf(row_f):
		error("%s: не по сетке. Точку люка ставь в левый верхний угол дыры (кратно %d px)" % [label, tile])
		return
	var col: int = int(col_f)
	var row: int = int(row_f)
	var gap: Vector2i = Vector2i(-1, -1)
	for g: Vector2i in gaps:
		if g.x <= col and col < g.y:
			gap = g
	if gap.x == -1:
		error("%s: под люком нет дыры — сотри в Ground %d тайл. под ним" % [label, width])
		return
	if gap != Vector2i(col, col + width):
		error("%s: дыра под ним x %.0f..%.0f (%d тайл.), а люк — x %.0f..%.0f (%d тайл.)" \
				% [label, origin.x + gap.x * tile, origin.x + gap.y * tile, gap.y - gap.x,
				pos.x, pos.x + width * tile, width])
		return
	if top_of.get(col - 1, -1) != row or top_of.get(col + width, -1) != row:
		error("%s: не на уровне дороги — края дыры должны быть на высоте y %.0f" % [label, pos.y])
		return
	for c in range(col, col + width):
		cells[Vector2i(c, row)] = true


## Транспорт на всём пути (от старта до старт + offset) не должен въезжать в землю:
## крыша над провалом — на уровне дороги, а сам он целиком внутри провала.
## Пересечение меньше полпикселя не считаем (касание краёв)
func check_transport(transport: Node, ground: TileMapLayer, origin: Vector2, tile: float,
		hero_speed: float) -> void:
	var pos: Vector2 = level_pos(transport)
	var offset: Vector2 = transport.offset
	# Едет по синусу: в середине пути в π/2 раза быстрее средней. Быстрее героя —
	# прыжок с крыши (герой забирает скорость платформы) летит дальше обычного
	var peak: float = transport.speed_ratio * hero_speed * PI / 2.0
	if offset != Vector2.ZERO and peak > hero_speed + 0.5:
		warning("%s (%.0f, %.0f): в середине пути %.0f px/с — быстрее героя (%.0f). Прыжок с крыши улетит дальше таблицы провалов; speed_ratio не больше %.2f" 				% [transport.name, pos.x, pos.y, peak, hero_speed, 2.0 / PI])
	var shape_node: CollisionShape2D = transport.get_node("CollisionShape2D")
	var size: Vector2 = shape_node.shape.size
	var top_left: Vector2 = pos + shape_node.position - size / 2.0
	var swept: Rect2 = Rect2(top_left + Vector2(minf(0.0, offset.x), minf(0.0, offset.y)),
			size + offset.abs()).grow(-0.5)
	for cell: Vector2i in ground.get_used_cells():
		var cell_rect: Rect2 = Rect2(origin + Vector2(cell) * tile, Vector2(tile, tile))
		if swept.intersects(cell_rect):
			error("%s (%.0f, %.0f): на пути x %.0f..%.0f въезжает в землю (клетка x %.0f, y %.0f). Длина %.0f px — сдвинь старт или уменьши offset" \
					% [transport.name, pos.x, pos.y, swept.position.x - 0.5, swept.end.x + 0.5,
					cell_rect.position.x, cell_rect.position.y, size.x])
			return


## Самая узкая дыра люка (в тайлах), в которую бегущий без прыжка герой точно падает:
## у дальнего края он ниже дороги хотя бы на MANHOLE_DROP. Худший случай — бег с кофе
## и потерянный кадр: герой сначала проходит шаг над дырой и только потом начинает падать
func manhole_min_tiles(player: Node, width: float, tile: float) -> int:
	var step: float = player.speed * player.coffee_speed_multiplier * dt
	var tiles: int = 1
	while tiles < 10:
		# Сколько целых кадров герой падает, пока передний край не дошёл до дальнего края
		var frames: int = maxi(0, floori((tiles * tile - width - step) / step))
		var drop: float = player.gravity * dt * dt * frames * (frames + 1) / 2.0
		if drop >= MANHOLE_DROP:
			return tiles
		tiles += 1
	return tiles


## Турист — ступенька: комфортно до 2 тайлов, выше прыжка — не запрыгнуть.
## Края и стены он не замечает, поэтому весь его путь (±patrol_distance) — по ровной земле
func check_tourist(tourist: Node, climb: float, cells: Dictionary, used: Rect2i,
		origin: Vector2, tile: float) -> void:
	var shape: Vector2 = tourist.get_node("CollisionShape2D").shape.size
	var height: float = shape.y
	if height > climb:
		error("%s: высота %.0f px, а прыжок только %.1f — на него не запрыгнуть" % [tourist.name, height, climb])
	elif height > 2.0 * MARGIN:
		warning("%s: высота %.0f px — выше 2 тайлов, запрыгнуть на пределе" % [tourist.name, height])

	var pos: Vector2 = level_pos(tourist)
	var floor_row: int = find_floor_row(cells, used, origin, tile, pos)
	if floor_row == -1 or origin.y + floor_row * tile - pos.y > tourist.floor_snap_distance:
		error("%s (%.0f, %.0f) не над землёй" % [tourist.name, pos.x, pos.y])
		return
	var from_x: float = pos.x - tourist.patrol_distance - shape.x / 2.0
	var to_x: float = pos.x + tourist.patrol_distance + shape.x / 2.0
	for col in range(floori((from_x - origin.x) / tile), ceili((to_x - origin.x) / tile)):
		if not is_road(cells, col, floor_row):
			error("%s (%.0f, %.0f): ходит x %.0f..%.0f, а у x %.0f нет ровной земли (край или стена). Сдвинь его или уменьши patrol_distance" 					% [tourist.name, pos.x, pos.y, from_x, to_x, origin.x + col * tile])
			return


## Зона подсказки: весь прямоугольник в границах уровня, точка не в земле,
## внутри есть воздух (иначе герой туда не попадёт), лежит в папке Hints
func check_hint_zone(zone: Node, cells: Dictionary, used: Rect2i, origin: Vector2, tile: float,
		left: float, right: float, fall_limit: float) -> void:
	var pos: Vector2 = level_pos(zone)
	var size: Vector2 = zone.size
	var rect: Rect2 = Rect2(pos.x, pos.y - size.y, size.x, size.y)
	var name_pos: String = "%s (%.0f, %.0f)" % [zone.name, pos.x, pos.y]
	if zone.preset == zone.get_script().Preset.CUSTOM and zone.text.strip_edges() == "":
		error("%s: подсказка CUSTOM без текста" % name_pos)
	if size.x <= 0.0 or size.y <= 0.0:
		error("%s: размер зоны %s — герой в неё не попадёт" % [name_pos, size])
		return
	if rect.position.x < left or rect.end.x > right or rect.end.y > fall_limit:
		error("%s: зона x %.0f..%.0f выходит за уровень (x %.0f..%.0f)" 				% [name_pos, rect.position.x, rect.end.x, left, right])
	# Клетки, которые задевает зона: воздух — не земля и не ниже низа земли
	# (там герой только падает). Воздуха нет — зона под землёй
	var from: Vector2i = Vector2i(floori((rect.position.x - origin.x) / tile), floori((rect.position.y - origin.y) / tile))
	var to: Vector2i = Vector2i(ceili((rect.end.x - origin.x) / tile), ceili((rect.end.y - origin.y) / tile))
	var air: int = 0
	for cx in range(from.x, to.x):
		for cy in range(from.y, to.y):
			if cy < used.end.y and not cells.has(Vector2i(cx, cy)):
				air += 1
	if air == 0:
		error("%s: зона в земле или под ней — герой туда не попадёт" % name_pos)
	elif cells.has(Vector2i(floori((pos.x - origin.x) / tile), floori((pos.y - 1.0 - origin.y) / tile))):
		error("%s: точка зоны (левый нижний угол) под землёй — поставь её на поверхность" % name_pos)
	if zone.get_parent() != level.get_node_or_null("Hints"):
		warning("%s — зона подсказки, положи её в папку Hints" % zone.name)


## Ряд тайлов земли под точкой pos (первая клетка вниз от неё), -1 — земли нет
func find_floor_row(cells: Dictionary, used: Rect2i, origin: Vector2, tile: float, pos: Vector2) -> int:
	var col: int = floori((pos.x - origin.x) / tile)
	var row: int = floori((pos.y - origin.y) / tile)
	for r in range(row, used.end.y):
		if cells.has(Vector2i(col, r)):
			return r
	return -1


## По клетке (x, row) самокат проедет: там земля, а над ней не стена
func is_road(cells: Dictionary, x: int, row: int) -> bool:
	return cells.has(Vector2i(x, row)) and not cells.has(Vector2i(x, row - 1))
