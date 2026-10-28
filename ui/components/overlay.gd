class_name Overlay
extends Control

## Окно поверх экрана — основа диалога (Dialog) и шторки (Sheet). Под окном затемнение
## OVERLAY: оно ловит касания, экран под окном не нажать. Escape и «назад» телефона
## закрывают верхнее открытое окно, а не экран (MenuScreen спрашивает close_top()).
##
## open(host) — показать поверх host (обычно экран), close() — закрыть. Закрытое окно
## сразу выходит из группы UiTokens.OVERLAY_GROUP и пропускает касания, доигрывает уход
## и удаляется само. Фокус: при открытии — на focus_target(), клавиатура и пульт
## не уводят его за окно; после закрытия он возвращается туда, где был.
## Окно работает и на паузе. Наследники добавляют своё движение в _animate_in/_animate_out.

## Окно закрылось (любым способом). Сразу, не дожидаясь конца анимации
signal closed

const GAME_THEME: Theme = preload("res://ui/theme/game_theme.tres")

## Закрывать ли касанием по затемнению
@export var close_on_backdrop: bool = true

## Окно открыто (closed ещё не было)
var is_open: bool = false

var _backdrop: ColorRect
var _tween: Tween
# Где был фокус до окна и где он последний раз был внутри окна
var _focus_before: Control
var _focus_inside: Control


func _init() -> void:
	theme = GAME_THEME
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.color = UiTokens.OVERLAY
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)


## Верхнее открытое окно в дереве tree (null — окон нет)
static func top(tree: SceneTree) -> Overlay:
	var open_overlays: Array[Node] = tree.get_nodes_in_group(UiTokens.OVERLAY_GROUP)
	return open_overlays.back() as Overlay if not open_overlays.is_empty() else null


## Закрыть верхнее открытое окно. false — окон не было («Назад» достаётся экрану)
static func close_top(tree: SceneTree) -> bool:
	var overlay: Overlay = top(tree)
	if overlay == null:
		return false
	overlay.close()
	return true


## Показать поверх host (добавляется последним ребёнком — поверх всего на нём)
func open(host: Node) -> void:
	if is_open:
		return
	_focus_before = host.get_viewport().gui_get_focus_owner()
	if get_parent() == null:
		host.add_child(self)
	is_open = true
	add_to_group(UiTokens.OVERLAY_GROUP)
	MenuScreen.apply_focus_frame(self)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	Sfx.play(UiTokens.SOUND_OPEN)
	var target: Control = focus_target()
	if target != null:
		target.grab_focus()
	_backdrop.modulate.a = 0.0
	_tween = UiMotion.restart(self, _tween)
	_tween.set_parallel(true)
	UiMotion.ease_property(_tween, _backdrop, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_NORMAL), UiTokens.EASE_APPEAR)
	_animate_in(_tween)


## Закрыть. play_sound — звук закрытия (кнопки окна звучат сами — им не нужно)
func close(play_sound: bool = true) -> void:
	if not is_open:
		return
	is_open = false
	remove_from_group(UiTokens.OVERLAY_GROUP)
	get_viewport().gui_focus_changed.disconnect(_on_focus_changed)
	# Пока окно уходит, касания проходят сквозь него, а клавиатура — к прежнему фокусу
	propagate_call(&"set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus == null or is_ancestor_of(focus):
		if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
			_focus_before.grab_focus()
		elif focus != null:
			focus.release_focus()
	if play_sound:
		Sfx.play(UiTokens.SOUND_CLOSE)
	closed.emit()
	_tween = UiMotion.restart(self, _tween)
	_tween.set_parallel(true)
	UiMotion.ease_property(_tween, _backdrop, ^"modulate:a", 0.0,
			UiMotion.fade_time(UiTokens.DURATION_NORMAL), UiTokens.EASE_LEAVE)
	_animate_out(_tween)
	_tween.chain().tween_callback(queue_free)


## Что получает фокус при открытии (наследник решает; null — ничего)
func focus_target() -> Control:
	return null


## Появление окна (в общий параллельный твин; затемнение уже проявляется)
func _animate_in(_parallel: Tween) -> void:
	pass


## Уход окна (в общий параллельный твин; затемнение уже гаснет)
func _animate_out(_parallel: Tween) -> void:
	pass


func _input(event: InputEvent) -> void:
	MenuScreen.note_input(event)
	MenuScreen.apply_focus_frame(self)


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel") and top(get_tree()) == self:
		get_viewport().set_input_as_handled()
		close()


func _on_backdrop_input(event: InputEvent) -> void:
	if close_on_backdrop and is_open and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		close()


## Фокус не уходит за окно: ушёл наружу — возвращаем на последний внутри
func _on_focus_changed(control: Control) -> void:
	if is_ancestor_of(control):
		_focus_inside = control
	elif top(get_tree()) == self:
		var back: Control = _focus_inside if is_instance_valid(_focus_inside) else focus_target()
		if back != null:
			back.grab_focus.call_deferred()
