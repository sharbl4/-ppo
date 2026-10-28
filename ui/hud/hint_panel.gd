extends Control

# Плашка обучающей подсказки в HUD: сверху по центру, под таймером (не задевает
# ни таймер, ни кнопку паузы). Показывают и прячут её зоны HintZone
# (objects/hints/hint_zone.gd), находят по группе hint_panel.
# Одна подсказка за раз: новая зона заменяет старую; спрятала подсказку
# текущая зона — плашку может сразу занять другая, в которой стоит герой.
# Значок кнопки: на телефоне — маленькая копия сенсорной кнопки с той стороны
# текста, где кнопка на экране (у левши прыжок слева), на ПК — клавиши из InputMap.

## За сколько секунд плашка появляется и пропадает
const FADE_TIME: float = 0.25
## Шире этого текст переносится на следующую строку
const MAX_TEXT_WIDTH: float = 300.0
## Размер шрифта текста и клавиш
const FONT_SIZE: int = 12
const KEY_FONT_SIZE: int = 10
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
var fade_tween: Tween

@onready var panel: PanelContainer = $Center/Panel
@onready var label: Label = $Center/Panel/Row/Label
# Значки слева и справа от текста
@onready var left_icons: HBoxContainer = $Center/Panel/Row/LeftIcons
@onready var right_icons: HBoxContainer = $Center/Panel/Row/RightIcons


func _ready() -> void:
	add_to_group("hint_panel")
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	panel.modulate.a = 0.0
	panel.visible = false


## Показать подсказку зоны (если на плашке другая — заменить).
## Текст и значок обновляем всегда: могли переключить «левшу»
func show_hint(zone: Node, text: String, icon: int) -> void:
	current_zone = zone
	set_text(text)
	set_icon(icon)
	fade_to(1.0)


## Спрятать подсказку зоны (чужую не трогаем)
func hide_hint(zone: Node) -> void:
	if zone != current_zone:
		return
	current_zone = null
	fade_to(0.0)
	# Герой может стоять ещё в одной зоне — пусть она покажет свою
	for other: Node in get_tree().get_nodes_in_group("hint_zones"):
		if other != zone:
			other.update_hint()


## Видна ли подсказка (или появляется)
func is_showing() -> bool:
	return current_zone != null


func set_text(text: String) -> void:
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
func set_icon(icon: int) -> void:
	for box: HBoxContainer in [left_icons, right_icons]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	match icon:
		HintZone.Icon.MOVE:
			add_button(&"move_left", false)
			add_button(&"move_right", false)
		HintZone.Icon.JUMP:
			add_button(&"jump", false)
		HintZone.Icon.JUMP_HOLD:
			add_button(&"jump", true)
	left_icons.visible = left_icons.get_child_count() > 0
	right_icons.visible = right_icons.get_child_count() > 0


## Добавить значок кнопки действия: сенсорную кнопку или клавишу
func add_button(action: StringName, hold: bool) -> void:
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
		right_icons.add_child(make_key(key_name(action)))


## Название первой клавиши действия из InputMap (пусто — клавиши нет)
func key_name(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
			var key: String = OS.get_keycode_string(code)
			return KEY_NAMES.get(key, key)
	return ""


## Клавиша: надпись в рамке
func make_key(text: String) -> Label:
	var key: Label = Label.new()
	key.name = "Key"
	key.text = text
	key.add_theme_font_size_override("font_size", KEY_FONT_SIZE)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.15)
	style.border_color = Color(1.0, 1.0, 1.0, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	key.add_theme_stylebox_override("normal", style)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return key


## Плавно показать (1.0) или спрятать (0.0)
func fade_to(alpha: float) -> void:
	if fade_tween != null:
		fade_tween.kill()
	panel.visible = true
	fade_tween = create_tween()
	fade_tween.tween_property(panel, "modulate:a", alpha, FADE_TIME * absf(panel.modulate.a - alpha))
	if alpha == 0.0:
		fade_tween.tween_callback(panel.hide)
