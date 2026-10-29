extends MenuScreen

## Финальная сцена после прохождения последней основной игры: герой выбрался
## из Омска, но табличка на въезде снова говорит, что это Омск. В конце — «Финал»
## ведёт на экран победы с итогами, Escape и «назад» — в главное меню.
## Анимации идут через UiMotion: при «Меньше анимаций» всё показывается сразу.

const WIN_SCREEN: String = "res://ui/screens/win_screen.tscn"
const MAIN_MENU: String = "res://ui/menus/main_menu.tscn"
## Сколько часов прошло по сюжету
const HOURS: int = 8

var _tween: Tween
var _revealing: bool = true

@onready var _margin: MarginContainer = $Margin
@onready var _hours_label: Label = %HoursLabel
@onready var _sign: PanelContainer = %Sign
@onready var _final_label: Label = %FinalLabel
@onready var _buttons: HBoxContainer = %Buttons
@onready var _next_button: GameButton = %NextButton
@onready var _menu_button: GameButton = %MenuButton
@onready var _confetti: Confetti = %Confetti


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	(%Layout as VBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	(%SignLabel as Label).add_theme_constant_override(&"outline_size", 0)
	_sign.custom_minimum_size = Vector2(UiTokens.SPACE_4 * 10, UiTokens.SPACE_4 * 4)
	_hours_label.text = "Спустя %d часов..." % HOURS
	_hours_label.modulate.a = 0.0
	_sign.modulate.a = 0.0
	_final_label.modulate.a = 0.0
	_buttons.modulate.a = 0.0
	for button: Node in _buttons.get_children():
		button.disabled = true
	_next_button.pressed.connect(_on_next_pressed)
	_menu_button.pressed.connect(go_back)
	_appear.call_deferred()


func _input(event: InputEvent) -> void:
	super(event)
	if not _revealing:
		return
	var pressed: bool = false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo and not event.is_action("ui_cancel")
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		pressed = event.pressed
	if pressed:
		get_viewport().set_input_as_handled()
		_finish_reveal()


## Появление строк по очереди. При «Меньше анимаций» — сразу всё
func _appear() -> void:
	_revealing = true
	if UiMotion.reduced():
		_hours_label.modulate.a = 1.0
		_sign.modulate.a = 1.0
		_final_label.modulate.a = 1.0
		_buttons.modulate.a = 1.0
		_finish_reveal()
		return
	_tween = UiMotion.restart(self, _tween)
	_show(_hours_label)
	_tween.tween_interval(UiTokens.DURATION_NORMAL)
	_show(_sign)
	_tween.tween_interval(UiTokens.DURATION_NORMAL)
	_show(_final_label)
	_tween.tween_callback(func() -> void:
		if not UiMotion.reduced():
			_confetti.burst())
	_tween.tween_interval(UiTokens.DURATION_SMOOTH)
	_show_each(_buttons.get_children())
	_tween.tween_callback(_finish_reveal)


## Один элемент: проявление и, если движение включено, пружина из APPEAR_SCALE
func _show(control: Control) -> void:
	UiMotion.center_pivot(control)
	control.modulate.a = 0.0
	UiMotion.ease_property(_tween, control, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
	if not UiMotion.reduced():
		control.scale = Vector2.ONE * UiTokens.APPEAR_SCALE
		UiMotion.spring_property(_tween, control, ^"scale", Vector2.ONE, 0.0)


## Лесенка для кнопок
func _show_each(items: Array) -> void:
	for item: Variant in items:
		var control: Control = item as Control
		if control == null:
			continue
		_show(control)
		_tween.tween_interval(UiTokens.STAGGER)


func _finish_reveal() -> void:
	if not _revealing:
		return
	_revealing = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	for control: Control in [_hours_label, _sign, _final_label, _buttons]:
		control.modulate.a = 1.0
		control.scale = Vector2.ONE
	for button: Node in _buttons.get_children():
		button.disabled = false
	_next_button.grab_focus()


func _on_next_pressed() -> void:
	GameState.go_to_scene(WIN_SCREEN)