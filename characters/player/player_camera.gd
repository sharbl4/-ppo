extends Camera2D

## Камера героя. Два режима (поле mode):
## - locked (по умолчанию): по горизонтали строго на герое — он всегда в центре,
##   картинку не бросает при развороте. По вертикали камера не прыгает вместе с героем:
##   плавно подтягивается, когда он встал на землю на новой высоте, а при падении
##   вниз (в провал, с уступа) догоняет быстро.
## - look_ahead: смотрит вперёд по ходу бега, чтобы на большой скорости было видно,
##   что впереди. Когда герой стоит, камера смотрит туда, куда он бежал последним.
##   С бонусом (кофе) смотрит дальше и догоняет быстрее.
## Сглаживание своё (встроенное выключено). Обновляется в физическом шаге — вместе
## с героем, без дрожи. Границы уровня (limit_*) работают как обычно: их задаёт level.gd.
## Ставится на Camera2D — ребёнка героя.

## locked — герой всегда в центре по x; look_ahead — камера смотрит вперёд по ходу бега
@export_enum("locked", "look_ahead") var mode: String = "locked"
## Герой перенёсся дальше этого (возврат к чекпоинту) — камера сразу встаёт на место
@export var snap_distance: float = 640.0

@export_group("Вертикаль (locked)")
## Плавность подъезда к новой высоте земли: больше — резче
@export var vertical_smoothing: float = 4.0
## Плавность догона вниз: герой упал ниже земли, с которой ушёл, или спустился
@export var fall_smoothing: float = 12.0
## Герой не ниже этой доли высоты экрана от центра
@export_range(0.1, 0.5) var bottom_zone: float = 0.25
## Герой не выше этой доли высоты экрана от центра (высокий отскок, планирование)
@export_range(0.1, 0.5) var top_zone: float = 0.35

@export_group("Упреждение (look_ahead)")
## Насколько вперёд от героя смотрит камера при обычном беге, пикселей.
## С кофе — больше во столько же раз, во сколько быстрее бег
@export var look_ahead: float = 160.0
## Больше этого упреждение не бывает, пикселей. Не больше safe_zone × 640:
## иначе на развороте с кофе герой сразу упирается в безопасную зону
@export var max_look_ahead: float = 192.0
## Наименьшая скорость переезда упреждения на другую сторону при развороте, пикселей в секунду
@export var turn_speed: float = 230.0
## При развороте упреждение едет не медленнее скорости бега × это число
@export var turn_speed_factor: float = 2.0
## Плавность догона: больше — камера резче. При беге быстрее обычного растёт вместе со скоростью
@export var smoothing_speed: float = 5.0
## Герой не дальше этой доли ширины экрана от центра в сторону бега
@export_range(0.1, 0.5) var safe_zone: float = 0.3

# Куда смотрим: 1 — вправо, -1 — влево (look_ahead)
var facing: float = 1.0
# Куда смотрит камера (центр экрана), глобальные координаты
var center: Vector2 = Vector2.ZERO

# Текущее упреждение (со знаком), пикселей от героя (look_ahead)
var _ahead: float = 0.0
# Высота героя, когда он последний раз стоял на земле (locked)
var _ground_y: float = 0.0
# Первый кадр — ставим камеру сразу на место, без проезда
var _started: bool = false
# Тряска при уроне: текущая доля силы (1 → 0) и сила, px
var _shake: float = 0.0
var _shake_power: float = 0.0
var _shake_tween: Tween
var _world_bounds: Rect2i

@onready var player: Player = get_parent()


func _ready() -> void:
	position_smoothing_enabled = false
	process_callback = CAMERA2D_PROCESS_PHYSICS
	get_viewport().size_changed.connect(_update_world_limits)


## Expand a short axis symmetrically so Camera2D never follows the player past
## a fixed room on a wider or taller screen. Story art covers the extra space.
func frame_world(bounds: Rect2i) -> void:
	_world_bounds = bounds
	_update_world_limits()


func _update_world_limits() -> void:
	if not _world_bounds.has_area():
		return
	var visible_size: Vector2 = get_viewport_rect().size / zoom
	var extra: Vector2 = ((visible_size - Vector2(_world_bounds.size)) * 0.5).max(Vector2.ZERO)
	var padding: Vector2i = Vector2i(extra.ceil())
	limit_left = _world_bounds.position.x - padding.x
	limit_top = _world_bounds.position.y - padding.y
	limit_right = _world_bounds.end.x + padding.x
	limit_bottom = _world_bounds.end.y + padding.y
	center = _clamp_to_limits(center)
	global_position = center
	force_update_scroll()


# Камера — ребёнок героя, поэтому этот код идёт после того, как герой сдвинулся в этом шаге
func _physics_process(delta: float) -> void:
	if mode == "look_ahead":
		_follow_look_ahead(delta)
	else:
		_follow_locked(delta)
	global_position = _clamp_to_limits(center + _shake_offset())


