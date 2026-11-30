extends Node2D

## Общий скрипт уровня (стоит на корне level_template.tscn).
## Сам считает границы камеры и высоту падения по нарисованной земле (Ground),
## поэтому подбирать их руками не нужно.

## Высота экрана, если в настройках проекта её нет
const DEFAULT_SCREEN_HEIGHT: float = 360.0
const HUD_SCRIPT: GDScript = preload("res://ui/hud/hud.gd")
const FINISH_SCRIPT: GDScript = preload("res://objects/finish/finish.gd")

## Сколько неба оставить над самой высокой землёй, пикселей
@export var sky_height: float = 128.0
## На сколько ниже земли герой должен упасть, чтобы потерять жизнь
@export var fall_margin: float = 64.0
## Фоновая музыка уровня (.ogg с включённым Loop, см. assets/sounds/README.md).
## Пусто — тишина
@export var music: AudioStream

## Источник уровня: путь .tscn или .json — ключ рекорда, «Заново», следующий уровень.
## Пусто — путь сцены (scene_file_path); уровень, собранный из JSON (LevelBuilder),
## получает путь своего файла
var level_path: String = ""
# Плеер музыки на шине Music. Стоит на паузе вместе с уровнем, при «Заново» — сначала
var music_player: AudioStreamPlayer

@onready var ground: TileMapLayer = $Ground
@onready var player: Player = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var ground_backdrop: ColorRect = $Background/Sky/GroundBackdrop
@onready var _hud: HUD_SCRIPT = $HUD


## Уровень встаёт в дерево раньше своих объектов: финиш уже знает, какой это уровень
func _enter_tree() -> void:
	if level_path == "":
		level_path = scene_file_path
	GameState.current_level_path = level_path


func _ready() -> void:
	AuroraPerformance.setup_world(self, $Background/Sky)
	Settings.changed.connect(_update_ground_backdrop)
	get_viewport().size_changed.connect(_update_ground_backdrop)
	_update_ground_backdrop()
	# Темп игры: всё в уровне идёт в game_speed раз быстрее
	Engine.time_scale = GameState.game_speed
	# Таймер прохождения — с нуля (и при «Заново»: сцена загружается снова)
	GameState.start_timer()
	for finish: FINISH_SCRIPT in get_tree().get_nodes_in_group(&"level_finish"):
		if is_ancestor_of(finish):
			_hud.track_level_progress(player, finish.global_position.x)
			finish.reached.connect(_hud.complete_level_progress)
			break
	if music != null:
		music_player = AudioStreamPlayer.new()
		music_player.name = "Music"
		music_player.bus = &"Music"
		music_player.stream = music
		add_child(music_player)
		music_player.play()
	# Тайлы получают коллизии с задержкой, и в первом физическом кадре
	# голубь, самокат и турист не нашли бы землю под собой. Строим сразу
	ground.update_internals()
	var bounds: Rect2 = _get_ground_bounds()
	if bounds.size == Vector2.ZERO:
		push_warning("На уровне не нарисована земля (Ground)")
		return
	# Если уровень ниже экрана — всё равно показываем экран целиком, а не пустоту под землёй
	var screen_height: float = ProjectSettings.get_setting("display/window/size/viewport_height", DEFAULT_SCREEN_HEIGHT)
	var top: int = floori(minf(bounds.position.y - sky_height, bounds.end.y - screen_height))
	camera.frame_world(Rect2i(floori(bounds.position.x), top, ceili(bounds.size.x), ceili(bounds.end.y) - top))
	player.fall_limit_y = bounds.end.y + fall_margin


## Подложка доходит до верхнего края сенсорных кнопок даже при их максимальном
## размере. Это только фон: коллизии и высота игрового пола не меняются.
func _update_ground_backdrop() -> void:
	var safe_bottom: float = SafeArea.viewport_insets(get_viewport()).w
	var controls_height: float = (UiTokens.TOUCH_MARGIN + UiTokens.TOUCH_HEIGHT
			+ UiTokens.TOUCH_BACKDROP_EXTRA) * Settings.touch_scale * UiTokens.TOUCH_SCALE_BOOST + safe_bottom
	ground_backdrop.offset_top = -controls_height
	ground_backdrop.color = UiTokens.GRAPHITE_LIGHT


## Ушли с уровня (меню, экран победы, перезапуск) — там обычная скорость и таймер стоит
func _exit_tree() -> void:
	Engine.time_scale = 1.0
	GameState.stop_timer()


## Прямоугольник нарисованной земли в координатах уровня
func _get_ground_bounds() -> Rect2:
	var used: Rect2i = ground.get_used_rect()
	if used.size == Vector2i.ZERO:
		return Rect2()
	var tile: Vector2 = Vector2(ground.tile_set.tile_size)
	var top_left: Vector2 = ground.position + Vector2(used.position) * tile
	return Rect2(top_left, Vector2(used.size) * tile)
