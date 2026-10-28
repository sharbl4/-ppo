class_name Pose
extends Node2D

# Картинка персонажа: на неё действуют процедурные анимации (покачивание,
# сжатие, наклон), а физика и хитбоксы их не замечают.
# Точка узла — у ног (внизу по центру): сжимаемся и наклоняемся вокруг неё.
# Внутри два варианта картинки:
#   Sprite      — AnimatedSprite2D с кадрами Антона (смотрят вправо);
#   Placeholder — заглушка из простых фигур.
# Есть кадры хотя бы в одной анимации — показываем Sprite, иначе заглушку.
# Персонаж каждый кадр задаёт bob и tilt и вызывает play(), squash() и kick().

## Как быстро сжатие и толчок возвращаются к норме (больше — быстрее)
@export var recover_speed: float = 12.0

# Подпрыгивание вверх, пикселей (задаёт персонаж каждый кадр)
var bob: float = 0.0
# Наклон, радиан; плюс — вперёд по ходу (задаёт персонаж каждый кадр)
var tilt: float = 0.0
# Постоянная растяжка (например, поза при планировании)
var stretch: Vector2 = Vector2.ONE
# Сжатие от прыжка или приземления — само возвращается к 1
var squash_scale: Vector2 = Vector2.ONE
# Толчок-наклон (самокат на развороте) — сам возвращается к 0
var kick_angle: float = 0.0
# Где узел стоит в сцене: от этого места считаем bob
var base_position: Vector2

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var placeholder: Node2D = $Placeholder


func _ready() -> void:
	base_position = position
	var has_frames: bool = false
	if sprite.sprite_frames != null:
		for anim: String in sprite.sprite_frames.get_animation_names():
			if sprite.sprite_frames.get_frame_count(anim) > 0:
				has_frames = true
	sprite.visible = has_frames
	placeholder.visible = not has_frames
	if has_frames:
		sprite.play()


func _process(delta: float) -> void:
	# Сжатие и толчок плавно возвращаются к норме
	var weight: float = 1.0 - exp(-recover_speed * delta)
	squash_scale = squash_scale.lerp(Vector2.ONE, weight)
	kick_angle = lerpf(kick_angle, 0.0, weight)
	position = base_position + Vector2(0.0, -bob)
	rotation = tilt + kick_angle
	scale = stretch * squash_scale


## Есть кадры Антона (иначе видна заглушка)
func uses_sprite() -> bool:
	return sprite.visible


## Включить анимацию кадров, если она есть. speed — во сколько раз быстрее
func play(anim: StringName, speed: float = 1.0) -> void:
	if not sprite.visible or not sprite.sprite_frames.has_animation(anim):
		return
	if sprite.sprite_frames.get_frame_count(anim) == 0:
		return
	sprite.speed_scale = speed
	if sprite.animation != anim:
		sprite.play(anim)


## Сжаться или растянуться (x, y) и плавно вернуться к норме
func squash(amount: Vector2) -> void:
	squash_scale = amount


## Резко наклониться на angle радиан и плавно выпрямиться
func kick(angle: float) -> void:
	kick_angle = angle


## Сбросить всё сразу (например, после возврата к чекпоинту)
func reset() -> void:
	bob = 0.0
	tilt = 0.0
	stretch = Vector2.ONE
	squash_scale = Vector2.ONE
	kick_angle = 0.0
