@tool
extends Parallax2D

## Слой фона (стоит в шаблоне уровня: Background/Far и Background/Near).
## Пока картинки нет, виден силуэт-заглушка. Чтобы поставить картинку,
## выбери слой на уровне и перетащи PNG в поле texture в Инспекторе.
## Картинка повторяется по горизонтали, поэтому её края должны совпадать.
## Точка слоя — scroll_offset.y (по умолчанию 336: на тайл ниже дороги y 320).
## Нижние UNDER_GROUND пикселей картинки уходят ниже этой точки — их видно только в провалах.

## Ширина заглушки — через столько пикселей она повторяется
const PLACEHOLDER_WIDTH: float = 640.0
## Сколько пикселей картинки уходит ниже точки слоя (фундаменты, видны в провалах)
const UNDER_GROUND: float = 64.0

## Картинка слоя. Пусто — видна заглушка
@export var texture: Texture2D:
	set(value):
		texture = value
		_update_picture()


func _ready() -> void:
	_update_picture()


## Показать картинку (или заглушку) и повторять её по её ширине
func _update_picture() -> void:
	if not is_node_ready():
		return
	var picture: Sprite2D = $Picture
	picture.texture = texture
	picture.visible = texture != null
	$Placeholder.visible = texture == null
	if texture != null:
		# Низ картинки — на UNDER_GROUND ниже точки слоя
		picture.position = Vector2(0, UNDER_GROUND - texture.get_height())
		repeat_size.x = texture.get_width()
	else:
		repeat_size.x = PLACEHOLDER_WIDTH
