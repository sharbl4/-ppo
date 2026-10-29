extends Label

## Счётчик кадров только для debug-сборки. Интервал обновления идёт через delta,
## поэтому ограничение FPS не меняет расчёт времени в UI.

const UPDATE_INTERVAL: float = 0.5

var _elapsed: float = 0.0


func _ready() -> void:
	visible = OS.is_debug_build()
	if not visible:
		set_process(false)
		return
	theme_type_variation = &"LabelSmall"
	add_theme_color_override(&"font_color", UiTokens.TEXT_MUTED)
	text = "%d FPS" % Engine.get_frames_per_second()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < UPDATE_INTERVAL:
		return
	_elapsed = fmod(_elapsed, UPDATE_INTERVAL)
	text = "%d FPS" % Engine.get_frames_per_second()
