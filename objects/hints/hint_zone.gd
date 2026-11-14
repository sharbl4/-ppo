class_name HintZone
extends Area2D

## Зона обучающей подсказки. Герой зашёл — сверху по центру, под таймером, появляется плашка
## с текстом и кнопкой (на телефоне — значок сенсорной кнопки, на ПК — клавиша).
## Плашка исчезает через небольшую паузу после выхода из зоны или нужного действия
## (например, «прыжок» — после первого прыжка).
## Сделанное действие запоминается в save.json (Progress.mark_done): больше эта
## подсказка не показывается ни здесь, ни на других уровнях.
## Выключены подсказки в настройках — не показывается ничего.
## Точка зоны — левый нижний угол, ставится на землю; зона идёт вправо и вверх.
## Кладётся в папку уровня Hints.

## Готовые подсказки. CUSTOM — свой текст и действие из полей ниже
enum Preset { RUN, JUMP, SHORT_JUMP, LONG_JUMP, STOMP, TOKEN, COFFEE, GLIDE,
		CHECKPOINT, MANHOLE, RIDE, CUSTOM }
## Значок кнопки: AUTO — как у готовой подсказки
enum Icon { AUTO, NONE, MOVE, JUMP, JUMP_HOLD }

## Готовые подсказки: текст, значок и действие, после которого подсказка не нужна.
## Действия отмечают сами объекты (герой, жетон, кофейня…) через Progress.mark_done
const PRESETS: Dictionary = {
	Preset.RUN: ["Беги вправо — к выходу из Омска", Icon.MOVE, &"run"],
	Preset.JUMP: ["Прыгай через яму", Icon.JUMP, &"jump"],
	Preset.SHORT_JUMP: ["Коротко нажми — низкий прыжок", Icon.JUMP, &"short_jump"],
	Preset.LONG_JUMP: ["Держи прыжок — прыгнешь выше и дальше", Icon.JUMP_HOLD, &"long_jump"],
	Preset.STOMP: ["Прыгни голубю на голову", Icon.JUMP, &"stomp"],
	Preset.TOKEN: ["Жетоны метро — валюта: копи на магазин", Icon.NONE, &"token"],
	Preset.COFFEE: ["Кофе: бежишь быстрее — перепрыгнешь большой провал", Icon.NONE, &"coffee"],
	Preset.GLIDE: ["Омская птица: держи прыжок в воздухе — планируешь", Icon.JUMP_HOLD, &"glide"],
	Preset.CHECKPOINT: ["Кофейня — чекпоинт: упадёшь — вернёшься сюда", Icon.NONE, &"checkpoint"],
	Preset.MANHOLE: ["Люк: Степаныч спрятался — дыра. Беги, когда он высунулся", Icon.NONE, &"manhole"],
	Preset.RIDE: ["Запрыгни на ГАЗель — довезёт через провал", Icon.JUMP, &"ride"],
	Preset.CUSTOM: ["", Icon.NONE, &""],
}
## Действие «прошёл зону»: отмечается, когда герой вышел из зоны за правый край
## (люк сам ничего не отмечает — пройти его и значит понять)
const PASS_ACTIONS: Array[StringName] = [&"manhole"]

## Какая подсказка
@export var preset: Preset = Preset.JUMP
## Свой текст. Пусто — текст готовой подсказки
@export_multiline var text: String = ""
## Своё действие, после которого подсказка закрывается навсегда. Пусто — действие
## готовой подсказки (у CUSTOM без действия подсказка закрывается только выходом)
@export var action: StringName = &""
## Значок кнопки
@export var icon: Icon = Icon.AUTO
## Размер зоны в пикселях (вправо и вверх от точки)
@export var size: Vector2 = Vector2(128.0, 96.0)

# Герой в зоне
var player_inside: bool = false

# Действие сделано, пока герой был здесь: зона молчит до перезапуска уровня
var _done_here: bool = false


func _ready() -> void:
	# Своя форма у каждой зоны (local to scene): размер не влияет на другие
	var shape: CollisionShape2D = $CollisionShape2D
	shape.shape.size = size
	shape.position = Vector2(size.x / 2.0, -size.y / 2.0)
	# По группе плашка находит другие зоны, когда эта прячет подсказку
	add_to_group("hint_zones")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	Progress.hint_done.connect(_on_hint_done)
	Settings.changed.connect(update_hint)
	Progress.hints_reset.connect(update_hint)


## Показать или спрятать плашку по _should_show()
func update_hint() -> void:
	var panel: Node = get_tree().get_first_node_in_group("hint_panel")
	if panel == null:
		return
	if _should_show():
		panel.show_hint(self, _get_text(), _get_icon())
	else:
		panel.hide_hint(self)


## Текст подсказки (свой или готовый)
func _get_text() -> String:
	if text != "":
		return text
	return PRESETS[preset][0]


## Значок (свой или готовый)
func _get_icon() -> Icon:
	if icon != Icon.AUTO:
		return icon
	return PRESETS[preset][1]


## Действие (своё или готовое). Пусто — нет действия
func _get_action() -> StringName:
	if action != &"":
		return action
	return PRESETS[preset][2]


## Показывать ли сейчас: герой здесь, подсказки включены, действие ещё не сделано
func _should_show() -> bool:
	if not player_inside or _done_here or not Settings.show_hints:
		return false
	var hint_action: StringName = _get_action()
	return hint_action == &"" or not Progress.is_done(hint_action)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		player_inside = true
		update_hint()


func _on_body_exited(body: Node2D) -> void:
	if not body is Player:
		return
	player_inside = false
	var hint_action: StringName = _get_action()
	if hint_action in PASS_ACTIONS and body.global_position.x > global_position.x + size.x:
		Progress.mark_done(hint_action)
	update_hint()


func _on_hint_done(done_action: StringName) -> void:
	if done_action == _get_action():
		if player_inside:
			_done_here = true
		update_hint()
