class_name BonusPickup
extends Area2D

## Общий код подбираемых бонусов (птица, кофе): герой касается — получает бонус.
## После подбора бонус прячется и возвращается на место, когда герой теряет жизнь.
## Бонус пишет «extends BonusPickup», картинку кладёт в узел Body.

## Какой бонус даёт (имя бонуса в GameState)
@export var bonus_id: StringName = &""
## Звук подбора (файл assets/sounds/sfx/<имя>.wav, см. Sfx)
@export var pickup_sound: StringName = &""
## Действие обучающей подсказки, которое засчитывает подбор (пусто — никакое).
## У кофе — coffee; у птицы пусто: её подсказка засчитывается планированием
@export var hint_action: StringName = &""
## Сколько секунд действует бонус
@export var duration: float = 5.0
## For required jumps: let the player try again if they waited out the bonus.
@export var reappear_on_expiry: bool = false
## На сколько пикселей картинка парит вверх-вниз
@export var bob_height: float = 4.0
## Скорость парения (чем больше, тем чаще)
@export var bob_speed: float = 3.0

# Бонус уже подобрали, и он спрятан
var collected: bool = false
# Своё время у каждого бонуса, чтобы они двигались не синхронно
var time: float = 0.0

@onready var body: Node2D = $Body


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	GameState.life_lost.connect(_on_life_lost)
	time = randf() * TAU


## Парение картинки (коллизия стоит на месте)
func _process(delta: float) -> void:
	time += delta
	body.position.y = sin(time * bob_speed) * bob_height
	if reappear_on_expiry and collected and not GameState.has_bonus(bonus_id):
		_set_collected(false)
		for overlapping: Node2D in get_overlapping_bodies():
			if overlapping is Player:
				_on_body_entered(overlapping)
				break


func _on_body_entered(body_in: Node2D) -> void:
	if collected:
		# Required flight starts can be retried by returning to the original pickup.
		if reappear_on_expiry and body_in is Player:
			GameState.add_bonus(bonus_id, duration)
		return
	if body_in is Player:
		GameState.add_bonus(bonus_id, duration)
		if pickup_sound != &"":
			Sfx.play(pickup_sound)
		if hint_action != &"":
			Progress.mark_done(hint_action)
		_set_collected(true)


## Герой потерял жизнь — бонус снова на месте
func _on_life_lost() -> void:
	restore()


func restore() -> void:
	_set_collected(false)


## Спрятать или показать бонус. Удалять нельзя: он ещё вернётся.
## Коллизию не выключаем: повторный подбор и так не пройдёт из-за collected
func _set_collected(value: bool) -> void:
	collected = value
	visible = not value
