class_name Pose
extends Node2D

const LEFT_SUFFIX: String = "_left"

## Картинка персонажа: на неё действуют процедурные анимации (покачивание,
## сжатие, наклон), а физика и хитбоксы их не замечают.
## Точка узла — у ног (внизу по центру): сжимаемся и наклоняемся вокруг неё.
## Внутри два варианта картинки:
##   Sprite      — AnimatedSprite2D с кадрами Антона (смотрят вправо);
##   Placeholder — заглушка из простых фигур.
## Есть кадры хотя бы в одной анимации — показываем Sprite, иначе заглушку.
## Персонаж каждый кадр задаёт bob и tilt и вызывает play(), squash() и kick().

## Как быстро сжатие и толчок возвращаются к норме (больше — быстрее)
@export var recover_speed: float = 12.0

# Подпрыгивание вверх, пикселей (задаёт персонаж каждый кадр)
var bob: float = 0.0
# Наклон, радиан; плюс — вперёд по ходу (задаёт персонаж каждый кадр)
var tilt: float = 0.0
# Постоянная растяжка (например, поза при планировании)
var stretch: Vector2 = Vector2.ONE
# Где узел стоит в сцене: от этого места считаем bob
var base_position: Vector2
var base_scale: float = 1.0

# Сжатие от прыжка или приземления — само возвращается к 1
var _squash_scale: Vector2 = Vector2.ONE
# Толчок-наклон (самокат на развороте) — сам возвращается к 0
var _kick_angle: float = 0.0
var _directional_sheets: bool = false
var _facing_left: bool = false

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var placeholder: Node2D = $Placeholder


func _ready() -> void:
	base_position = position
	var has_frames: bool = false
	if _sprite.sprite_frames != null:
		for anim: String in _sprite.sprite_frames.get_animation_names():
			if _sprite.sprite_frames.get_frame_count(anim) > 0:
				has_frames = true
	_sprite.visible = has_frames
	placeholder.visible = not has_frames
	if has_frames:
		_sprite.play()


func _process(delta: float) -> void:
	# Сжатие и толчок плавно возвращаются к норме
	var weight: float = 1.0 - exp(-recover_speed * delta)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, weight)
	_kick_angle = lerpf(_kick_angle, 0.0, weight)
	position = base_position + Vector2(0.0, -bob)
	rotation = tilt + _kick_angle
	scale = stretch * _squash_scale * base_scale
	if _directional_sheets:
		_sync_direction()


## Включить анимацию кадров, если она есть. speed — во сколько раз быстрее
func play(anim: StringName, speed: float = 1.0) -> void:
	if _directional_sheets:
		_sync_direction()
		if _facing_left:
			anim = _directed_animation(anim, -1.0)
	if not _sprite.visible or not _sprite.sprite_frames.has_animation(anim):
		return
	if _sprite.sprite_frames.get_frame_count(anim) == 0:
		return
	_sprite.speed_scale = speed
	if _sprite.animation != anim:
		_sprite.play(anim)


func frame_texture(animation: StringName, facing: float = 1.0) -> Texture2D:
	var frames: SpriteFrames = _sprite.sprite_frames
	animation = _directed_animation(animation, facing)
	if frames == null or not frames.has_animation(animation) or frames.get_frame_count(animation) == 0:
		return null
	return frames.get_frame_texture(animation, 0)


func _directed_animation(animation: StringName, facing: float) -> StringName:
	if _directional_sheets and facing < 0.0:
		var left := StringName(String(animation) + LEFT_SUFFIX)
		if _sprite.sprite_frames.has_animation(left):
			return left
	return animation


func _sync_direction() -> void:
	var left := (get_parent() as Node2D).scale.x < 0.0
	if left == _facing_left:
		return
	_facing_left = left
	var base := StringName(String(_sprite.animation).trim_suffix(LEFT_SUFFIX))
	var directed := _directed_animation(base, -1.0 if left else 1.0)
	if directed == _sprite.animation:
		return
	var frame := _sprite.frame
	var progress := _sprite.frame_progress
	if _sprite.is_playing():
		_sprite.play(directed)
	else:
		_sprite.animation = directed
	_sprite.set_frame_and_progress(frame, progress)


## Взять кадры из другой папки (скин): у каждой анимации лист dir + имя + ".png"
## той же раскладки. Нет такого листа — анимация остаётся прежней
## Для направленных принтов второй ряд компенсирует отражение Body.
func use_sheets(dir: String, directional: bool = false) -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null:
		return
	frames = frames.duplicate()
	for anim: StringName in frames.get_animation_names():
		var path: String = dir + anim + ".png"
		if not ResourceLoader.exists(path):
			continue
		var sheet: Texture2D = load(path)
		var left := StringName(String(anim) + LEFT_SUFFIX)
		if directional:
			frames.add_animation(left)
			frames.set_animation_speed(left, frames.get_animation_speed(anim))
			frames.set_animation_loop(left, frames.get_animation_loop(anim))
		for i: int in frames.get_frame_count(anim):
			var texture: Texture2D = frames.get_frame_texture(anim, i)
			if texture is AtlasTexture:
				var frame: AtlasTexture = texture.duplicate()
				frame.atlas = sheet
				var duration := frames.get_frame_duration(anim, i)
				frames.set_frame(anim, i, frame, duration)
				if directional:
					var left_frame: AtlasTexture = frame.duplicate()
					left_frame.region.position.y += frame.region.size.y
					frames.add_frame(left, left_frame, duration)
	var playing: StringName = _sprite.animation
	var was_playing: bool = _sprite.is_playing()
	_sprite.sprite_frames = frames
	_directional_sheets = directional
	if was_playing:
		_sprite.play(playing)


## Сжаться или растянуться (x, y) и плавно вернуться к норме
func squash(amount: Vector2) -> void:
	_squash_scale = amount


## Резко наклониться на angle радиан и плавно выпрямиться
func kick(angle: float) -> void:
	_kick_angle = angle


## Сбросить всё сразу (например, после возврата к чекпоинту)
func reset() -> void:
	bob = 0.0
	tilt = 0.0
	stretch = Vector2.ONE
	_squash_scale = Vector2.ONE
	_kick_angle = 0.0
