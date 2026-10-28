@tool
class_name Toggle
extends Button

## Тумблер-рычажок: дорожка с ручкой, ручка переезжает с плавной сменой цвета.
## Включён — дорожка primary, выключен — светлая. Состояние — button_pressed,
## изменение — сигнал toggled (как у CheckButton). Подпись кладут рядом отдельной надписью.
## Зона касания — высота UiTokens.TOUCH_MIN. Звук SOUND_TOGGLE, короткая вибрация.
## «Меньше анимаций» — ручка сразу на месте.

# Где ручка: 0 — слева (выкл), 1 — справа (вкл)
var _knob: float = 0.0
var _tween: Tween
# Плашка дорожки: одна на всё время (в _draw только меняем цвета)
var _track: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	add_to_group(UiTokens.OWN_SOUND_GROUP)
	toggle_mode = true
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(UiTokens.TOGGLE_WIDTH, UiTokens.TOUCH_MIN)
	_track.set_corner_radius_all(UiTokens.RADIUS_ROUND)
	_track.set_border_width_all(UiTokens.OUTLINE)
	_track.anti_aliasing = true


func _ready() -> void:
	_knob = 1.0 if button_pressed else 0.0
	if Engine.is_editor_hint():
		return
	toggled.connect(_on_toggled)


func _draw() -> void:
	# Включили из кода без сигнала (set_pressed_no_signal) — ручка сразу на месте
	if _tween == null or not _tween.is_running():
		_knob = 1.0 if button_pressed else 0.0
	var track_rect: Rect2 = Rect2(Vector2(0.0, (size.y - UiTokens.TOGGLE_HEIGHT) / 2.0),
			Vector2(UiTokens.TOGGLE_WIDTH, UiTokens.TOGGLE_HEIGHT))
	var on_color: Color = UiTokens.PRIMARY if not disabled else UiTokens.DISABLED
	_track.bg_color = UiTokens.SURFACE_ALT.lerp(on_color, _knob)
	_track.border_color = UiTokens.BORDER.lerp(UiTokens.PRIMARY_DARK, _knob)
	draw_style_box(_track, track_rect)
	var radius: float = UiTokens.TOGGLE_KNOB / 2.0
	var travel: float = UiTokens.TOGGLE_WIDTH - UiTokens.TOGGLE_HEIGHT
	var center: Vector2 = track_rect.position + Vector2(UiTokens.TOGGLE_HEIGHT / 2.0 + travel * _knob,
			UiTokens.TOGGLE_HEIGHT / 2.0)
	draw_circle(center, radius, UiTokens.WHITE)
	draw_arc(center, radius, 0.0, TAU, UiTokens.TOGGLE_KNOB * 2,
			UiTokens.BORDER.lerp(UiTokens.PRIMARY_DARK, _knob), UiTokens.OUTLINE / 2.0, true)


func _get_minimum_size() -> Vector2:
	return Vector2(UiTokens.TOGGLE_WIDTH, UiTokens.TOUCH_MIN)


func _on_toggled(on: bool) -> void:
	Sfx.play(UiTokens.SOUND_TOGGLE)
	if Settings.vibration and Settings.can_vibrate():
		Input.vibrate_handheld(UiTokens.HAPTIC_PRESS_MS)
	_tween = UiMotion.restart(self, _tween)
	_tween.tween_method(_set_knob, _knob, 1.0 if on else 0.0, UiMotion.motion_time(UiTokens.DURATION_NORMAL)) \
			.set_trans(UiTokens.TRANS).set_ease(UiTokens.EASE_CHANGE)


func _set_knob(value: float) -> void:
	_knob = value
	queue_redraw()
