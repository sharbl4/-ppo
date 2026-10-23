@tool
extends EditorHint

# Кофе: докуда герой добежит, пока бонус действует (правило уровней:
# провалы для бонусов не ставить ближе этого расстояния)

## Скорость бега с кофе (120 × 1.5), пикселей в секунду
@export var run_speed: float = 180.0
## Сколько секунд считать (правило уровней — ~6 с)
@export var reach_time: float = 6.0


func draw_hint() -> void:
	var length: float = run_speed * reach_time
	draw_dashed(Vector2.ZERO, Vector2(length, 0))
	draw_line(Vector2(length, -8), Vector2(length, 8), color, 1.0)
