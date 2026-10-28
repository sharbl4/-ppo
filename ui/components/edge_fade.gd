class_name EdgeFade
extends Control

## Мягкие края: дети видны только внутри узла и к левому и правому краю плавно тают
## (на CAROUSEL_EDGE_FADE), а не обрезаются резко. Узел рисует маску — белую полосу
## с прозрачными краями, а дети видны только по ней (clip_children), поэтому свой рисунок
## у EdgeFade и наследников — только маска. Край можно выключить: например, у ленты
## без прокрутки в эту сторону (fade_left, fade_right).

## Таять к левому краю
@export var fade_left: bool = true:
	set(value):
		fade_left = value
		_update_mask()
## Таять к правому краю
@export var fade_right: bool = true:
	set(value):
		fade_right = value
		_update_mask()

var _mask: GradientTexture2D = GradientTexture2D.new()


func _init() -> void:
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_mask.gradient = Gradient.new()
	_mask.height = 1
	resized.connect(_update_mask)


## Маска по ширине: прозрачно у включённых краёв, непрозрачно в CAROUSEL_EDGE_FADE от них
func _update_mask() -> void:
	var edge: float = clampf(UiTokens.CAROUSEL_EDGE_FADE / maxf(size.x, 1.0), 0.0, 0.5)
	_mask.gradient.offsets = PackedFloat32Array([0.0, edge, 1.0 - edge, 1.0])
	_mask.gradient.colors = PackedColorArray([
		Color.TRANSPARENT if fade_left else Color.WHITE, Color.WHITE,
		Color.WHITE, Color.TRANSPARENT if fade_right else Color.WHITE])
	_mask.width = maxi(roundi(size.x), 1)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_mask, Rect2(Vector2.ZERO, size), false)
