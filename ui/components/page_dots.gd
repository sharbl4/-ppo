@tool
class_name PageDots
extends Control

## Точки страниц (под каруселью): по точке на страницу, текущая — крупнее и зелёная,
## остальные — серо-зелёные. Касаний не ловит.

## Сколько страниц
@export var count: int = 0:
	set(value):
		count = maxi(value, 0)
		_resize()
## Текущая страница
@export var current: int = 0:
	set(value):
		current = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resize()


func _resize() -> void:
	custom_minimum_size = Vector2(maxi(count, 1) * (UiTokens.PAGE_DOT_CURRENT + UiTokens.SPACE_1),
			UiTokens.PAGE_DOT_CURRENT)
	queue_redraw()


func _draw() -> void:
	var cell: float = UiTokens.PAGE_DOT_CURRENT + UiTokens.SPACE_1
	var start: float = (size.x - count * cell + cell) / 2.0
	for i: int in count:
		var on: bool = i == current
		var diameter: float = UiTokens.PAGE_DOT_CURRENT if on else UiTokens.PAGE_DOT
		draw_circle(Vector2(start + i * cell, size.y / 2.0), diameter / 2.0,
				UiTokens.IRTYSH_BLUE if on else UiTokens.BORDER, true, -1.0, true)
