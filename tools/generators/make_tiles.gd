extends SceneTree

## Одноразовый генератор тайлов-заглушек. Запуск в два шага (см. CLAUDE.md):
##   1) ... -s tools/generators/make_tiles.gd -- png      — рисует assets/sprites/tiles/tiles.png
##   2) ... --editor --quit                     — Godot импортирует картинку
##   3) ... -s tools/generators/make_tiles.gd -- tileset  — собирает levels/tiles/tileset.tres
## ВНИМАНИЕ: шаг 3 перезаписывает TileSet. После ручных правок TileSet в редакторе
## его не запускать. Чтобы заменить графику, достаточно заменить tiles.png.

const TILE: int = 16
const PNG_PATH: String = "res://assets/sprites/tiles/tiles.png"
const TILESET_PATH: String = "res://levels/tiles/tileset.tres"

# Раскладка земли: клетка атласа -> с каких сторон есть соседняя земля
# (T — сверху, R — справа, B — снизу, L — слева)
const GROUND: Dictionary = {
	Vector2i(0, 0): "RB", Vector2i(1, 0): "LRB", Vector2i(2, 0): "LB", Vector2i(3, 0): "B",
	Vector2i(0, 1): "TRB", Vector2i(1, 1): "TRBL", Vector2i(2, 1): "TLB", Vector2i(3, 1): "TB",
	Vector2i(0, 2): "TR", Vector2i(1, 2): "TRL", Vector2i(2, 2): "TL", Vector2i(3, 2): "T",
	Vector2i(0, 3): "R", Vector2i(1, 3): "LR", Vector2i(2, 3): "L", Vector2i(3, 3): "",
}
const WALL: Vector2i = Vector2i(4, 0)
const PLATFORMS: Array[Vector2i] = [Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0)]

const SOIL: Color = Color(0.45, 0.4, 0.42)
const SOIL_DARK: Color = Color(0.32, 0.28, 0.3)
const GRASS: Color = Color(0.35, 0.6, 0.3)
const BRICK: Color = Color(0.6, 0.3, 0.22)
const MORTAR: Color = Color(0.78, 0.72, 0.65)
const PLANK: Color = Color(0.3, 0.6, 0.35)
const PLANK_DARK: Color = Color(0.2, 0.42, 0.25)


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("png"):
		make_png()
	elif args.has("tileset"):
		make_tileset()
	else:
		print("Укажи шаг: -- png или -- tileset")
	quit()


func make_png() -> void:
	var image: Image = Image.create(8 * TILE, 4 * TILE, false, Image.FORMAT_RGBA8)
	for cell: Vector2i in GROUND:
		draw_ground(image, cell, GROUND[cell])
	draw_wall(image, WALL)
	for i in PLATFORMS.size():
		draw_platform(image, PLATFORMS[i], i == 0, i == PLATFORMS.size() - 1)
	image.save_png(ProjectSettings.globalize_path(PNG_PATH))
	print("Сохранено: ", PNG_PATH)


func fill(image: Image, cell: Vector2i, rect: Rect2i, color: Color) -> void:
	image.fill_rect(Rect2i(cell * TILE + rect.position, rect.size), color)


## Земля: тело, тёмная кайма там, где нет соседа, трава сверху
func draw_ground(image: Image, cell: Vector2i, sides: String) -> void:
	fill(image, cell, Rect2i(0, 0, TILE, TILE), SOIL)
	# Камешки в теле, чтобы было видно сетку
	fill(image, cell, Rect2i(4, 7, 2, 2), SOIL_DARK)
	fill(image, cell, Rect2i(10, 11, 2, 2), SOIL_DARK)
	if not sides.contains("L"):
		fill(image, cell, Rect2i(0, 0, 1, TILE), SOIL_DARK)
	if not sides.contains("R"):
		fill(image, cell, Rect2i(TILE - 1, 0, 1, TILE), SOIL_DARK)
	if not sides.contains("B"):
		fill(image, cell, Rect2i(0, TILE - 1, TILE, 1), SOIL_DARK)
	if not sides.contains("T"):
		fill(image, cell, Rect2i(0, 0, TILE, 4), GRASS)


func draw_wall(image: Image, cell: Vector2i) -> void:
	fill(image, cell, Rect2i(0, 0, TILE, TILE), MORTAR)
	# Два ряда кирпичей со сдвигом
	for row in 2:
		var y: int = row * 8
		var shift: int = 4 if row == 1 else 0
		for x in range(-8, TILE, 8):
			var left: int = clampi(x + shift, 0, TILE)
			var right: int = clampi(x + shift + 7, 0, TILE)
			if right > left:
				fill(image, cell, Rect2i(left, y, right - left, 7), BRICK)


func draw_platform(image: Image, cell: Vector2i, is_left: bool, is_right: bool) -> void:
	fill(image, cell, Rect2i(0, 0, TILE, 6), PLANK)
	fill(image, cell, Rect2i(0, 5, TILE, 1), PLANK_DARK)
	if is_left:
		fill(image, cell, Rect2i(0, 0, 1, 6), PLANK_DARK)
	if is_right:
		fill(image, cell, Rect2i(TILE - 1, 0, 1, 6), PLANK_DARK)


func make_tileset() -> void:
	var texture: Texture2D = load(PNG_PATH)
	if texture == null:
		print("Нет импортированной картинки. Сначала шаги 1 и 2.")
		return
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()
	tile_set.add_terrain_set()
	tile_set.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_SIDES)
	tile_set.add_terrain(0)
	tile_set.set_terrain_name(0, 0, "Земля")
	tile_set.set_terrain_color(0, 0, GRASS)

	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(source, 0)

	var half: float = TILE / 2.0
	var full: PackedVector2Array = [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	var neighbors: Dictionary = {
		"T": TileSet.CELL_NEIGHBOR_TOP_SIDE, "R": TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
		"B": TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, "L": TileSet.CELL_NEIGHBOR_LEFT_SIDE,
	}
	for cell: Vector2i in GROUND:
		source.create_tile(cell)
		var data: TileData = source.get_tile_data(cell, 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, full)
		data.terrain_set = 0
		data.terrain = 0
		for side: String in GROUND[cell]:
			data.set_terrain_peering_bit(neighbors[side], 0)

	source.create_tile(WALL)
	var wall: TileData = source.get_tile_data(WALL, 0)
	wall.add_collision_polygon(0)
	wall.set_collision_polygon_points(0, 0, full)

	# Платформа: коллизия по верхним 6 пикселям, только сверху (one way)
	var top: PackedVector2Array = [Vector2(-half, -half), Vector2(half, -half), Vector2(half, -half + 6), Vector2(-half, -half + 6)]
	for cell: Vector2i in PLATFORMS:
		source.create_tile(cell)
		var data: TileData = source.get_tile_data(cell, 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, top)
		data.set_collision_polygon_one_way(0, 0, true)

	var err: Error = ResourceSaver.save(tile_set, TILESET_PATH)
	print("Сохранено: ", TILESET_PATH, " код ", err)
