class_name EditorMinimap
extends Control

## Мини-карта уровня. Касание переносит камеру к выбранному месту.

const PADDING: float = UiTokens.SPACE_2
const TILE: float = LevelCatalog.TILE

var canvas: EditorCanvas
var session: EditorSession


## Подключить карту к полотну и текущей сессии
func bind(value_canvas: EditorCanvas, value_session: EditorSession) -> void:
	canvas = value_canvas
	session = value_session
	if canvas != null:
		canvas.camera_changed.connect(queue_redraw)
	if session != null:
		session.changed.connect(queue_redraw)
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(128, 72)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTokens.SURFACE, true)
	draw_rect(Rect2(Vector2.ZERO, size), UiTokens.BORDER, false)
	if session == null or session.data == null or session.data.size == Vector2i.ZERO:
		return
	var data: LevelData = session.data
	var available: Rect2 = Rect2(Vector2.ONE * PADDING, size - Vector2.ONE * PADDING * 2.0)
	var scale: float = minf(available.size.x / data.size.x, available.size.y / data.size.y)
	var map_size: Vector2 = Vector2(data.size) * scale
	var top_left: Vector2 = available.position + (available.size - map_size) * 0.5
	for cell: Vector2i in data.used_cells():
		var local: Vector2i = cell - data.origin
		var rect: Rect2 = Rect2(top_left + Vector2(local) * scale, Vector2.ONE * maxf(scale, 1.0))
		draw_rect(rect, _tile_color(data.get_tile(cell)))
	for item: Dictionary in data.all_objects():
		var local: Vector2 = (Vector2(item["at"] - data.origin) + Vector2(0.5, 0.5)) * scale
		draw_circle(top_left + local, maxf(1.5, scale), UiTokens.DANGER if item["type"] == "finish_flag" \
				or item["type"] == "finish_gates" else UiTokens.INK)
	var visible: Rect2 = Rect2(canvas.screen_to_world(Vector2.ZERO),
			canvas.screen_to_world(canvas.size) - canvas.screen_to_world(Vector2.ZERO))
	var camera_rect: Rect2 = Rect2(top_left + (visible.position / TILE - Vector2(data.origin)) * scale,
			visible.size / TILE * scale)
	draw_rect(camera_rect, UiTokens.IRTYSH_BLUE, false, 1.5)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed or event is InputEventScreenTouch and event.pressed:
		if canvas != null and session != null and session.data != null:
			var data: LevelData = session.data
			var available: Rect2 = Rect2(Vector2.ONE * PADDING, size - Vector2.ONE * PADDING * 2.0)
			var scale: float = minf(available.size.x / maxf(1.0, data.size.x),
					available.size.y / maxf(1.0, data.size.y))
			var map_size: Vector2 = Vector2(data.size) * scale
			var top_left: Vector2 = available.position + (available.size - map_size) * 0.5
			var world: Vector2 = (get_local_mouse_position() - top_left) / scale + Vector2(data.origin) * TILE
			canvas.camera_center = world
			canvas.queue_redraw()
			canvas.camera_changed.emit()
			queue_redraw()
		accept_event()


func _tile_color(kind: int) -> Color:
	match kind:
		LevelTiles.Kind.GROUND:
			return UiTokens.IRTYSH_BLUE
		LevelTiles.Kind.PLATFORM:
			return UiTokens.GOLD
		LevelTiles.Kind.WALL:
			return UiTokens.TEXT_MUTED
	return UiTokens.SURFACE_ALT
