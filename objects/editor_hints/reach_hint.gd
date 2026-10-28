@tool
extends EditorHint

## Кофе: докуда герой добежит, пока бонус действует (правило уровней:
## провалы для бонусов не ставить ближе этого расстояния)

## Сколько секунд считать (правило уровней — ~6 с)
@export var reach_time: float = 6.0


## Рисует в редакторе, докуда герой добежит с кофе
func draw_hint() -> void:
	var length: float = _coffee_run_speed() * reach_time
	draw_dashed(Vector2.ZERO, Vector2(length, 0))
	draw_line(Vector2(length, -8), Vector2(length, 8), color, 1.0)


## Скорость бега с кофе — из параметров героя (player.gd), чтобы не править вручную
func _coffee_run_speed() -> float:
	var player_script: Script = load("res://characters/player/player.gd")
	var speed: float = player_script.get_property_default_value("speed")
	var multiplier: float = player_script.get_property_default_value("coffee_speed_multiplier")
	return speed * multiplier
