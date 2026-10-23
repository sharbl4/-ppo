class_name Enemy
extends Area2D

# Общий код всех врагов: урон герою при касании.
# Враг пишет «extends Enemy» и в конце _physics_process вызывает check_player_touch().


## Проверяем каждый кадр, чтобы урон прошёл и после неуязвимости
func check_player_touch() -> void:
	for other in get_overlapping_bodies():
		if other is Player:
			touch_player(other)


## Что делать при касании героя. По умолчанию — урон.
## Враг может переписать эту функцию (как голубь для прыжка сверху)
func touch_player(player: Player) -> void:
	player.hit_by_enemy(global_position.x)
