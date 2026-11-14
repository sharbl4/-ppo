extends Area2D

## Жетон омского метро: герой касается — получает жетон, жетон исчезает

signal picked_up

const SCORE_POPUP: PackedScene = preload("res://objects/effects/score_popup.tscn")

## Наклон качается в 0.7 раза реже парения — чтобы не совпадал с ним
const SWAY_FREQUENCY: float = 0.7

## Сколько жетонов даёт (не очков: жетоны — отдельная валюта)
@export var value: int = 1
## На сколько пикселей жетон парит вверх-вниз
@export var bob_height: float = 5.0
## Скорость парения (чем больше, тем чаще)
@export var bob_speed: float = 3.5
## Наибольший наклон монетки, в градусах
@export var sway_angle: float = 10.0

# Чтобы жетон не засчитался дважды
var collected: bool = false
# Своё время у каждого жетона, чтобы они двигались не синхронно
var time: float = 0.0

@onready var _coin: Node2D = $Coin


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Случайная точка цикла (TAU — полный круг)
	time = randf() * TAU


## Парение и покачивание картинки (коллизия стоит на месте)
func _process(delta: float) -> void:
	time += delta
	_coin.position.y = sin(time * bob_speed) * bob_height
	_coin.rotation = sin(time * bob_speed * SWAY_FREQUENCY) * deg_to_rad(sway_angle)


func _on_body_entered(body: Node2D) -> void:
	if collected:
		return
	if body is Player:
		collected = true
		GameState.add_tokens(value)
		Sfx.play(&"token")
		Progress.mark_done(&"token")
		_show_tokens()
		picked_up.emit()
		queue_free()


## Жетоны всплывают над местом сбора, пока сам жетон исчезает
func _show_tokens() -> void:
	var popup: Node2D = SCORE_POPUP.instantiate()
	popup.set(&"text", "+%d" % value)
	popup.set(&"color", UiTokens.GOLD)
	get_parent().add_child(popup)
	popup.global_position = global_position + Vector2(0.0, -16.0)
