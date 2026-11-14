extends Node2D

## Музыкант возле Любочки. Оригинальный короткий рифф собран из затухающих струн
## с перегрузом и хранится локально в буфере Godot; на паузе играет вместе с миром.
const RATE: int = 22050
const BEAT: float = 0.23
const HEARING_RADIUS: float = 300.0
const NEAR_VOLUME_DB: float = -6.0
const NOTES: Array[int] = [40, 40, 43, 40, 45, 43, 47, 43, 40, 40, 43, 40, 46, 45, 43, 38]
const SKIN: Color = Color("dbad8e")
const DENIM: Color = Color("364d67")
@export var listener: Node2D

var _phase: float = 0.0
@onready var amp: AudioStreamPlayer2D = $Amp


func _ready() -> void:
	amp.stream = _make_riff()
	_update_volume()
	amp.play()


func _process(delta: float) -> void:
	_phase += delta
	_update_volume()
	queue_redraw()


func _update_volume() -> void:
	var distance: float = amp.global_position.distance_to(listener.global_position) if is_instance_valid(listener) else HEARING_RADIUS
	var strength: float = 1.0 - clampf(distance / HEARING_RADIUS, 0.0, 1.0)
	amp.volume_db = NEAR_VOLUME_DB + linear_to_db(maxf(strength * strength, 0.0002))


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


static func _make_riff() -> AudioStreamWAV:
	var count: int = roundi(BEAT * NOTES.size() * RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / RATE
		var beat: int = mini(floori(t / BEAT), NOTES.size() - 1)
		var age: float = t - beat * BEAT
		var hz: float = 440.0 * pow(2.0, (NOTES[beat] - 69.0) / 12.0)
		var a: float = TAU * hz * age
		var string: float = sin(a) + sin(a * 2.0) * 0.32 + sin(a * 3.0) * 0.19
		var fifth: float = sin(a * 1.498) * 0.43 + sin(a * 2.996) * 0.21
		var envelope: float = minf(age / 0.009, 1.0) * exp(-age * 9.0) \
				* minf((BEAT - age) / 0.015, 1.0)
		data.encode_s16(i * 2, roundi(tanh((string + fifth) * 1.8) * envelope * 13000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream
