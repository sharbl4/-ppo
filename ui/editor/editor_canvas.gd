class_name EditorCanvas
extends Control

## Полотно редактора: сетка, тайлы, объекты, выбор, жесты мышью/касанием и камера.

enum ToolMode { BUILD, EDIT, DELETE }

signal camera_changed

const MIN_ZOOM: float = 0.35
const MAX_ZOOM: float = 3.0
const ZOOM_STEP: float = 1.15
const TILE: float = LevelCatalog.TILE

var session: EditorSession
var tool_mode: ToolMode = ToolMode.BUILD
var selected_type: String = "start"
var tile_kind: int = -1
var camera_center: Vector2 = Vector2(320.0, 160.0)
var zoom: float = 1.0
var exercise_cells: Array[Vector2i] = []

var _painting: bool = false
var _panning: bool = false
var _last_pointer: Vector2 = Vector2.ZERO
var _last_cell: Vector2i = Vector2i(2147483647, 2147483647)
var _dragged: Dictionary = {}
var _touches: Dictionary[int, Vector2] = {}
var _pinch_distance: float = 0.0
var _pinch_center: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	resized.connect(_on_resized)
	queue_redraw()


func _on_resized() -> void:
	queue_redraw()
	camera_changed.emit()


## Привязать модель и обновлять полотно после транзакции
func bind_session(value: EditorSession) -> void:
	if session != null and session.changed.is_connected(queue_redraw):
		session.changed.disconnect(queue_redraw)
	session = value
	if session != null:
		session.changed.connect(queue_redraw)
	queue_redraw()


## Экранную точку перевести в мировые пиксели уровня
func screen_to_world(point: Vector2) -> Vector2:
	return (point - size * 0.5) / zoom + camera_center


## Мировую точку уровня перевести в координаты полотна
func world_to_screen(point: Vector2) -> Vector2:
	return (point - camera_center) * zoom + size * 0.5


## Клетка тайловой сетки под экранной точкой
func cell_at(point: Vector2) -> Vector2i:
	var world: Vector2 = screen_to_world(point)
	return Vector2i(floori(world.x / TILE), floori(world.y / TILE))


## Увеличить/уменьшить масштаб вокруг точки, не сдвигая содержимое под пальцем
func zoom_at(point: Vector2, factor: float) -> void:
	var before: Vector2 = screen_to_world(point)
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	var after: Vector2 = screen_to_world(point)
	camera_center += before - after
	queue_redraw()
	camera_changed.emit()


## Переместить камеру на экранное смещение
func pan_by(delta: Vector2) -> void:
	camera_center -= delta / zoom
	queue_redraw()
	camera_changed.emit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTokens.SURFACE_ALT)
	_draw_grid()
	_draw_level()
	_draw_cursor()


func _draw_grid() -> void:
	var top_left: Vector2 = screen_to_world(Vector2.ZERO)
	var bottom_right: Vector2 = screen_to_world(size)
	var first_x: int = maxi(0, floori(top_left.x / TILE))
	var last_x: int = mini(LevelCatalog.MAX_SIZE.x, ceili(bottom_right.x / TILE))
	var first_y: int = maxi(0, floori(top_left.y / TILE))
	var last_y: int = mini(LevelCatalog.MAX_SIZE.y, ceili(bottom_right.y / TILE))
	var color: Color = UiTokens.BORDER
	for x: int in range(first_x, last_x + 1):
		var screen_x: float = world_to_screen(Vector2(x * TILE, 0.0)).x
		draw_line(Vector2(screen_x, 0.0), Vector2(screen_x, size.y), color, 1.0)
	for y: int in range(first_y, last_y + 1):
		var screen_y: float = world_to_screen(Vector2(0.0, y * TILE)).y
		draw_line(Vector2(0.0, screen_y), Vector2(size.x, screen_y), color, 1.0)


func _draw_level() -> void:
	if session == null or session.data == null:
		return
	var top_left: Vector2 = screen_to_world(Vector2.ZERO)
	var bottom_right: Vector2 = screen_to_world(size)
	var cells: Dictionary = session.current_cells()
	for cell: Vector2i in cells:
		var rect: Rect2 = _cell_rect(cell)
		if not rect.intersects(Rect2(top_left, bottom_right - top_left)):
			continue
		var kind: int = cells[cell]
		var color: Color = _tile_color(kind)
		draw_rect(_screen_rect(rect), color)
		draw_rect(_screen_rect(rect), UiTokens.PRIMARY_DARK, false, maxf(1.0, zoom))
	for item: Dictionary in session.data.all_objects():
		_draw_object(item)
	for cell: Vector2i in exercise_cells:
		if not cells.has(cell):
			var rect: Rect2 = _screen_rect(_cell_rect(cell))
			draw_rect(rect.grow(-1), Color(0.97, 0.73, 0.28, 0.34))
			draw_rect(rect.grow(-1), Color("a56c25"), false, 1.0)


func _draw_object(item: Dictionary) -> void:
	var rect: Rect2 = _object_rect(item)
	var screen_rect: Rect2 = _screen_rect(rect)
	var color: Color = _category_color(item["type"])
	draw_rect(screen_rect, color)
	var selected: bool = session.selected == item
	draw_rect(screen_rect, UiTokens.INK if selected else UiTokens.PRIMARY_DARK, false,
			maxf(2.0, zoom * 2.0 if selected else zoom))
	if zoom >= 0.65:
		var title: String = LevelCatalog.get_entry(item["type"]).get("title", item["type"])
		var font: Font = ThemeDB.fallback_font
		var font_size: int = maxi(UiTokens.FONT_SMALL, roundi(UiTokens.FONT_SMALL * zoom))
		draw_string(font, screen_rect.position + Vector2(UiTokens.SPACE_1, font_size + UiTokens.SPACE_1),
				title, HORIZONTAL_ALIGNMENT_LEFT, screen_rect.size.x - UiTokens.SPACE_2, font_size,
				UiTokens.INK)


func _draw_cursor() -> void:
	if not _painting and not _panning:
		return
	var cell: Vector2i = cell_at(get_local_mouse_position())
	draw_rect(_screen_rect(_cell_rect(cell)), UiTokens.PRIMARY, false, maxf(2.0, zoom * 2.0))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)
	elif event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		zoom_at(event.position, ZOOM_STEP)
		accept_event()
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		zoom_at(event.position, 1.0 / ZOOM_STEP)
		accept_event()
		return
	if event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT:
		_panning = event.pressed
		_last_pointer = event.position
		accept_event()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_pointer_down(event.position)
	else:
		_pointer_up()
	accept_event()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _panning:
		pan_by(event.position - _last_pointer)
		_last_pointer = event.position
	elif _painting:
		_pointer_move(event.position)


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_pointer_down(event.position)
		else:
			_pointer_up()
			_start_pinch()
	else:
		_touches.erase(event.index)
		if _painting:
			_pointer_up()
		if _touches.size() == 1:
			var remaining: Vector2 = _touches.values()[0]
			_pointer_down(remaining)
	accept_event()


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return
	_touches[event.index] = event.position
	if _touches.size() >= 2:
		_update_pinch()
	elif _painting:
		_pointer_move(event.position)
	accept_event()


func _pointer_down(point: Vector2) -> void:
	grab_focus()
	var cell: Vector2i = cell_at(point)
	_last_cell = Vector2i(2147483647, 2147483647)
	match tool_mode:
		ToolMode.BUILD:
			if tile_kind >= 0:
				_begin_paint(cell)
			else:
				_place_selected(cell)
		ToolMode.EDIT:
			_dragged = _item_at(cell)
			if not _dragged.is_empty():
				session.select(_dragged)
				session.begin_transaction()
				_painting = true
		ToolMode.DELETE:
			if session == null:
				return
			session.begin_transaction()
			_painting = true
			_erase_at(cell)
	_last_pointer = point
	queue_redraw()


func _pointer_move(point: Vector2) -> void:
	var cell: Vector2i = cell_at(point)
	if cell == _last_cell:
		return
	_last_cell = cell
	match tool_mode:
		ToolMode.BUILD:
			if tile_kind >= 0:
				_paint_cell(cell)
		ToolMode.EDIT:
			if not _dragged.is_empty() and session != null:
				session.move_object(_dragged, cell)
				session.changed.emit()
		ToolMode.DELETE:
			_erase_at(cell)
	queue_redraw()


func _pointer_up() -> void:
	if _painting and session != null:
		session.commit_transaction()
	_painting = false
	_dragged = {}
	_last_cell = Vector2i(2147483647, 2147483647)
	queue_redraw()


func _begin_paint(cell: Vector2i) -> void:
	if session == null:
		return
	session.begin_transaction()
	_painting = true
	_paint_cell(cell)


func _paint_cell(cell: Vector2i) -> void:
	if not exercise_cells.is_empty() and not exercise_cells.has(cell):
		return
	if session == null or cell.x < 0 or cell.y < 0 \
			or cell.x >= LevelCatalog.MAX_SIZE.x or cell.y >= LevelCatalog.MAX_SIZE.y:
		return
	session.set_tile(cell, tile_kind)
	_last_cell = cell
	session.changed.emit()


func _place_selected(cell: Vector2i) -> void:
	if session == null or selected_type.is_empty():
		return
	session.begin_transaction()
	session.place_object(selected_type, cell)
	session.commit_transaction()
	var placed: Array[Dictionary] = session.data.objects_of(selected_type)
	if not placed.is_empty():
		session.select(placed.back())


func _erase_at(cell: Vector2i) -> void:
	if session == null:
		return
	var item: Dictionary = _item_at(cell)
	if not item.is_empty():
		session.remove_object(item)
	else:
		session.set_tile(cell, LevelTiles.Kind.AIR)


func _item_at(cell: Vector2i) -> Dictionary:
	if session == null or session.data == null:
		return {}
	var items: Array[Dictionary] = session.data.all_objects()
	items.reverse()
	for item: Dictionary in items:
		if _object_rect(item).has_point(Vector2(cell) * TILE + Vector2.ONE * (TILE * 0.5)):
			return item
	return {}


func _start_pinch() -> void:
	if _touches.size() < 2:
		return
	var points: Array = _touches.values()
	_pinch_center = (points[0] + points[1]) * 0.5
	_pinch_distance = points[0].distance_to(points[1])
	_panning = true


func _update_pinch() -> void:
	var points: Array = _touches.values()
	var center: Vector2 = (points[0] + points[1]) * 0.5
	var distance: float = points[0].distance_to(points[1])
	pan_by(center - _pinch_center)
	if _pinch_distance > 0.0 and distance > 0.0:
		zoom_at(center, distance / _pinch_distance)
	_pinch_center = center
	_pinch_distance = distance


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * TILE, Vector2.ONE * TILE)


func _screen_rect(rect: Rect2) -> Rect2:
	return Rect2(world_to_screen(rect.position), rect.size * zoom)


func _object_rect(item: Dictionary) -> Rect2:
	var entry: Dictionary = LevelCatalog.get_entry(item["type"])
	var footprint: Array = entry.get("size", [1, 1])
	var at: Vector2i = item["at"]
	var width: float = float(footprint[0]) * TILE
	var height: float = float(footprint[1]) * TILE
	return Rect2(Vector2(at.x * TILE, (at.y + 1) * TILE - height), Vector2(width, height))


func _tile_color(kind: int) -> Color:
	match kind:
		LevelTiles.Kind.GROUND:
			return UiTokens.PRIMARY
		LevelTiles.Kind.PLATFORM:
			return UiTokens.GOLD
		LevelTiles.Kind.WALL:
			return UiTokens.TEXT_MUTED
	return UiTokens.SURFACE


func _category_color(type: String) -> Color:
	var category: int = LevelCatalog.get_entry(type).get("category", LevelCatalog.Category.DECOR)
	match category:
		LevelCatalog.Category.START:
			return UiTokens.PRIMARY
		LevelCatalog.Category.BONUS:
			return UiTokens.GOLD
		LevelCatalog.Category.ENEMY:
			return UiTokens.WARNING
		LevelCatalog.Category.TRANSPORT:
			return UiTokens.TEXT_MUTED
		LevelCatalog.Category.HAZARD:
			return UiTokens.DANGER
		LevelCatalog.Category.HINT:
			return UiTokens.PRIMARY_LIGHT
	return UiTokens.WHITE
