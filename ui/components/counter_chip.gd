class_name CounterChip
extends PanelContainer

## Счётчик-пилюля: белая пилюля, иконка (icon_name, цвет icon_color) и число.
## set_count(n, true) — число «прокручивается» к новому (DURATION_TRANSITION), пилюля
## подпрыгивает пружиной, на прибавке — звук rise_sound (пусто — без звука).
## «Меньше анимаций» — число сразу. Где: кошелёк (WalletChip), счёт и жетоны в HUD.

## Иконка — имя файла из assets/ui/icons без .svg
@export var icon_name: StringName = &"star":
	set(new_name):
		icon_name = new_name
		_icon.texture = load(UiTokens.ICON_DIR + new_name + ".svg")
## Цвет иконки (на белом — тёмный, светлое не видно)
@export var icon_color: Color = UiTokens.INK:
	set(color):
		icon_color = color
		_icon.modulate = color
## Звук, когда число растёт (пусто — без звука)
@export var rise_sound: StringName = &""

## Число на экране сейчас (во время прокрутки — промежуточное)
var shown: int = 0
## К какому числу идём
var target: int = 0

var _icon: TextureRect
var _label: Label
var _count_tween: Tween
var _bump_tween: Tween


func _init() -> void:
	theme_type_variation = &"PanelChip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2.ONE * UiTokens.ICON_SIZE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	row.add_child(_icon)
	_label = Label.new()
	_label.name = "Count"
	_label.theme_type_variation = &"LabelBold"
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_label)
	icon_name = icon_name
	icon_color = icon_color
	_show(0)


func _ready() -> void:
	resized.connect(UiMotion.center_pivot.bind(self))


## Поставить число. animate — прокрутить от текущего (и подпрыгнуть)
func set_count(count: int, animate: bool) -> void:
	if count == target and not animate:
		_show(count)
		return
	var rising: bool = count > target
	target = count
	if _count_tween != null:
		_count_tween.kill()
	if not animate or UiMotion.reduced():
		_show(count)
		return
	if rising and rise_sound != &"":
		Sfx.play(rise_sound)
	_count_tween = UiMotion.restart(self, _count_tween)
	var roll: MethodTweener = _count_tween.tween_method(_show_rounded, float(shown), float(count),
			UiTokens.DURATION_TRANSITION)
	roll.set_trans(UiTokens.TRANS).set_ease(UiTokens.EASE_APPEAR)
	_bump_tween = UiMotion.restart(self, _bump_tween)
	scale = Vector2.ONE * UiTokens.HOVER_SCALE
	UiMotion.spring_property(_bump_tween, self, ^"scale", Vector2.ONE)


## Текст числа на экране
func get_text() -> String:
	return _label.text


func _show(count: int) -> void:
	shown = count
	_label.text = str(count)


func _show_rounded(count: float) -> void:
	_show(roundi(count))
