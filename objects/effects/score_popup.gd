extends Node2D

## Всплывающие очки: «+3» над побеждённым врагом, «+1» над собранным жетоном.
## Появляются, поднимаются на POPUP_RISE и растворяются, потом удаляются.
## Кладётся в уровень, а не в объект, чтобы остаться на месте, если объект исчез.
## С «Меньше анимаций» (UiMotion.reduced) подъёма нет — только проявление на месте.
## «Меньше вспышек» не касается: вспышек здесь нет.

## Текст очков
@export var text: String = "+1"
## Цвет: золотой за жетоны, белый за очки
@export var color: Color = UiTokens.GOLD

@onready var _label: Label = $Label


func _ready() -> void:
	_label.text = text
	_label.add_theme_color_override(&"font_color", color)
	_label.add_theme_color_override(&"font_outline_color", UiTokens.INK)
	_label.add_theme_constant_override(&"outline_size", UiTokens.OUTLINE)
	# Позицию задаёт тот, кто создал очки, уже после add_child — ждём кадр
	_pop.call_deferred()


## Подъём и проявление, затем пауза и растворение
func _pop() -> void:
	modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	UiMotion.ease_property(tween, self, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_FAST), UiTokens.EASE_APPEAR)
	if not UiMotion.reduced():
		UiMotion.ease_property(tween, self, ^"position:y", position.y - UiTokens.POPUP_RISE,
				UiMotion.motion_time(UiTokens.POPUP_TIME), UiTokens.EASE_APPEAR)
	tween.set_parallel(false)
	tween.tween_interval(UiTokens.POPUP_TIME)
	tween.tween_property(self, ^"modulate:a", 0.0,
			UiMotion.fade_time(UiTokens.DURATION_NORMAL))
	tween.tween_callback(queue_free)
