extends Area2D

# Жетон омского метро: герой касается — получает очки, жетон исчезает

## Сколько очков даёт жетон
@export var value: int = 1
## На сколько пикселей жетон покачивается вверх-вниз
@export var bob_height: float = 3.0
## Время одного движения вверх или вниз, в секундах
@export var bob_time: float = 0.6

# Чтобы жетон не засчитался дважды
var collected: bool = false

@onready var coin: Node2D = $Coin


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_start_bobbing()


## Бесконечное покачивание картинки (коллизия стоит на месте)
func _start_bobbing() -> void:
	var tween: Tween = create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.tween_property(coin, "position:y", -bob_height, bob_time)
	tween.tween_property(coin, "position:y", 0.0, bob_time)


func _on_body_entered(body: Node2D) -> void:
	if collected:
		return
	if body is Player:
		collected = true
		GameState.add_score(value)
		queue_free()