## Переставить камеру сразу после переноса героя между улицей и переходом.
func snap_to_player() -> void:
	_started = false
	_physics_process(0.0)
	force_update_scroll()


## Тряхнуть камеру: сила в px, затухание за duration секунд.
## С «Меньше анимаций» не трясём совсем — это движение, а не проявление
func shake(strength: float, duration: float = UiTokens.SHAKE_TIME) -> void:
	if UiMotion.reduced():
		return
	_shake_power = maxf(_shake_power * _shake, strength)
	_shake = 1.0
	_shake_tween = UiMotion.restart(self, _shake_tween)
	_shake_tween.tween_method(_set_shake, 1.0, 0.0, duration) \
			.set_trans(UiTokens.TRANS).set_ease(UiTokens.EASE_APPEAR)


func _set_shake(value: float) -> void:
	_shake = value


## Случайное смещение на кадр. Центр камеры (center) при этом не меняется,
## поэтому тряска не накапливается и не спорит со сглаживанием
func _shake_offset() -> Vector2:
	if _shake <= 0.0:
		return Vector2.ZERO
	var amount: float = _shake_power * _shake
	return Vector2(randf_range(-amount, amount), randf_range(-amount, amount))


## Герой в центре по x, по y — к земле, на которой он стоял последней
func _follow_locked(delta: float) -> void:
	var hero: Vector2 = player.global_position
	if player.is_on_floor():
		_ground_y = hero.y
	if not _started or center.distance_to(hero) > snap_distance:
		_started = true
		_ground_y = hero.y
		center = hero
	else:
		# В прыжке (выше земли) камера стоит; упал ниже — догоняем героя
		var target_y: float = maxf(_ground_y, hero.y)
		# Вниз — быстро, чтобы герой не ушёл за нижний край; вверх — плавно
		var speed_y: float = fall_smoothing if target_y > center.y else vertical_smoothing
		center.y += (target_y - center.y) * minf(speed_y * delta, 1.0)
	center.x = hero.x

	# Жёстко: герой не уходит за верхний и нижний край
	var height: float = get_viewport_rect().size.y / zoom.y
	center.y = clampf(center.y, hero.y - height * bottom_zone, hero.y + height * top_zone)
	# У края уровня граница важнее: дальше края камера не едет
	center = _clamp_to_limits(center)


## Камера смотрит вперёд по ходу бега, герой не выходит из безопасной зоны
func _follow_look_ahead(delta: float) -> void:
	# Во время отброса от врага герой летит назад — разворотом это не считаем
	if player.knockback_timer <= 0.0:
		if player.velocity.x > 0.0:
			facing = 1.0
		elif player.velocity.x < 0.0:
			facing = -1.0

	# Упреждение растёт со скоростью бега (с кофе — дальше)
	var run_speed: float = player.get_run_speed()
	var target_ahead: float = facing * minf(look_ahead * run_speed / player.speed, max_look_ahead)
	var shift_speed: float = maxf(turn_speed, run_speed * turn_speed_factor)
	_ahead = move_toward(_ahead, target_ahead, shift_speed * delta)

	var target: Vector2 = _clamp_to_limits(player.global_position + Vector2(_ahead, 0.0))
	if not _started or center.distance_to(target) > snap_distance:
		_started = true
		_ahead = target_ahead
		center = _clamp_to_limits(player.global_position + Vector2(_ahead, 0.0))
	else:
		# Догоняем цель; чем быстрее бежит герой, тем быстрее догоняем
		var hero_speed: float = absf(player.velocity.x)
		var speed_x: float = smoothing_speed * maxf(1.0, hero_speed / player.speed)
		center.x += (target.x - center.x) * minf(speed_x * delta, 1.0)
		center.y += (target.y - center.y) * minf(smoothing_speed * delta, 1.0)

	# Безопасная зона: в сторону бега герой не дальше safe_zone ширины экрана от центра
	var zone: float = get_viewport_rect().size.x / zoom.x * safe_zone
	if facing > 0.0:
		center.x = maxf(center.x, player.global_position.x - zone)
	else:
		center.x = minf(center.x, player.global_position.x + zone)
	# У самого края уровня граница важнее зоны: дальше края камера не едет
	center = _clamp_to_limits(center)


## Центр экрана не ближе половины экрана к границам уровня — как и сама Camera2D.
## Иначе у края уровня камера «копила» бы сдвиг и потом отъезжала с опозданием
func _clamp_to_limits(point: Vector2) -> Vector2:
	var half: Vector2 = get_viewport_rect().size / zoom / 2.0
	if limit_right - limit_left >= half.x * 2.0:
		point.x = clampf(point.x, limit_left + half.x, limit_right - half.x)
	if limit_bottom - limit_top >= half.y * 2.0:
		point.y = clampf(point.y, limit_top + half.y, limit_bottom - half.y)
	return point
