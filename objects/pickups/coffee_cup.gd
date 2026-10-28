extends BonusPickup

## Бонус «Кофе»: герой бегает быстрее (см. player.gd).
## Подбор, исчезновение и возврат — в BonusPickup, здесь только пар.

## Скорость, с которой качается пар
@export var steam_speed: float = 4.0

@onready var steam: Node2D = $Body/Steam


func _process(delta: float) -> void:
	super(delta)
	# Пар покачивается и «дышит» прозрачностью
	steam.position.x = sin(time * steam_speed) * 1.5
	steam.modulate.a = 0.6 + sin(time * steam_speed * 0.5) * 0.3
