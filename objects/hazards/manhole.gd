extends Node2D

## Открытый люк со Степанычем. Дыру шириной 3–4 тайла рисуешь в Ground сам,
## люк ставишь точкой в левый верхний угол дыры (на уровень дороги).
## Степаныч то высовывается — тогда люк закрыт и по нему можно бежать,
## то прячется — тогда это яма (падение ловит fall_limit_y, как в любом провале).
## Перед тем как спрятаться, он трясётся warn_time секунд. Сам Степаныч безвредный.

const TILE: float = 16.0
## Дрожь Степаныча перед тем как спрятаться: по вертикали — с другой частотой
## и вполовину слабее, руки машут выше
const SHAKE_Y_FREQUENCY: float = 1.3
const SHAKE_Y_AMOUNT: float = 0.5
const SHAKE_HAND_WAVE: float = 1.5

## Ширина дыры в тайлах (такую же дыру нарисуй в Ground).
## Меньше 3 тайлов бегущий герой может проскочить, не провалившись
@export_range(3, 4) var width_tiles: int = 4
## Сколько секунд Степаныч высунут (люк закрыт)
@export var up_time: float = 1.6
## Сколько секунд он прячется (яма)
@export var down_time: float = 1.0
## За сколько секунд до того, как спрятаться, он трясётся (входит в up_time)
@export var warn_time: float = 0.5
## Сдвиг цикла в секундах, чтобы соседние люки не работали одновременно
@export var phase_offset: float = 0.0
## Глубина тёмной шахты под люком (по толщине земли)
@export var shaft_depth: float = 48.0
## Как сильно трясётся Степаныч в начале дрожи, пикселей
@export var shake_amount: float = 1.0

@export_group("Анимация")
## К концу дрожи она во столько раз сильнее
@export var shake_growth: float = 2.5
## Скорость дрожи
@export var shake_speed: float = 50.0
## На сколько пикселей Степаныч перебирает руками по краю люка
@export var hand_wave_height: float = 1.5
## Скорость перебирания руками
@export var hand_speed: float = 5.0
## На сколько пикселей голова поворачивается в стороны («оглядывается»)
@export var head_look_distance: float = 1.0
## Скорость оглядывания
@export var head_speed: float = 1.7
## За сколько секунд Степаныч ныряет в люк или высовывается
@export var pop_time: float = 0.12
## На сколько пикселей он уходит вниз, когда ныряет
@export var hide_depth: float = 20.0

# Время внутри цикла: от 0 до up_time — высунут, дальше — спрятался
var time: float = 0.0
# Люк сейчас закрыт (по нему можно бежать)
var closed: bool = false
var width: float = TILE

# 0 — Степаныч высунут, 1 — нырнул целиком (только картинка, крышка закрывается сразу)
var _hide_amount: float = 0.0
# Время для рук и головы
var _anim_time: float = 0.0

@onready var _shaft: Polygon2D = $Shaft
@onready var _lid_shape: CollisionShape2D = $Lid/CollisionShape2D
@onready var _detector: Area2D = $Detector
@onready var _detector_shape: CollisionShape2D = $Detector/CollisionShape2D
@onready var stepanych: Node2D = $Stepanych
@onready var _left_hand: Node2D = $Stepanych/LeftHand
@onready var _right_hand: Node2D = $Stepanych/RightHand
@onready var pose: Pose = $Stepanych/Pose
@onready var head: Node2D = $Stepanych/Pose/Placeholder/Head


func _ready() -> void:
	width = width_tiles * TILE
	# Крышка и датчик — ровно дыра. Форма у каждого люка своя (local to scene)
	_lid_shape.shape.size = Vector2(width, TILE)
	_lid_shape.position = Vector2(width / 2.0, TILE / 2.0)
	_detector_shape.position = _lid_shape.position
	_shaft.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(width, 0), Vector2(width, shaft_depth), Vector2(0, shaft_depth)])
	# Степаныч посередине, руками держится за края
	stepanych.position.x = width / 2.0
	_left_hand.position.x = -width / 2.0
	_right_hand.position.x = width / 2.0
	time = phase_offset
	_set_closed(_time_says_closed())
	_hide_amount = 0.0 if closed else 1.0


## Степаныч живой: перебирает руками, оглядывается, перед уходом трясётся
## всё сильнее, ныряет в люк и выныривает. Это только картинка
func _process(delta: float) -> void:
	_anim_time += delta
	_hide_amount = move_toward(_hide_amount, 0.0 if closed else 1.0, delta / pop_time)
	stepanych.visible = _hide_amount < 1.0
	stepanych.position = Vector2(width / 2.0, _hide_amount * hide_depth)

	# Руки по очереди приподнимаются, голова поворачивается то влево, то вправо
	var hand_wave: float = hand_wave_height
	var shaking: bool = closed and time > up_time - warn_time
	if shaking:
		# Скоро спрячется — трясётся, к концу дрожи сильнее
		var progress: float = clampf((time - (up_time - warn_time)) / warn_time, 0.0, 1.0)
		var amount: float = shake_amount * lerpf(1.0, shake_growth, progress)
		stepanych.position.x += sin(_anim_time * shake_speed) * amount
		stepanych.position.y += cos(_anim_time * shake_speed * SHAKE_Y_FREQUENCY) * amount * SHAKE_Y_AMOUNT
		hand_wave *= SHAKE_HAND_WAVE
		pose.play(&"shake")
	elif closed:
		pose.play(&"out")
	else:
		pose.play(&"hide")
	_left_hand.position.y = -absf(sin(_anim_time * hand_speed)) * hand_wave
	_right_hand.position.y = -absf(cos(_anim_time * hand_speed)) * hand_wave
	head.position.x = sin(_anim_time * head_speed) * head_look_distance


func _physics_process(delta: float) -> void:
	time = fmod(time + delta, up_time + down_time)
	var want_closed: bool = _time_says_closed()
	if want_closed and not closed:
		# Пока герой внутри дыры, не закрываем: иначе крышка его вытолкнет или зажмёт
		if not player_inside():
			_set_closed(true)
			# Вылез — «Хм!». Только если люк на экране, иначе дальние люки шумят
			if _is_on_screen():
				Sfx.play(&"stepanych")
	elif not want_closed and closed:
		_set_closed(false)


## Герой касается дыры (там, где встанет крышка)
func player_inside() -> bool:
	for body: Node2D in _detector.get_overlapping_bodies():
		if body is Player:
			return true
	return false


## Люк виден на экране (с камерой)
func _is_on_screen() -> bool:
	var screen: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	return screen.intersects(Rect2(global_position, Vector2(width, TILE * 2.0)))


## По времени цикла люк должен быть закрыт
func _time_says_closed() -> bool:
	return fmod(time, up_time + down_time) < up_time


## Закрыть или открыть люк: коллизия крышки и Степаныч
func _set_closed(value: bool) -> void:
	closed = value
	_lid_shape.disabled = not value
