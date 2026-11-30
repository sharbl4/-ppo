extends SceneTree

const TILE := 256
const OUTPUT := "res://assets/ui/touch-stick.png"

func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(TILE, TILE)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	root.add_child(viewport)
	var painter := Node2D.new()
	painter.scale = Vector2.ONE * (float(TILE) / UiTokens.TOUCH_HEIGHT)
	viewport.add_child(painter)
	var atlas := Image.create_empty(TILE * 3, TILE, false, Image.FORMAT_RGBA8)
	for frame: int in 3:
		var paint := _paint.bind(painter, frame)
		painter.draw.connect(paint)
		painter.queue_redraw()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var sprite: Image = viewport.get_texture().get_image()
		_straight_alpha(sprite)
		atlas.blit_rect(sprite, Rect2i(0, 0, TILE, TILE), Vector2i(frame * TILE, 0))
		painter.draw.disconnect(paint)
	viewport.free()
	quit(atlas.save_png(OUTPUT))


func _paint(painter: CanvasItem, frame: int) -> void:
	var center: Vector2 = TouchStick.CENTER
	var radius: float = center.x - 2.0
	if frame < 2:
		TouchStick.draw_plate(painter, center, radius)
	if frame > 0:
		TouchStick.draw_knob(painter, center, radius, frame == 2)


func _straight_alpha(sprite: Image) -> void:
	for y: int in TILE:
		for x: int in TILE:
			var color: Color = sprite.get_pixel(x, y)
			if color.a > 0 and color.a < 1:
				sprite.set_pixel(x, y, Color(color.r / color.a, color.g / color.a, color.b / color.a, color.a))
