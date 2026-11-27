@tool
class_name Card
extends PanelContainer

## Карточка (уровень, товар): белая плашка с толстой обводкой и «тенью» снизу, как кнопка.
## selected — выбранная (светло-зелёная, зелёная обводка). interactive — карточку можно
## нажать целиком: отклик как у GameButton (наведение и фокус — масштаб, нажатие — сжатие
## и пружинный возврат), звук sound, сигнал pressed; с клавиатуры — фокус и Enter.
## Содержимое — дети карточки, как у обычного PanelContainer.

## Нажали карточку (только interactive)
signal pressed

## Выбранная
@export var selected: bool = false:
	set(value):
		selected = value
		theme_type_variation = &"PanelCardSelected" if value else &"PanelCard"
## Нажимается целиком
@export var interactive: bool = false:
	set(value):
		interactive = value
		focus_mode = Control.FOCUS_ALL if value else Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_PASS
## Звук нажатия (UiTokens.SOUND_*)
@export var sound: StringName = UiTokens.SOUND_PRESS

var _tween: Tween
var _held: bool = false
var _hovered: bool = false


func _init() -> void:
	theme_type_variation = &"PanelCard"


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	resized.connect(UiMotion.center_pivot.bind(self))
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_animate_scale.bind(false))
	UiMotion.center_pivot(self)


func _draw() -> void:
	# Рамка фокуса — как у кнопок (из темы); без клавиатуры тема её гасит
	if has_focus():
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN and _held:
		_held = false
		_animate_scale(false)


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_held = true
			_animate_scale(false)
		elif _held:
			_held = false
			_animate_scale(true)
			if Rect2(Vector2.ZERO, size).has_point(event.position):
				_press()
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		_animate_scale(true)
		_press()


## Масштаб, к которому карточка стремится: сжата, приподнята (наведение, фокус) или обычная
func rest_scale() -> Vector2:
	if _held:
		return Vector2.ONE * UiTokens.PRESS_SCALE
	if interactive and (_hovered or has_focus() and MenuScreen.keyboard_used):
		return Vector2.ONE * UiTokens.HOVER_SCALE
	return Vector2.ONE


func _press() -> void:
	Sfx.play(sound)
	if Settings.vibration and Settings.can_vibrate():
		Input.vibrate_handheld(UiTokens.HAPTIC_PRESS_MS)
	pressed.emit()


func _set_hovered(on: bool) -> void:
	_hovered = on
	_animate_scale(false)


func _on_focus_entered() -> void:
	if MenuScreen.keyboard_used:
		Sfx.play(UiTokens.SOUND_FOCUS)
	_animate_scale(false)


## К rest_scale(): spring — с пружиной (отпустили), иначе плавно
func _animate_scale(spring: bool) -> void:
	queue_redraw()
	if UiMotion.reduced():
		if _tween != null:
			_tween.kill()
		scale = Vector2.ONE
		return
	_tween = UiMotion.restart(self, _tween)
	if spring:
		UiMotion.spring_property(_tween, self, ^"scale", rest_scale())
	else:
		UiMotion.ease_property(_tween, self, ^"scale", rest_scale(), UiTokens.DURATION_FAST, UiTokens.EASE_APPEAR)
