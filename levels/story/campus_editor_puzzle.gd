extends RefCounted

const PATH: String = "res://levels/story/campus_editor_playtest.json"
const EDITOR: String = "res://ui/editor/editor_screen.tscn"
const BACKDROP = preload("res://levels/story/campus_playtest_art.gd")
const MISSING: Array[Vector2i] = [Vector2i(8, 8), Vector2i(9, 8), Vector2i(10, 8),
	Vector2i(11, 8), Vector2i(12, 8), Vector2i(13, 8), Vector2i(14, 8)]


static func draft() -> LevelData:
	var data := LevelData.new()
	data.id = "campus_corridor"
	data.title = "Коридор Г‑415Г"
	data.district = "soviet"
	var cells: Dictionary = {}
	for column: int in range(23):
		var cell := Vector2i(column, 8)
		if not MISSING.has(cell):
			cells[cell] = LevelTiles.Kind.GROUND
	data.set_cells(cells)
	data.add_object("start", Vector2i(2, 7))
	data.add_object("finish_flag", Vector2i(20, 7))
	return data


static func repaired(data: LevelData) -> bool:
	for cell: Vector2i in MISSING:
		if data.get_tile(cell) != LevelTiles.Kind.GROUND:
			return false
	return true


static func decorate(level: Node2D) -> void:
	var finish: Area2D = level.get_node("FinishFlag1")
	finish.get_node("Flag").hide()
	finish.get_node("Pole").hide()
	level.get_node("Background").hide()
	var backdrop: Node2D = BACKDROP.new()
	backdrop.door_x = finish.position.x
	backdrop.z_index = -2
	level.add_child(backdrop)
	backdrop.ready.connect(_frame_playtest.bind(level), CONNECT_DEFERRED)


static func _frame_playtest(level: Node2D) -> void:
	var camera: Camera2D = level.get_node("Player/Camera2D")
	camera.frame_world(Rect2i(0, -166, 368, 360))
	camera.snap_to_player()
