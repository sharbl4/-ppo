extends Label

## Счётчик включён в отладке и в замерных пакетах с меткой show_fps.

const UPDATE_INTERVAL: float = 0.5

var _elapsed: float = 0.0


func _ready() -> void:
	visible = OS.is_debug_build() or OS.has_feature("show_fps")
	if not visible:
		set_process(false)
		return
	theme_type_variation = &"LabelSmall"
	add_theme_color_override(&"font_color", Color.WHITE)
	add_theme_color_override(&"font_outline_color", Color("25313e"))
	add_theme_constant_override(&"outline_size", 3)
	text = "%d FPS" % Engine.get_frames_per_second()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < UPDATE_INTERVAL:
		return
	_elapsed = fmod(_elapsed, UPDATE_INTERVAL)
	text = "%d FPS" % Engine.get_frames_per_second()
