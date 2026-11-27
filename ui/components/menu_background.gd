@tool
class_name MenuBackground
extends Control

## Живой фон экранов меню: светлое небо с солнцем, облака и два слоя силуэтов города
## (дальние бледнее и медленнее — параллакс), снизу полоса земли. Всё из токенов,
## рисуется кодом. Слои плывут по времени с запуска игры, а не с открытия экрана —
## при переходе между экранами фон не прыгает. «Меньше анимаций» — фон стоит.
## Касаний не ловит; кладётся первым ребёнком экрана во весь экран.

## Ширина повторяющегося куска города и облаков, px
const TILE: float = 480.0
const CLOUD_TILE: float = 720.0
## Сколько домов в куске: дальних и ближних
const FAR_COUNT: int = 14
const NEAR_COUNT: int = 10
## Высота домов: доля высоты экрана (от и до)
const FAR_HEIGHT: Vector2 = Vector2(0.18, 0.42)
const NEAR_HEIGHT: Vector2 = Vector2(0.1, 0.28)
## Солнце: где (доли экрана) и радиус, px
const SUN_POSITION: Vector2 = Vector2(0.82, 0.2)
const SUN_RADIUS: float = 26.0
const SUN_ALPHA: float = 0.35
## Облака: x в куске, y — доля экрана, размер (радиус средней «шапки»), px
const CLOUDS: Array[Vector3] = [Vector3(60, 0.12, 14), Vector3(330, 0.26, 10), Vector3(560, 0.08, 12)]
## Ширина дома — доля шага между домами (от и до), разброс начала дома — тоже доля шага
const BUILDING_WIDTH: Vector2 = Vector2(0.7, 1.1)
const BUILDING_JITTER: float = 0.3
## Облако — три круга: (сдвиг x, сдвиг y в радиусах шапки, радиус — доля шапки)
const CLOUD_PARTS: Array[Vector3] = [Vector3(0.0, 0.0, 1.0), Vector3(-1.1, 0.35, 0.7), Vector3(1.1, 0.35, 0.75)]
## Зерно случайных домов: город всегда один и тот же
const SEED: int = 55

## Двигаться ли (false — неподвижный фон)
@export var moving: bool = true

var _far: Array[Rect2] = []
var _near: Array[Rect2] = []
var _sky: GradientTexture2D
var _cloud_layer: Node2D
var _far_layer: Node2D
var _near_layer: Node2D
var _ground_layer: Node2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	_far = _make_buildings(random, FAR_COUNT, FAR_HEIGHT)
	_near = _make_buildings(random, NEAR_COUNT, NEAR_HEIGHT)
	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray([UiTokens.SURFACE, UiTokens.PRIMARY_LIGHT])
	_sky = GradientTexture2D.new()
	_sky.gradient = gradient
	_sky.fill_from = Vector2(0.5, 0.0)
	_sky.fill_to = Vector2(0.5, 1.0)


func _ready() -> void:
	_cloud_layer = _make_layer(_draw_clouds)
	_far_layer = _make_layer(_draw_city.bind(_far, UiTokens.with_alpha(UiTokens.PRIMARY, UiTokens.BACKGROUND_FAR_ALPHA)))
	_near_layer = _make_layer(_draw_city.bind(_near, UiTokens.with_alpha(UiTokens.PRIMARY_DARK, UiTokens.BACKGROUND_NEAR_ALPHA)))
	_ground_layer = _make_layer(_draw_ground)
	resized.connect(_resize_layers)
	if not Engine.is_editor_hint():
		var settings := get_node("/root/Settings")
		settings.graphics_changed.connect(_sync_motion)
		settings.changed.connect(_sync_motion)
		visibility_changed.connect(_sync_motion)
	_sync_motion()


func _make_layer(paint: Callable) -> Node2D:
	var layer: Node2D = Node2D.new()
	add_child(layer, false, Node.INTERNAL_MODE_BACK)
	layer.draw.connect(paint.bind(layer))
	return layer


func _resize_layers() -> void:
	queue_redraw()
	for layer: Node2D in [_cloud_layer, _far_layer, _near_layer, _ground_layer]:
		layer.queue_redraw()


func _sync_motion() -> void:
	var animate := is_visible_in_tree() and elapsed() > 0.0
	set_process(animate)
	_position_layers(elapsed() if animate else 0.0)


func _process(_delta: float) -> void:
	_position_layers(elapsed())


func _position_layers(time: float) -> void:
	_cloud_layer.position.x = -fmod(time * UiTokens.BACKGROUND_SPEED_CLOUDS, CLOUD_TILE)
	_far_layer.position.x = -fmod(time * UiTokens.BACKGROUND_SPEED_FAR, TILE)
	_near_layer.position.x = -fmod(time * UiTokens.BACKGROUND_SPEED_NEAR, TILE)


## Сколько секунд фон уже плывёт (общее для всех экранов; стоит — 0)
func elapsed() -> float:
	if not moving or Engine.is_editor_hint() or UiMotion.reduced() or not get_node("/root/Settings").background_animations:
		return 0.0
	return Time.get_ticks_msec() / 1000.0


func _draw() -> void:
	draw_texture_rect(_sky, Rect2(Vector2.ZERO, size), false)
	draw_circle(size * SUN_POSITION, SUN_RADIUS, UiTokens.with_alpha(UiTokens.GOLD, SUN_ALPHA), true, -1.0, true)


func _draw_ground(layer: Node2D) -> void:
	var ground_y: float = size.y - UiTokens.BACKGROUND_GROUND
	layer.draw_rect(Rect2(0.0, ground_y, size.x, UiTokens.BACKGROUND_GROUND), UiTokens.PRIMARY)
	layer.draw_rect(Rect2(0.0, ground_y, size.x, UiTokens.OUTLINE), UiTokens.PRIMARY_DARK)


## Дома куска: x и ширина в пикселях куска, высота — доля экрана (в y)
func _make_buildings(random: RandomNumberGenerator, count: int, heights: Vector2) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var step: float = TILE / count
	for i: int in count:
		var width: float = step * random.randf_range(BUILDING_WIDTH.x, BUILDING_WIDTH.y)
		var x: float = i * step + random.randf_range(0.0, step * BUILDING_JITTER)
		result.append(Rect2(x, 0.0, width, random.randf_range(heights.x, heights.y)))
	return result


## Запас в один кусок заполняет правый край при движении слоя.
func _draw_city(layer: Node2D, buildings: Array[Rect2], color: Color) -> void:
	var ground_y: float = size.y - UiTokens.BACKGROUND_GROUND
	var shift: float = 0.0
	while shift < size.x + TILE:
		for building: Rect2 in buildings:
			var height: float = building.size.y * size.y
			layer.draw_rect(Rect2(shift + building.position.x, ground_y - height, building.size.x, height), color)
		shift += TILE


func _draw_clouds(layer: Node2D) -> void:
	var shift: float = 0.0
	while shift < size.x + CLOUD_TILE:
		for cloud: Vector3 in CLOUDS:
			var center: Vector2 = Vector2(shift + cloud.x, cloud.y * size.y)
			var radius: float = cloud.z
			for part: Vector3 in CLOUD_PARTS:
				layer.draw_circle(center + Vector2(part.x, part.y) * radius, radius * part.z, UiTokens.WHITE,
						true, -1.0, true)
		shift += CLOUD_TILE
