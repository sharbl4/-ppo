extends Node2D

# Общий скрипт уровня (стоит на корне level_template.tscn).
# Сам считает границы камеры и высоту падения по нарисованной земле (Ground),
# поэтому подбирать их руками не нужно.

## Сколько неба оставить над самой высокой землёй, пикселей
@export var sky_height: float = 128.0
## На сколько ниже земли герой должен упасть, чтобы потерять жизнь
@export var fall_margin: float = 64.0

@onready var ground: TileMapLayer = $Ground
@onready var player: Player = $Player
@onready var camera: Camera2D = $Player/Camera2D


func _ready() -> void:
	# Темп игры: всё в уровне идёт в game_speed раз быстрее
	Engine.time_scale = GameState.game_speed
	# Таймер прохождения — с нуля (и при «Заново»: сцена загружается снова)
	GameState.start_timer()
	# Тайлы получают коллизии с задержкой, и в первом физическом кадре
	# голубь, самокат и турист не нашли бы землю под собой. Строим сразу
	ground.update_internals()
	var bounds: Rect2 = get_ground_bounds()
	if bounds.size == Vector2.ZERO:
		push_warning("На уровне не нарисована земля (Ground)")
		return
	camera.limit_left = int(bounds.position.x)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)
	# Если уровень ниже экрана — всё равно показываем экран целиком, а не пустоту под землёй
	var screen_height: float = ProjectSettings.get_setting("display/window/size/viewport_height", 360)
	camera.limit_top = int(minf(bounds.position.y - sky_height, bounds.end.y - screen_height))
	player.fall_limit_y = bounds.end.y + fall_margin


## Ушли с уровня (меню, экран победы, перезапуск) — там обычная скорость и таймер стоит
func _exit_tree() -> void:
	Engine.time_scale = 1.0
	GameState.stop_timer()


## Прямоугольник нарисованной земли в координатах уровня
func get_ground_bounds() -> Rect2:
	var used: Rect2i = ground.get_used_rect()
	if used.size == Vector2i.ZERO:
		return Rect2()
	var tile: Vector2 = Vector2(ground.tile_set.tile_size)
	var top_left: Vector2 = ground.position + Vector2(used.position) * tile
	return Rect2(top_left, Vector2(used.size) * tile)
