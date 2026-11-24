extends SceneTree

const USER_DIR_SCRIPT = preload("res://tests/support/test_user_dir.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var user_dir: RefCounted = USER_DIR_SCRIPT.new(self)
	var expected: int = 0
	var course: GDScript = load("res://levels/story/chkalovsk_course.gd")
	for section: Array in course.BLOCKS:
		expected += section.size()
	var catalog: GDScript = load("res://core/levels.gd")
	var failures: int = 0
	for entry: Dictionary in catalog.LIST:
		var chapter_number: int = entry.get("chapter", 0)
		if (chapter_number <= 1 and entry.get("kind") != "main") or not ResourceLoader.exists(entry["path"]):
			continue
		var scene: Node = load(entry["path"]).instantiate()
		root.add_child(scene)
		var count: int = 0
		if entry.get("kind") == "main":
			count = get_nodes_in_group(&"story_route_obstacle").size()
		else:
			for place: int in scene.ROUTE_OBSTACLES:
				scene._set_place(place, 45)
				var obstacles: Array[Node] = get_nodes_in_group(&"story_route_obstacle")
				if obstacles.size() != scene.ROUTE_OBSTACLES[place].size() - 1:
					print("ПРОВАЛ: глава %d, участок %s" % [chapter_number, scene.TITLES[place]])
					failures += 1
				count += obstacles.size()
		if chapter_number == 5:
			count += scene.SNOW_PILES.size() + scene.RIVER_OBSTACLES.size() + scene.YARD_OBSTACLES.size()
		failures += int(count != expected)
		print("%s — %d/%d" % [entry["title"], count, expected])
		root.remove_child(scene)
		scene.free()
		await process_frame
	user_dir.cleanup()
	quit(int(failures > 0))
