extends Area2D

# Бонус «Омская птица»: герой касается — получает бонус (планирование).
# После подбора птица прячется и возвращается на место, когда герой теряет жизнь.

## Какой бонус даёт птица
@export var bonus_id: StringName = &"glide"
## Сколько секунд действует бонус
@export var duration: float = 6.0
## На сколько пикселей птица парит вверх-вниз
@export var bob_height: float = 4.0
## Скорость парения (чем больше, тем чаще)
@export var bob_speed: float = 2.0
## Скорость взмахов крыльями
@export var flap_speed: float = 6.0

# Птицу уже подобрали, и она спрятана
var collected: bool = false
# Своё время у каждой птицы, чтобы они двигались не синхронно
var time: float = 0.0

@onready var body: Node2D = $Body
@onready var wing: Node2D = $Body/Wing


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	GameState.life_lost.connect(_on_life_lost)
	time = randf() * TAU


## Парение и взмахи (коллизия стоит на месте)
func _process(delta: float) -> void:
	time += delta
	body.position.y = sin(time * bob_speed) * bob_height
	wing.rotation = sin(time * flap_speed) * deg_to_rad(25.0)


func _on_body_entered(body_in: Node2D) -> void:
	if collected:
		return
	if body_in is Player:
		GameState.add_bonus(bonus_id, duration)
		set_collected(true)


## Герой потерял жизнь — птица снова на месте
func _on_life_lost() -> void:
	set_collected(false)


## Спрятать или показать птицу. Удалять нельзя: она ещё вернётся.
## Коллизию не выключаем: повторный подбор и так не пройдёт из-за collected
func set_collected(value: bool) -> void:
	collected = value
	visible = not value
