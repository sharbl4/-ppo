@tool
class_name EditorHint
extends Node2D

## Подсказка в редакторе: рисует, докуда достаёт объект (патруль, путь, зона).
## Только рисование, без логики игры. В игре сразу удаляется.
## Ставится дочерним узлом объекта; параметры читает у родителя через get().
## Конкретные подсказки наследуют этот скрипт и переписывают draw_hint().

## Цвет подсказки
@export var color: Color = Color(1.0, 0.85, 0.2, 0.9)


func _ready() -> void:
	if not Engine.is_editor_hint():
		queue_free()


func _process(_delta: float) -> void:
	# В редакторе перерисовываем, чтобы подсказка следовала за Инспектором
	if Engine.is_editor_hint():
		queue_redraw()


func _draw() -> void:
	if Engine.is_editor_hint() and get_parent() != null:
		draw_hint()


## Что рисовать. Переписывается в наследниках
func draw_hint() -> void:
	pass


## Параметр родителя (или запасное значение, если его нет)
func parent_value(property: String, fallback: Variant) -> Variant:
	var value: Variant = get_parent().get(property)
	if value == null:
		return fallback
	return value


## Пунктирная линия
func draw_dashed(from: Vector2, to: Vector2) -> void:
	draw_dashed_line(from, to, color, 1.0, 4.0)
