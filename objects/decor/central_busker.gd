extends Node2D

## Музыкант возле Любочки. Готовый PCM-рифф играет вместе с миром.
const RIFF: AudioStreamWAV = preload("res://assets/sounds/sfx/central_busker.wav")
const BEAT: float = 0.23
const HEARING_RADIUS: float = 300.0
const NEAR_VOLUME_DB: float = -6.0
const SKIN: Color = Color("dbad8e")
const DENIM: Color = Color("364d67")
var _phase: float = 0.0
var _paint_age := 0.0
var _was_visible := false
@onready var amp: AudioStreamPlayer2D = $Amp


func _ready() -> void:
	amp.stream = RIFF
	amp.max_distance = HEARING_RADIUS
	amp.attenuation = 2.0
	amp.volume_db = NEAR_VOLUME_DB
	amp.play()
	Settings.graphics_changed.connect(_apply_graphics)
	_apply_graphics()


func _apply_graphics() -> void:
	set_process(Settings.background_animations)
	if not Settings.background_animations:
		_phase = 0.0
	_paint_age = 0.0
	_was_visible = false
	queue_redraw()


func _process(delta: float) -> void:
	_phase += delta
	var at := get_global_transform_with_canvas().origin
	var on_camera := get_viewport_rect().grow(100.0).has_point(at)
	_paint_age += delta / maxf(Engine.time_scale, 0.001)
	var interval := 1.0 / 18.0 if Settings.world_resolution == 0 else 0.0
	if on_camera and (not _was_visible or _paint_age >= interval):
		_paint_age = 0.0
		queue_redraw()
	_was_visible = on_camera


func _draw() -> void:
	var strum: float = roundf(sin(_phase * TAU / BEAT) * 3.0)
	var nod: float = roundf(sin(_phase * TAU / (BEAT * 4.0)))
	draw_rect(Rect2(-8, -24, 6, 23), DENIM)
	draw_rect(Rect2(1, -24, 6, 23), UiTokens.BLUE_DARK)
	draw_rect(Rect2(-10, -5, 10, 5), UiTokens.INK)
	draw_rect(Rect2(0, -5, 10, 5), UiTokens.INK)
	draw_rect(Rect2(-11, -41, 20, 20), UiTokens.GRAPHITE_LIGHT)
	draw_rect(Rect2(-4, -38, 8, 15), UiTokens.WHITE)
	draw_rect(Rect2(-7, -51 + nod, 13, 12), SKIN)
	draw_rect(Rect2(-10, -55 + nod, 17, 8), UiTokens.INK)
	draw_rect(Rect2(-10, -51 + nod, 4, 8), UiTokens.INK)
	draw_rect(Rect2(2, -48 + nod, 5, 2), UiTokens.INK)
	draw_line(Vector2(-7, -40), Vector2(5, -26), UiTokens.INK, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-13, -29), Vector2(-7, -33),
			Vector2(-2, -29), Vector2(4, -33), Vector2(7, -28), Vector2(3, -18),
			Vector2(-8, -16), Vector2(-14, -20)]), UiTokens.PRIMARY)
	draw_line(Vector2(0, -25), Vector2(24, -38), UiTokens.GOLD, 4.0)
	draw_line(Vector2(0, -25), Vector2(25, -39), UiTokens.INK, 1.0)
	draw_rect(Rect2(22, -41, 7, 4), UiTokens.GOLD_DARK)
	draw_line(Vector2(8, -38), Vector2(17, -34), SKIN, 3.0)
	draw_line(Vector2(-10, -38), Vector2(-4, -25 + strum), SKIN, 3.0)
	draw_rect(Rect2(31, -26, 34, 26), UiTokens.INK)
	draw_rect(Rect2(34, -23, 28, 20), UiTokens.GRAPHITE_LIGHT)
	for i: int in range(4):
		draw_line(Vector2(35, -17 + i * 3), Vector2(61, -17 + i * 3), UiTokens.TEXT_MUTED)
	draw_rect(Rect2(36, -22, 12, 3), UiTokens.GOLD_DARK)
	draw_circle(Vector2(58, -21), 1.0, UiTokens.PRIMARY)
	draw_polyline(PackedVector2Array([Vector2(-9, -19), Vector2(-9, -3),
			Vector2(9, -2), Vector2(27, -3), Vector2(32, -12)]), UiTokens.INK, 1.0)
