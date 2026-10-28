@tool
class_name ProgressRing
extends Control

## Кольцо прогресса: серая дорожка и цветная дуга от верха по часовой, концы скруглены.
## Внутри белый круг и иконка (icon_name) — читается поверх любой картинки.
## Где: бонус кофе в HUD (сколько осталось), загрузка, прогресс округа.
## value — от 0 до 1; animate_to() — плавно. small — маленькое (HUD).

enum Tone { PRIMARY, GOLD, WARNING, DANGER }

const TONE_COLOR: Dictionary = {
	Tone.PRIMARY: UiTokens.PRIMARY,
	Tone.GOLD: UiTokens.GOLD,
	Tone.WARNING: UiTokens.WARNING,
	Tone.DANGER: UiTokens.DANGER,
}
## Сколько точек на полный круг (гладкость дуги)
const ARC_POINTS: int = 64
## Иконка занимает такую долю белого круга внутри
const ICON_SHARE: float = 0.6

## Заполнено: 0 — пусто, 1 — полное кольцо
@export_range(0.0, 1.0) var value: float = 0.0:
	set(new_value):
		value = clampf(new_value, 0.0, 1.0)
		queue_redraw()
@export var tone: Tone = Tone.PRIMARY:
	set(new_tone):
		tone = new_tone
		queue_redraw()
## Маленькое кольцо (RING_SIZE_SMALL) вместо обычного (RING_SIZE)
@export var small: bool = false:
	set(on):
		small = on
		_resize()
## Иконка в центре — имя файла из assets/ui/icons без .svg
@export var icon_name: StringName = &"":
	set(new_name):
		icon_name = new_name
		_icon = load(UiTokens.ICON_DIR + new_name + ".svg") if new_name != &"" else null
		queue_redraw()

var _icon: Texture2D
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_resize()


## Плавно к new_value (смена состояния); «Меньше анимаций» — сразу
func animate_to(new_value: float) -> void:
	_tween = UiMotion.restart(self, _tween)
	UiMotion.ease_property(_tween, self, ^"value", new_value,
			UiMotion.motion_time(UiTokens.DURATION_NORMAL), UiTokens.EASE_CHANGE)


func _resize() -> void:
	custom_minimum_size = Vector2.ONE * (UiTokens.RING_SIZE_SMALL if small else UiTokens.RING_SIZE)
	queue_redraw()


func _draw() -> void:
	var width: float = UiTokens.RING_WIDTH_SMALL if small else UiTokens.RING_WIDTH
	var center: Vector2 = size / 2.0
	var radius: float = minf(size.x, size.y) / 2.0 - width / 2.0
	draw_circle(center, radius, UiTokens.SURFACE, true, -1.0, true)
	draw_arc(center, radius, 0.0, TAU, ARC_POINTS, UiTokens.BORDER, width, true)
	var color: Color = TONE_COLOR[tone]
	if value > 0.0:
		var start: float = -PI / 2.0
		var end: float = start + TAU * value
		draw_arc(center, radius, start, end, maxi(ceili(ARC_POINTS * value), 2), color, width, true)
		# Скруглённые концы дуги
		draw_circle(center + Vector2.from_angle(start) * radius, width / 2.0, color, true, -1.0, true)
		draw_circle(center + Vector2.from_angle(end) * radius, width / 2.0, color, true, -1.0, true)
	if _icon != null:
		var side: float = (radius - width) * 2.0 * ICON_SHARE
		var rect: Rect2 = Rect2(center - Vector2.ONE * side / 2.0, Vector2.ONE * side)
		draw_texture_rect(_icon, rect, false, UiTokens.INK)
