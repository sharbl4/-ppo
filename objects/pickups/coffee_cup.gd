extends BonusPickup

## Бонус «Кофе»: герой бегает быстрее (см. player.gd).
## Подбор, исчезновение и возврат — в BonusPickup, здесь только пар.

## «Дыхание» пара: прозрачность STEAM_ALPHA ± STEAM_ALPHA_SWING, вдвое реже качания
const STEAM_ALPHA: float = 0.6
const STEAM_ALPHA_SWING: float = 0.3
const STEAM_BREATH_FREQUENCY: float = 0.5

## Скорость, с которой качается пар
@export var steam_speed: float = 4.0
## На сколько пикселей пар качается вбок
@export var steam_sway: float = 1.5

@onready var steam: Node2D = $Body/Steam


func _process(delta: float) -> void:
	super(delta)
	# Пар покачивается и «дышит» прозрачностью
	steam.position.x = sin(time * steam_speed) * steam_sway
	steam.modulate.a = STEAM_ALPHA + sin(time * steam_speed * STEAM_BREATH_FREQUENCY) * STEAM_ALPHA_SWING
