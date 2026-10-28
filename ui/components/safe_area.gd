class_name SafeArea
extends RefCounted

## Безопасная область экрана (вырез камеры, скруглённые углы, жестовая полоска),
## переведённая из пикселей окна в координаты viewport.
## - SafeArea.viewport_insets(viewport) — отступы слева, сверху, справа и снизу (Vector4),
##   округлены вверх до целого пикселя.
## - SafeArea.watch(узел, функция) — функция зовётся сразу, при изменении размера окна
##   и (на телефоне) раз в MOBILE_POLL_INTERVAL, если отступы поменялись: поворот на 180°
##   переносит вырез на другую сторону, а размер окна тот же. Функция должна быть
##   повторяемой: ставить отступы, а не создавать узлы.
## - На ПК отступов нет: там «безопасная область» — рабочий стол без панели задач
##   (она совпадает с screen_get_usable_rect), а не вырез.
## - Проверить вырез на ПК (отладочная сборка): запуск с `-- --safe-area=24,0,24,12`.

## Как часто перепроверять отступы на телефоне, секунд
const MOBILE_POLL_INTERVAL: float = 0.5
## Аргумент запуска для имитации выреза (отступы в px viewport через запятую)
const SIMULATE_ARG: String = "--safe-area="

## Имитация выреза (px viewport): не ноль — вместо настоящих отступов (тесты, проверка на ПК)
static var simulated: Vector4 = _simulated_from_args()
## Перепроверять отступы по таймеру (по умолчанию — только на телефоне)
static var polling: bool = OS.has_feature("mobile")


## Отступы слева, сверху, справа и снизу в px viewport; API платформы недоступен — нули
static func viewport_insets(viewport: Viewport) -> Vector4:
	if simulated != Vector4.ZERO:
		return simulated
	if viewport == null or DisplayServer.get_name() == "headless":
		return Vector4.ZERO
	var window_size: Vector2i = DisplayServer.window_get_size()
	var window_rect: Rect2i = Rect2i(DisplayServer.window_get_position(), window_size)
	# На телефоне безопасной области верим всегда; на остальных — только если она
	# не совпадает с рабочей областью (иначе это панель задач, а не вырез)
	var usable_rect: Rect2i = Rect2i() if OS.has_feature("mobile") else DisplayServer.screen_get_usable_rect()
	return insets_for_rect(DisplayServer.get_display_safe_area(), window_rect,
			viewport.get_visible_rect().size, usable_rect)


## Отступы по прямоугольникам (вынесено, чтобы проверять вырезы без устройства).
## usable_rect — рабочая область экрана: совпадает с safe_rect — выреза нет (ПК), нули
static func insets_for_rect(safe_rect: Rect2i, window_rect: Rect2i, logical_size: Vector2,
		usable_rect: Rect2i = Rect2i()) -> Vector4:
	if safe_rect == usable_rect:
		return Vector4.ZERO
	if window_rect.size.x <= 0 or window_rect.size.y <= 0 \
			or logical_size.x <= 0.0 or logical_size.y <= 0.0:
		return Vector4.ZERO
	var left: int = maxi(window_rect.position.x, safe_rect.position.x)
	var top: int = maxi(window_rect.position.y, safe_rect.position.y)
	var right: int = mini(window_rect.end.x, safe_rect.end.x)
	var bottom: int = mini(window_rect.end.y, safe_rect.end.y)
	if right <= left or bottom <= top:
		return Vector4.ZERO
	var scale_x: float = logical_size.x / float(window_rect.size.x)
	var scale_y: float = logical_size.y / float(window_rect.size.y)
	return Vector4(
			_round_up((left - window_rect.position.x) * scale_x),
			_round_up((top - window_rect.position.y) * scale_y),
			_round_up((window_rect.end.x - right) * scale_x),
			_round_up((window_rect.end.y - bottom) * scale_y))


## Звать callback (без аргументов) сразу и всякий раз, когда отступы могут поменяться.
## Наблюдатель — внутренний ребёнок узла: уходит вместе с ним, работает и на паузе
static func watch(node: Node, callback: Callable) -> void:
	node.add_child(Watcher.new(callback), false, Node.INTERNAL_MODE_BACK)


# Вверх до целого пикселя, но без хвоста от деления (24.0000001 — это 24, а не 25)
static func _round_up(value: float) -> float:
	return ceilf(snappedf(value, 0.001))


static func _simulated_from_args() -> Vector4:
	if not OS.is_debug_build():
		return Vector4.ZERO
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(SIMULATE_ARG):
			var parts: PackedFloat64Array = arg.trim_prefix(SIMULATE_ARG).split_floats(",")
			if parts.size() == 4:
				return Vector4(parts[0], parts[1], parts[2], parts[3])
	return Vector4.ZERO


## Наблюдатель за отступами одного узла (см. watch)
class Watcher extends Node:
	var _callback: Callable
	var _last: Vector4 = Vector4(-1.0, -1.0, -1.0, -1.0)

	func _init(callback: Callable) -> void:
		_callback = callback
		name = &"SafeAreaWatcher"
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		get_viewport().size_changed.connect(_on_size_changed)
		if SafeArea.polling:
			var timer: Timer = Timer.new()
			timer.wait_time = SafeArea.MOBILE_POLL_INTERVAL
			timer.ignore_time_scale = true
			timer.autostart = true
			timer.timeout.connect(check)
			add_child(timer)
		_on_size_changed()

	## Отступы поменялись — позвать callback
	func check() -> void:
		var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
		if insets != _last:
			_last = insets
			_callback.call()

	# Новый размер окна — раскладку пересчитать всегда, даже если отступы те же
	func _on_size_changed() -> void:
		_last = SafeArea.viewport_insets(get_viewport())
		_callback.call()
