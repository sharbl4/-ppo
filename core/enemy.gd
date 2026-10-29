class_name Enemy
extends Area2D

## Общий код всех врагов: урон при касании, смерть от прыжка сверху и падение.
## Враг пишет «extends Enemy» и описывает своё движение в move(delta).
## Другое поведение при прыжке сверху — переписать _handle_stomp, другую картинку гибели —
## start_death_animation и fall (так сделан самокат: ломается пополам).

const SCORE_POPUP: PackedScene = preload("res://objects/effects/score_popup.tscn")

## Сколько очков за прыжок на врага
@export var stomp_score: int = 3
## Звук гибели (имя файла в assets/sounds/sfx)
@export var death_sound: StringName = &"stomp"
## Гравитация при падении после смерти
@export var death_gravity: float = 980.0
## Начальная скорость падения (минус y — сначала чуть подлетает)
@export var death_velocity: Vector2 = Vector2(0.0, -120.0)
## Когда враг упал на столько пикселей — он точно за экраном, удаляем
@export var death_fall_distance: float = 400.0
## Скорость вращения звёздочек над головой
@export var stars_speed: float = 6.0

# Враг побеждён и падает
var dead: bool = false
# Звёздочки над головой (создаются при смерти)
var stars: Node2D

# Высота врага в начале кадра — для проверки прыжка сверху
var _last_y: float = 0.0
# Если враг двигается твином — сохрани его сюда, при смерти он остановится
var _move_tween: Tween
# Скорость падения и точка смерти
var _fall_velocity: Vector2
var _death_y: float = 0.0


func _physics_process(delta: float) -> void:
	# Микро-пауза после топота: замираем вместе с героем
	if HitStop.active():
		return
	if dead:
		fall(delta)
		return
	_last_y = global_position.y
	move(delta)
	_check_player_touch()


## Своё движение врага. Переписывается в голубе, вороне, сороке
func move(_delta: float) -> void:
	pass


## Картинка гибели: переворачиваемся вверх ногами (scale.x не трогаем — это направление)
func start_death_animation() -> void:
	$Body.scale.y = -1.0
	_fall_velocity = Vector2(death_velocity.x * randf_range(-1.0, 1.0), death_velocity.y)


## Падение после смерти. Упал достаточно низко — удаляемся
func fall(delta: float) -> void:
	stars.rotation += stars_speed * delta
	_fall_velocity.y += death_gravity * delta
	position += _fall_velocity * delta
	if global_position.y > _death_y + death_fall_distance:
		queue_free()


## Проверяем каждый кадр, чтобы урон прошёл и после неуязвимости
func _check_player_touch() -> void:
	for other: Node2D in get_overlapping_bodies():
		if other is Player:
			_touch_player(other)


## Касание героя: сверху — _handle_stomp, иначе — _handle_side_touch
func _touch_player(player: Player) -> void:
	if dead:
		return
	if _is_stomped_by(player):
		_handle_stomp(player)
	else:
		_handle_side_touch(player)


## Герой прыгнул сверху: враг погибает
func _handle_stomp(player: Player) -> void:
	_die(player)


## Герой коснулся сбоку или снизу: урон
func _handle_side_touch(player: Player) -> void:
	player.hit_by_enemy(global_position.x)


## Герой падает сверху: кадр назад его середина была выше середины врага.
## Касание замечается с опозданием в кадр-два, поэтому сравниваем середины,
## а не низ героя: так хватает запаса и для быстрой пикирующей сороки
func _is_stomped_by(player: Player) -> bool:
	if player.velocity.y <= 0.0:
		return false
	var delta: float = get_physics_process_delta_time()
	var previous_y: float = player.global_position.y - player.velocity.y * delta
	return previous_y < _last_y


## Враг побеждён: очки, отскок героя, звёздочки и картинка гибели
func _die(player: Player) -> void:
	dead = true
	# Больше не задевает героя
	$CollisionShape2D.set_deferred("disabled", true)
	set_deferred("monitoring", false)
	# Останавливаем всё, что могло двигать врага
	if _move_tween != null:
		_move_tween.kill()
	for child: Node in get_children():
		if child is Timer:
			child.stop()

	GameState.add_score(stomp_score)
	Sfx.play(death_sound)
	Progress.mark_done(&"stomp")
	player.bounce()
	HitStop.start()
	_pop()
	_show_score()

	_death_y = global_position.y
	stars = _make_stars()
	add_child(stars)
	start_death_animation()


## Короткий «поп» при гибели: враг пружинит от HIT_POP_SCALE к обычному размеру.
## С «Меньше анимаций» — без движения, сразу обычный размер
func _pop() -> void:
	if UiMotion.reduced():
		return
	scale = Vector2.ONE * UiTokens.HIT_POP_SCALE
	var tween: Tween = create_tween()
	UiMotion.spring_property(tween, self, ^"scale", Vector2.ONE)


## Очки за врага всплывают над ним и остаются на месте, пока враг падает
func _show_score() -> void:
	var popup: Node2D = SCORE_POPUP.instantiate()
	popup.set(&"text", "+%d" % stomp_score)
	popup.set(&"color", UiTokens.WHITE)
	get_parent().add_child(popup)
	popup.global_position = global_position + Vector2(0.0, -20.0)


## Три жёлтые звёздочки по кругу над головой
func _make_stars() -> Node2D:
	var ring: Node2D = Node2D.new()
	ring.position = Vector2(0.0, -14.0)
	# Сплющиваем круг, чтобы звёзды кружились «нимбом»
	ring.scale = Vector2(1.0, 0.4)
	for i in 3:
		var star: Polygon2D = Polygon2D.new()
		star.color = Color(1.0, 0.9, 0.2, 1.0)
		star.polygon = PackedVector2Array([
			Vector2(0, -3), Vector2(1, -1), Vector2(3, 0), Vector2(1, 1),
			Vector2(0, 3), Vector2(-1, 1), Vector2(-3, 0), Vector2(-1, -1)])
		star.position = Vector2.RIGHT.rotated(TAU * i / 3.0) * 9.0
		ring.add_child(star)
	return ring
