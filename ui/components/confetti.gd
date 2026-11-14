class_name Confetti
extends Control

## Конфетти поверх экрана (рекорд, финал): burst() — бумажки цветов палитры вылетают
## из-за верхнего края, кружатся и падают (CONFETTI_GRAVITY), гаснут к концу жизни
## (CONFETTI_LIFE). Касаний не ловит. «Меньше анимаций» — конфетти нет.

## Цвета бумажек — из палитры
const COLORS: Array[Color] = [UiTokens.FORTRESS_RED, UiTokens.RED_LIGHT, UiTokens.IRTYSH_BLUE,
		UiTokens.STEPPE_GOLD, UiTokens.WARNING]
## Разлёт: начальная скорость вбок и вниз, px/с, и скорость вращения, рад/с
const SPREAD_X: float = 90.0
const SPEED_Y: Vector2 = Vector2(30.0, 160.0)
const SPIN: float = 8.0
## Сколько последних секунд жизни бумажка гаснет
const FADE_TIME: float = 0.5

# Бумажки: позиция, скорость, угол, скорость вращения, цвет, сколько ещё живёт
var _pieces: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## Выпустить amount бумажек вдоль верхнего края
func burst(amount: int = UiTokens.CONFETTI_COUNT) -> void:
	if UiMotion.reduced():
		return
	for i: int in amount:
		_pieces.append({
			"position": Vector2(randf() * size.x, -randf() * size.y * 0.3),
			"velocity": Vector2(randf_range(-SPREAD_X, SPREAD_X), randf_range(SPEED_Y.x, SPEED_Y.y)),
			"angle": randf() * TAU,
			"spin": randf_range(-SPIN, SPIN),
			"color": COLORS.pick_random(),
			"life": UiTokens.CONFETTI_LIFE * randf_range(0.7, 1.0),
		})
	set_process(true)


## Сколько бумажек ещё летит
func count() -> int:
	return _pieces.size()


func _process(delta: float) -> void:
	for piece: Dictionary in _pieces:
		piece["velocity"].y += UiTokens.CONFETTI_GRAVITY * delta
		piece["position"] += piece["velocity"] * delta
		piece["angle"] += piece["spin"] * delta
		piece["life"] -= delta
	_pieces = _pieces.filter(func(piece: Dictionary) -> bool: return piece["life"] > 0.0)
	if _pieces.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var half: Vector2 = UiTokens.CONFETTI_SIZE / 2.0
	for piece: Dictionary in _pieces:
		var color: Color = piece["color"]
		color.a = clampf(piece["life"] / FADE_TIME, 0.0, 1.0)
		draw_set_transform(piece["position"], piece["angle"])
		draw_rect(Rect2(-half, UiTokens.CONFETTI_SIZE), color)
	draw_set_transform(Vector2.ZERO)
