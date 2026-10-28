class_name FloorSnap

## Помощник: поставить объект ногами на землю под ним.
## Нужен голубю, самокату и туристу — их можно ставить в уровне чуть выше земли.

## Сколько раз пускаем луч заново, пропуская героя на пути
const MAX_ATTEMPTS: int = 3


## Луч вниз на distance пикселей, низ объекта ставим на точку попадания.
## half_height — половина высоты формы (точка объекта — середина формы).
## Землёй считается только слой 1 (тайлы, транспорт, крышки люков), туристы — нет.
## Вызывать в физическом кадре, когда земля (и тайлы) уже есть в мире
static func snap(node: Node2D, half_height: float, distance: float) -> void:
	if distance <= 0.0:
		return
	var from: Vector2 = node.global_position
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		from, from + Vector2(0, distance + half_height), 1)
	var space: PhysicsDirectSpaceState2D = node.get_world_2d().direct_space_state
	# Героя пропускаем: он тоже твёрдое тело
	for attempt: int in MAX_ATTEMPTS:
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return
		if hit.collider is Player:
			query.exclude = [hit.rid]
			continue
		node.global_position.y = hit.position.y - half_height
		return
