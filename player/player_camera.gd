extends Camera2D

# Камера с упреждением: смотрит вперёд по ходу бега, чтобы на большой скорости
# было видно, что впереди. Когда герой стоит, камера остаётся смотреть туда,
# куда он бежал последним, — так она не дёргается при каждой остановке.
# Двигаем position камеры (а не offset), чтобы границы уровня (limit_*) работали.
# Ставится на Camera2D — ребёнка героя.

## Насколько вперёд от героя смотрит камера, пикселей
@export var look_ahead: float = 160.0
## Как быстро камера переезжает на другую сторону при развороте, пикселей в секунду
@export var turn_speed: float = 230.0

# Куда смотрим: 1 — вправо, -1 — влево
var facing: float = 1.0

@onready var player: Player = get_parent()


## На старте уровня сразу смотрим вперёд, без проезда камеры
func _ready() -> void:
	position.x = facing * look_ahead


func _process(delta: float) -> void:
	# Во время отброса от врага герой летит назад — разворотом это не считаем
	if player.knockback_timer <= 0.0:
		if player.velocity.x > 0.0:
			facing = 1.0
		elif player.velocity.x < 0.0:
			facing = -1.0
	position.x = move_toward(position.x, facing * look_ahead, turn_speed * delta)
