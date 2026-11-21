extends RefCounted

## Ввод для физической проверки переходов: прыжки по видимым стенам и краям опор.
const FRAME_LIMIT: int = 1800
const COURSE_PATH: String = "res://levels/story/chkalovsk_course.gd"


## Пройти участок обычным вводом, без перемещения героя или изменения его физики.
static func cross(tree: SceneTree, level: Node, captures: String = "") -> bool:
	var hero: CharacterBody2D = level.get_node("Player")
	var captured: bool = false
	var course_type: GDScript = load(COURSE_PATH)
	var steam_type: GDScript = load("res://levels/story/neftyaniki_street_trap.gd")
	for frame: int in FRAME_LIMIT:
		await tree.physics_frame
		await tree.process_frame
		if tree.paused:
			break
		if not captured and not captures.is_empty() and DisplayServer.get_name() != "headless" and hero.position.x > 800:
			captured = true
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_png(captures.path_join("course_%d.png" % level.course_id))
		if hero.position.x >= course_type.EXIT - 8:
			Input.action_release("move_right")
			Input.action_release("jump")
			return true
		var vent: Node2D = level._course.get_node_or_null("SteamVent")
		if vent != null and vent.get("phase") != steam_type.Phase.CLEAR:
			var distance: float = vent.position.x - hero.position.x
			if distance > 0 and distance < 60.0:
				Input.action_release("move_right")
				Input.action_release("jump")
				continue
		Input.action_press("move_right")
		if hero.velocity.y >= 0:
			Input.action_release("jump")
		if not hero.is_on_floor():
			continue
		var space: PhysicsDirectSpaceState2D = hero.get_world_2d().direct_space_state
		var wall: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			hero.position, hero.position + Vector2(30,0), 1, [hero.get_rid()])
		var feet: Vector2 = hero.position + Vector2(36,4)
		var floor_ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			feet, feet + Vector2(0,64), 1, [hero.get_rid()])
		var danger: bool = false
		for child: Node in level._course.get_children():
			if child is Area2D and child.has_method("move") and not child.get("dead"):
				var distance: float = child.position.x - hero.position.x
				danger = danger or (distance > 0 and distance < 66)
		if not space.intersect_ray(wall).is_empty() or space.intersect_ray(floor_ray).is_empty() or danger:
			Input.action_press("jump")
	Input.action_release("move_right")
	Input.action_release("jump")
	print("Маршрут ", level.course_id, ": остановка в ", hero.position)
	return false
