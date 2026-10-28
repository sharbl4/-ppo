class_name LevelTiles
extends RefCounted

## Тайлы уровня в JSON: виды клеток, сжатие строк (RLE) и автокрая.
##
## В JSON хранится не клетка атласа, а вид клетки: воздух, земля, стена, платформа.
## Клетку атласа при сборке выбирает autotile() по соседям — так же, как рисует
## Terrain «Земля» в редакторе Godot (раскладка — assets/sprites/tiles/README.md).
## Свой автотайл, а не set_cells_terrain_connect: он быстрее на телефоне
## и всегда даёт один и тот же результат.
##
## Строка в JSON — подряд идущие куски «<сколько><знак>», единица не пишется:
## "40.6#2W" — 40 клеток воздуха, 6 земли, 2 стены.

## Вид клетки
enum Kind { AIR, GROUND, WALL, PLATFORM }

## Знак вида клетки в строке JSON (по номеру Kind)
const CHARS: String = ".#W="
## Источник атласа в TileSet
const SOURCE_ID: int = 0
const WALL_ATLAS: Vector2i = Vector2i(4, 0)
## Платформа: левый конец, середина, правый конец
const PLATFORM_LEFT: Vector2i = Vector2i(5, 0)
const PLATFORM_MIDDLE: Vector2i = Vector2i(6, 0)
const PLATFORM_RIGHT: Vector2i = Vector2i(7, 0)
## Земля занимает в атласе квадрат 4×4: столбец — соседи слева и справа,
## строка — сверху и снизу (см. README атласа)
const GROUND_SIZE: int = 4


## Строка видов клеток → строка JSON
static func encode_row(row: PackedByteArray) -> String:
	var parts: PackedStringArray = []
	var i: int = 0
	while i < row.size():
		var kind: int = row[i]
		var count: int = 1
		while i + count < row.size() and row[i + count] == kind:
			count += 1
		parts.append((str(count) if count > 1 else "") + CHARS[kind])
		i += count
	return "".join(parts)


## Строка JSON → виды клеток. Не та длина или незнакомый знак — пустой массив
static func decode_row(text: String, width: int) -> PackedByteArray:
	var row: PackedByteArray = PackedByteArray()
	row.resize(width)
	var filled: int = 0
	var digits: String = ""
	for character: String in text:
		if character >= "0" and character <= "9":
			digits += character
			continue
		var kind: int = CHARS.find(character)
		var count: int = int(digits) if digits != "" else 1
		digits = ""
		if kind < 0 or count < 1 or filled + count > width:
			return PackedByteArray()
		_fill(row, filled, count, kind)
		filled += count
	if digits != "" or filled != width:
		return PackedByteArray()
	return row


## Клетка атласа для клетки cell. cells — все непустые клетки уровня: клетка → Kind
static func autotile(cells: Dictionary, cell: Vector2i) -> Vector2i:
	match cells.get(cell, Kind.AIR):
		Kind.WALL:
			return WALL_ATLAS
		Kind.PLATFORM:
			var left: bool = cells.get(cell + Vector2i.LEFT) == Kind.PLATFORM
			var right: bool = cells.get(cell + Vector2i.RIGHT) == Kind.PLATFORM
			if right and not left:
				return PLATFORM_LEFT
			if left and not right:
				return PLATFORM_RIGHT
			return PLATFORM_MIDDLE
	var column: int = _side_index(_is_ground(cells, cell + Vector2i.LEFT),
			_is_ground(cells, cell + Vector2i.RIGHT))
	var row: int = _side_index(_is_ground(cells, cell + Vector2i.UP),
			_is_ground(cells, cell + Vector2i.DOWN))
	return Vector2i(column, row)


## Вид клетки по клетке атласа (из нарисованного уровня). Незнакомая — -1
static func kind_of(atlas: Vector2i) -> int:
	if atlas.x >= 0 and atlas.x < GROUND_SIZE and atlas.y >= 0 and atlas.y < GROUND_SIZE:
		return Kind.GROUND
	if atlas == WALL_ATLAS:
		return Kind.WALL
	if atlas in [PLATFORM_LEFT, PLATFORM_MIDDLE, PLATFORM_RIGHT]:
		return Kind.PLATFORM
	return -1


## Столбец (или строка) квадрата земли по соседям с двух сторон: первая сторона —
## слева (сверху), вторая — справа (снизу). Сосед только со второй — 0, с обеих — 1,
## только с первой — 2, ни с одной — 3
static func _side_index(first: bool, second: bool) -> int:
	if first and second:
		return 1
	if second:
		return 0
	if first:
		return 2
	return 3


static func _is_ground(cells: Dictionary, cell: Vector2i) -> bool:
	return cells.get(cell) == Kind.GROUND


## Заполнить count клеток строки с from видом kind
static func _fill(row: PackedByteArray, from: int, count: int, kind: int) -> void:
	for i: int in range(from, from + count):
		row[i] = kind
