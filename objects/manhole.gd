extends Node2D

# Открытый люк со Степанычем. Дыру шириной 3–4 тайла рисуешь в Ground сам,
# люк ставишь точкой в левый верхний угол дыры (на уровень дороги).
# Степаныч то высовывается — тогда люк закрыт и по нему можно бежать,
# то прячется — тогда это яма (падение ловит fall_limit_y, как в любом провале).
# Перед тем как спрятаться, он трясётся warn_time секунд. Сам Степаныч безвредный.

const TILE: float = 16.0

## Ширина дыры в тайлах (такую же дыру нарисуй в Ground).
## Меньше 3 тайлов бегущий герой может проскочить, не провалившись
@export_range(3, 4) var width_tiles: int = 4
## Сколько секунд Степаныч высунут (люк закрыт)
@export var up_time: float = 2.0
## Сколько секунд он прячется (яма)
@export var down_time: float = 1.5
## За сколько секунд до того, как спрятаться, он трясётся (входит в up_time)
@export var warn_time: float = 0.5
## Сдвиг цикла в секундах, чтобы соседние люки не работали одновременно
@export var phase_offset: float = 0.0
## Глубина тёмной шахты под люком (по толщине земли)
@export var shaft_depth: float = 48.0
## Как сильно трясётся Степаныч, пикселей
@export var shake_amount: float = 1.0

# Время внутри цикла: от 0 до up_time — высунут, дальше — спрятался
var time: float = 0.0
# Люк сейчас закрыт (по нему можно бежать)
var closed: bool = false
var width: float = TILE

@onready var shaft: Polygon2D = $Shaft
@onready var lid_shape: CollisionShape2D = $Lid/CollisionShape2D
@onready var detector: Area2D = $Detector
@onready var detector_shape: CollisionShape2D = $Detector/CollisionShape2D
@onready var stepanych: Node2D = $Stepanych
@onready var left_hand: Node2D = $Stepanych/LeftHand
@onready var right_hand: Node2D = $Stepanych/RightHand


func _ready() -> void:
	width = width_tiles * TILE
	# Крышка и датчик — ровно дыра. Форма у каждого люка своя (local to scene)
	lid_shape.shape.size = Vector2(width, TILE)
	lid_shape.position = Vector2(width / 2.0, TILE / 2.0)
	detector_shape.position = lid_shape.position
	shaft.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(width, 0), Vector2(width, shaft_depth), Vector2(0, shaft_depth)])
	# Степаныч посередине, руками держится за края
	stepanych.position.x = width / 2.0
	left_hand.position.x = -width / 2.0
	right_hand.position.x = width / 2.0
	time = phase_offset
	set_closed(time_says_closed())


func _physics_process(delta: float) -> void:
	time = fmod(time + delta, up_time + down_time)
	var want_closed: bool = time_says_closed()
	if want_closed and not closed:
		# Пока герой внутри дыры, не закрываем: иначе крышка его вытолкнет или зажмёт
		if not player_inside():
			set_closed(true)
	elif not want_closed and closed:
		set_closed(false)

	# Скоро спрячется — трясётся
	stepanych.position.x = width / 2.0
	if closed and time > up_time - warn_time:
		stepanych.position.x += sin(time * 60.0) * shake_amount


## По времени цикла люк должен быть закрыт
func time_says_closed() -> bool:
	return fmod(time, up_time + down_time) < up_time


## Герой касается дыры (там, где встанет крышка)
func player_inside() -> bool:
	for body in detector.get_overlapping_bodies():
		if body is Player:
			return true
	return false


## Закрыть или открыть люк: коллизия крышки и Степаныч
func set_closed(value: bool) -> void:
	closed = value
	lid_shape.disabled = not value
	stepanych.visible = value
