extends SceneTree
## Render the static portions of story scenes with the Compatibility renderer.

const DESTINATION := "res://assets/sprites/performance"
const STAGES := {
	1: [1, 2, 3, 5, 6, 7, 8, 9, 10],
	2: [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21],
	3: [0, 1, 2, 3, 4, 5, 6, 7],
	4: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
	5: [0, 1, 2, 4, 7, 8, 9],
	6: [0, 1, 2, 3, 4, 5, 6, 7, 9, 10],
}


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("This tool needs a graphical renderer.")
		quit(1)
		return
	var settings := root.get_node("Settings")
	settings.set_graphics_preset(settings.GraphicsPreset.PERFORMANCE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DESTINATION))
	var camera_script: GDScript = load("res://characters/player/player_camera.gd")
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	var errors := 0
	if "underpass" in OS.get_cmdline_user_args():
		var chapter: Node = load("res://levels/story/chapter_04.tscn").instantiate()
		var painter: Node2D = chapter.ART.new()
		painter.chapter = chapter
		painter._background_only = true
		painter.bake_underpass_crowd = true
		painter.position = -Vector2(painter.UNDERPASS_CROWD_BOUNDS.position)
		viewport.size = painter.UNDERPASS_CROWD_BOUNDS.size
		viewport.transparent_bg = true
		viewport.add_child(painter)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var result := viewport.get_texture().get_image().save_png(painter.UNDERPASS_CROWD_PATH)
		chapter.free()
		viewport.free()
		quit(result)
		return
	if "rides" in OS.get_cmdline_user_args():
		var painter: Node2D = load("res://levels/story/white_nights_art.gd").new()
		painter._background_only = true
		painter.bake_ride_layer = "buildings"
		viewport.transparent_bg = true
		viewport.size = Vector2i(660, 144)
		viewport.add_child(painter)
		for layer: String in ["buildings", "houses", "lights"]:
			painter.bake_ride_layer = layer
			painter.queue_redraw()
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			if viewport.get_texture().get_image().save_png(DESTINATION + "/ride-%s.png" % layer) != OK:
				errors += 1
		quit(errors)
		return
	if "train" in OS.get_cmdline_user_args():
		var painter: Node2D = load("res://levels/story/gambler_art.gd").new()
		painter.bake_train_strip = true
		painter._background_only = true
		viewport.transparent_bg = true
		viewport.size = Vector2i(780, 124)
		viewport.add_child(painter)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		quit(int(viewport.get_texture().get_image().save_png(DESTINATION + "/metro-train-strip.png") != OK))
		return
	var view_script: GDScript = load("res://levels/story/chkalovsk_view.gd")
	if "passages" in OS.get_cmdline_user_args():
		var course_script: GDScript = load("res://levels/story/chkalovsk_course.gd")
		var chapter: Node = load("res://levels/story/chapter_01.tscn").instantiate()
		chapter.place = chapter.Place.PASSAGE
		chapter.camera = camera_script.new()
		chapter.camera.limit_left = 0
		chapter.camera.limit_right = int(course_script.WIDTH)
		chapter.camera.limit_top = course_script.BACKDROP_TOP
		chapter.camera.limit_bottom = course_script.BACKDROP_BOTTOM
		viewport.size = Vector2i(chapter.camera.limit_right,
			chapter.camera.limit_bottom - chapter.camera.limit_top)
		var painter: Node2D = view_script.new()
		painter.chapter = chapter
		painter.baking_passage = true
		painter.position.y = -chapter.camera.limit_top
		viewport.add_child(painter)
		for route: int in course_script.GAPS.size():
			var course: Node2D = course_script.new()
			course.route = route
			course.baking = true
			course.position.y = painter.position.y
			viewport.add_child(course)
			chapter.course_id = route
			painter.queue_redraw()
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var image := viewport.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			if image.save_png(course_script.BACKDROP_PATH % route) != OK:
				errors += 1
			course.free()
		painter.free()
		chapter.camera.free()
		chapter.free()
		viewport.free()
		quit(errors)
		return
	if "bus73" in OS.get_cmdline_user_args():
		var crowd: GDScript = load("res://levels/story/neftyaniki_view.gd")
		for layer: String in ["street", "frame", "cabin", "shell"]:
			var painter: Node2D = crowd.new() if layer == "shell" else view_script.new()
			var top: int = {"cabin": -25, "shell": -30}.get(layer, 0)
			var size: Vector2i = {"street": Vector2i(156, 74), "frame": Vector2i(148, 82)}.get(layer,
				Vector2i(640, 384 - top))
			var host: Node
			if top != 0:
				host = load("res://levels/story/chapter_0%d.tscn" % (2 if layer == "shell" else 1)).instantiate()
				host.camera = camera_script.new()
				host.camera.limit_left = 0
				host.camera.limit_right = size.x
				host.camera.limit_top = top
				host.camera.limit_bottom = 384
				painter.chapter = host
			painter.bus73_bake = layer
			painter.position.y = -top
			viewport.size = size
			viewport.transparent_bg = layer == "frame"
			viewport.add_child(painter)
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var image := viewport.get_texture().get_image()
			if layer != "frame":
				image.convert(Image.FORMAT_RGB8)
			if image.save_png(DESTINATION + "/bus73-%s.png" % layer) != OK:
				errors += 1
			painter.free()
			if host != null:
				host.camera.free()
				host.free()
		quit(errors)
		return
	var chkalovsk_only := "chkalovsk" in OS.get_cmdline_user_args()
	if not chkalovsk_only:
		errors += await _bake_bus_previews(viewport, view_script)
	var chapters: Array = [1] if chkalovsk_only else STAGES.keys()
	for number: int in chapters:
		var path := "res://levels/story/chapter_%02d.tscn" % number
		var chapter: Node = load(path).instantiate()
		chapter.camera = camera_script.new()
		var art: Node2D = chapter.ART.new()
		art.chapter = chapter
		art.baking_background = true
		if "_background_only" in art:
			art._background_only = true
		viewport.add_child(art)
		var stages: Array = [chapter.Place.COURT, chapter.Place.GARAGES] if chkalovsk_only else STAGES[number]
		for stage: int in stages:
			chapter.place = stage
			var top: int = {1: -25, 2: -30, 3: -30}.get(number, 0)
			if number == 1 and stage == chapter.Place.KOSMOS:
				top = -90
			var bottom := 490 if number == 6 and stage == chapter.Place.METRO else (375 if top < 0 else 360)
			viewport.size = Vector2i(chapter.WIDTHS[stage], bottom - top)
			chapter.camera.limit_left = 0
			chapter.camera.limit_right = viewport.size.x
			chapter.camera.limit_top = top
			chapter.camera.limit_bottom = bottom
			art.position.y = -top
			art.queue_redraw()
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var image := viewport.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			var output := "%s/chapter_%02d-%02d.png" % [DESTINATION, number, stage]
			if image.save_png(output) != OK:
				errors += 1
			else:
				print(output)
		art.free()
		chapter.camera.free()
		chapter.free()
	viewport.free()
	quit(errors)


func _bake_bus_previews(viewport: SubViewport, view_script: GDScript) -> int:
	var errors := 0
	var bus_window: Node2D = view_script.new()
	bus_window.baking_bus_window = true
	viewport.add_child(bus_window)
	viewport.size = Vector2i(217, 74)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var city := viewport.get_texture().get_image()
	city.convert(Image.FORMAT_RGB8)
	if city.save_png(DESTINATION + "/bus-window-city.png") != OK:
		errors += 1
	bus_window.free()
	var crowd_script: GDScript = load("res://levels/story/neftyaniki_view.gd")
	var bus_crowd: Node2D = crowd_script.new()
	bus_crowd.baking_bus_crowd = true
	bus_crowd._background_only = true
	viewport.add_child(bus_crowd)
	viewport.size = Vector2i(500, 160)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if viewport.get_texture().get_image().save_png(DESTINATION + "/bus-crowd.png") != OK:
		errors += 1
	bus_crowd.free()
	viewport.transparent_bg = false
	return errors
