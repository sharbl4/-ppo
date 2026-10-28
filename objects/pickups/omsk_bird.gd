extends BonusPickup

## Бонус «Омская птица»: даёт планирование (см. player.gd).
## Подбор, исчезновение и возврат — в BonusPickup, здесь только взмахи крыла.

## Скорость взмахов крыльями
@export var flap_speed: float = 6.0
## Размах взмаха крыла, градусов в каждую сторону
@export var wing_angle: float = 25.0

@onready var wing: Node2D = $Body/Wing


func _process(delta: float) -> void:
	super(delta)
	wing.rotation = sin(time * flap_speed) * deg_to_rad(wing_angle)
