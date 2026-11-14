extends Control

## Плашка обучающей подсказки в HUD: сверху по центру, под таймером (не задевает
## ни таймер, ни кнопку паузы). Показывают и прячут её зоны HintZone
## (objects/hints/hint_zone.gd), находят по группе hint_panel.
## Одна подсказка за раз: новая зона заменяет старую; спрятала подсказку
## текущая зона — плашку может сразу занять другая, в которой стоит герой.
## Значок кнопки: на телефоне — маленькая копия сенсорной кнопки с той стороны
## текста, где кнопка на экране (у левши прыжок слева), на ПК — клавиши из InputMap.
## Вид — тёмная пилюля PanelToast со светлым текстом, клавиши — белые колпачки.
## Появляется и пропадает за DURATION_NORMAL («Меньше анимаций» — быстрее).

## Шире этого текст переносится на следующую строку
const MAX_TEXT_WIDTH: float = 300.0
## Размер шрифта текста и клавиш
const FONT_SIZE: int = UiTokens.FONT_CAPTION
const KEY_FONT_SIZE: int = UiTokens.FONT_SMALL
## Названия клавиш по-русски (остальные — как пишет Godot: A, D, W…)
const KEY_NAMES: Dictionary = {
	"Space": "Пробел",
	"Up": "Вверх",
	"Down": "Вниз",
	"Left": "Влево",
	"Right": "Вправо",
}
const BUTTON_ICON: Script = preload("res://ui/hud/hint_button_icon.gd")

## Значки сенсорных кнопок (телефон) или клавиши (ПК). Тесты переключают сами
var touch_icons: bool = OS.has_feature("mobile")
# Зона, чья подсказка сейчас на плашке (null — плашка пустая или прячется)
var current_zone: Node = null

var _fade_tween: Tween
var _hide_request: int = 0
var _extra_top: float = 0.0

@onready var panel: PanelContainer = $Center/Panel
@onready var label: Label = $Center/Panel/Row/Label
# Значки слева и справа от текста
@onready var left_icons: HBoxContainer = $Center/Panel/Row/LeftIcons
@onready var right_icons: HBoxContainer = $Center/Panel/Row/RightIcons


func _ready() -> void:
	add_to_group("hint_panel")
	SafeArea.watch(self, _apply_safe_area)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	for box: HBoxContainer in [panel.get_node("Row"), left_icons, right_icons]:
		box.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	panel.modulate.a = 0.0
	panel.visible = false


func _apply_safe_area() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	var top: float = UiTokens.HINT_TOP + insets.y + _extra_top
	(get_node("Center") as Control).offset_top = top
	(get_node("Center") as Control).offset_bottom = top


func set_extra_top(value: float) -> void:
	_extra_top = value
	_apply_safe_area()


## Показать подсказку зоны (если на плашке другая — заменить).
## Текст и значок обновляем всегда: могли переключить «левшу»
func show_hint(zone: Node, text: String, icon: int) -> void:
	_hide_request += 1
	current_zone = zone
	_set_text(text)
	_set_icon(icon)
	_fade_to(1.0)


## Спрятать подсказку зоны (чужую не трогаем)
func hide_hint(zone: Node) -> void:
	if zone != current_zone:
		return
	_hide_request += 1
	var request: int = _hide_request
	if not Settings.show_hints:
		current_zone = null
		_fade_to(0.0)
	else:
		_hide_after_hold(zone, request)
	# Герой может стоять ещё в одной зоне — пусть она покажет свою
	for other: Node in get_tree().get_nodes_in_group("hint_zones"):
		if other != zone:
			other.update_hint()


## Даём игроку время дочитать текст после выхода из зоны. Новая подсказка
## или отключение подсказок отменяют отложенное скрытие.
func _hide_after_hold(zone: Node, request: int) -> void:
	await get_tree().create_timer(UiTokens.HINT_EXIT_HOLD).timeout
	if request != _hide_request or not is_instance_valid(zone) or current_zone != zone:
		return
	current_zone = null
	_fade_to(0.0)


## Видна ли подсказка (или появляется)
func is_showing() -> bool:
	return current_zone != null


func _set_text(text: String) -> void:
	label.text = text
	var font: Font = label.get_theme_font("font")
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	# Длинный текст — в несколько строк шириной MAX_TEXT_WIDTH
	if width > MAX_TEXT_WIDTH:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = MAX_TEXT_WIDTH
	else:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.custom_minimum_size.x = 0.0


## Значок кнопки по HintZone.Icon
func _set_icon(icon: int) -> void:
	for box: HBoxContainer in [left_icons, right_icons]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	match icon:
		HintZone.Icon.MOVE:
			_add_button(&"move_left", false)
			_add_button(&"move_right", false)
		HintZone.Icon.JUMP:
			_add_button(&"jump", false)
		HintZone.Icon.JUMP_HOLD:
			_add_button(&"jump", true)
	left_icons.visible = left_icons.get_child_count() > 0
	right_icons.visible = right_icons.get_child_count() > 0


## Добавить значок кнопки действия: сенсорную кнопку или клавишу
func _add_button(action: StringName, hold: bool) -> void:
	if touch_icons:
		var button: Control = BUTTON_ICON.new()
		button.action = action
		button.pressed = hold
		# Значок — с той же стороны, где кнопка на экране
		var jump_on_left: bool = Settings.left_handed
		var on_left: bool = jump_on_left if action == &"jump" else not jump_on_left
		(left_icons if on_left else right_icons).add_child(button)
	else:
		# На ПК клавиша справа от текста: «Прыгай через яму [Пробел]»
		right_icons.add_child(_make_key(_key_name(action)))


## Название первой клавиши действия из InputMap (пусто — клавиши нет)
func _key_name(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
			var key: String = OS.get_keycode_string(code)
			return KEY_NAMES.get(key, key)
	return ""


## Клавиша: надпись в рамке
func _make_key(text: String) -> Label:
	var key: Label = Label.new()
	key.name = "Key"
	key.text = text
	key.theme_type_variation = &"LabelBold"
	key.add_theme_font_size_override("font_size", KEY_FONT_SIZE)
	key.add_theme_color_override("font_color", UiTokens.INK)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = UiTokens.SURFACE
	style.border_color = UiTokens.BORDER
	style.set_border_width_all(1)
	style.border_width_bottom = 2
	style.set_corner_radius_all(UiTokens.RADIUS_SMALL)
	style.content_margin_left = UiTokens.SPACE_1
	style.content_margin_right = UiTokens.SPACE_1
	key.add_theme_stylebox_override("normal", style)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return key


## Плавно показать (1.0) или спрятать (0.0)
func _fade_to(alpha: float) -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	panel.visible = true
	_fade_tween = create_tween()
	var duration: float = UiMotion.fade_time(UiTokens.DURATION_NORMAL) * absf(panel.modulate.a - alpha)
	UiMotion.ease_property(_fade_tween, panel, ^"modulate:a", alpha, duration,
			UiTokens.EASE_APPEAR if alpha > 0.0 else UiTokens.EASE_LEAVE)
	if alpha == 0.0:
		_fade_tween.tween_callback(panel.hide)
