extends SceneTree
## Render with Godot Compatibility to rebuild the two Performance backgrounds.
const OUTPUT := "res://assets/sprites/central/"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use the Compatibility renderer with a graphical display.")
		quit(1)
		return
	var script: GDScript = load("res://levels/story/chapter_05.gd")
	var chapter: Node = script.new()
	chapter.camera = load("res://characters/player/player_camera.gd").new()
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var art: Node2D = chapter.ART.new()
	art.chapter = chapter
	art._background_only = true
	viewport.add_child(art)
	var errors := 0
	for place: int in [chapter.Place.BRIDGE, chapter.Place.KIROVSK]:
		chapter.place = place
		viewport.size = Vector2i(chapter.WIDTHS[place], 360)
		chapter.camera.limit_left = 0
		chapter.camera.limit_top = 0
		chapter.camera.limit_right = viewport.size.x
		chapter.camera.limit_bottom = viewport.size.y
		art.queue_redraw()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var name := "leningrad-bridge-performance" if place == chapter.Place.BRIDGE else "kirovsk-performance"
		var image := viewport.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var error := image.save_png(OUTPUT + name + ".png")
		if error != OK:
			push_error("Could not write " + name + " (" + error_string(error) + ")")
			errors += 1
		else:
			print("Baked ", name, " ", image.get_size())
	viewport.free()
	chapter.camera.free()
	chapter.free()
	quit(errors)
