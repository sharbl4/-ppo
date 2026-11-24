extends RefCounted


static func blocked(player: CharacterBody2D) -> bool:
	if not player.is_on_floor() or not player.is_on_wall():
		return false
	for index: int in player.get_slide_collision_count():
		var collision: KinematicCollision2D = player.get_slide_collision(index)
		var body: Node = collision.get_collider()
		if body != null and body.is_in_group(&"story_route_obstacle") and absf(collision.get_normal().x) > 0.5:
			return true
	return false
