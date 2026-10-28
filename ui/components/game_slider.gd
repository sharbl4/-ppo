@tool
class_name GameSlider
extends HSlider

## Ползунок: толстая дорожка с зелёной заливкой и круглый бегунок (тема), над бегунком
## при перетаскивании — пузырь со значением. На каждом делении — тихий тик
## (не чаще UiTokens.SLIDER_TICK_INTERVAL). Высота — зона касания UiTokens.TOUCH_MIN.
## (Не Slider: так называется встроенный класс Godot.)

## Как показывать значение в пузыре: value × display_scale по формату value_format
@export var value_format: String = "%d%%"
@export var display_scale: float = 100.0

var _bubble: PanelContainer
var _bubble_label: Label
var _bubble_tween: Tween
# Когда последний раз тикали (мс)
var _last_tick_msec: int = -1000000


func _init() -> void:
	custom_minimum_size.y = UiTokens.TOUCH_MIN
	# Бегунок — гладкий круг: в проекте по умолчанию пиксельный фильтр (для графики игры)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_bubble = PanelContainer.new()
	_bubble.theme_type_variation = &"PanelDeep"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.modulate.a = 0.0
	_bubble_label = Label.new()
	_bubble_label.theme_type_variation = &"LabelOnDark"
	_bubble_label.add_theme_font_size_override(&"font_size", UiTokens.FONT_CAPTION)
	_bubble.add_child(_bubble_label)
	add_child(_bubble)
	value_changed.connect(_on_value_changed)
	drag_started.connect(_show_bubble.bind(true))
	drag_ended.connect(_on_drag_ended)


## Текст значения, как в пузыре
func value_text() -> String:
	return value_format % (value * display_scale)


func _on_value_changed(_new_value: float) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_tick_msec >= int(UiTokens.SLIDER_TICK_INTERVAL * 1000.0):
		_last_tick_msec = now
		Sfx.play(UiTokens.SOUND_SLIDER_TICK)
	_place_bubble()


func _on_drag_ended(_changed: bool) -> void:
	_show_bubble(false)


func _show_bubble(visible_now: bool) -> void:
	_place_bubble()
	_bubble_tween = UiMotion.restart(self, _bubble_tween)
	UiMotion.ease_property(_bubble_tween, _bubble, ^"modulate:a", 1.0 if visible_now else 0.0,
			UiMotion.fade_time(UiTokens.DURATION_FAST),
			UiTokens.EASE_APPEAR if visible_now else UiTokens.EASE_LEAVE)


## Пузырь — над бегунком, по центру
func _place_bubble() -> void:
	_bubble_label.text = value_text()
	_bubble.size = _bubble.get_combined_minimum_size()
	var grabber: float = get_theme_icon(&"grabber").get_width()
	var x: float = grabber / 2.0 + ratio * (size.x - grabber)
	_bubble.position = Vector2(x - _bubble.size.x / 2.0, -_bubble.size.y)
