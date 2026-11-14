extends "res://levels/template/level.gd"

const ART = preload("res://levels/story/chkalovsk_view.gd")
var window_time: float = 0
var _art: Node2D


func _ready() -> void:
	for x: int in 45:
		ground.set_cell(Vector2i(x, 19), 0, Vector2i(1, 1))
	ground.hide()
	super()
	$Background/Far.hide()
	$Background/Near.hide()
	_hud.set_timer_allowed(false)
	camera.limit_bottom = 375
	player.position = Vector2(257, 290)
	camera.snap_to_player()
	_art = ART.new()
	_art.chapter = self
	_art.chapter_two = true
	_art.z_index = -2
	add_child(_art)
	var banner: Label = Label.new()
	banner.theme = preload("res://ui/theme/game_theme.tres")
	banner.add_theme_font_override(&"font", preload("res://assets/fonts/RussoOne-Regular.ttf"))
	banner.theme_type_variation = &"LabelBold"
	banner.text = "Глава 2 · Двойник"
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override(&"font_color", UiTokens.WHITE)
	banner.add_theme_color_override(&"font_outline_color", UiTokens.INK)
	banner.add_theme_constant_override(&"outline_size", 5)
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	$HUD.add_child(banner)
	SafeArea.watch(banner, func() -> void: banner.position.y = 48 + SafeArea.viewport_insets(get_viewport()).y)
	var title_motion: Tween = create_tween()
	title_motion.tween_interval(3.0)
	title_motion.tween_property(banner, "modulate:a", 0.0, 0.35)
	title_motion.tween_callback(banner.queue_free)


func _process(delta: float) -> void:
	window_time += delta
	_art.queue_redraw()
