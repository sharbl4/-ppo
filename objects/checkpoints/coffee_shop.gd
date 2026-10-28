extends Area2D

## Кофейня — чекпоинт. Герой проходит мимо — вывеска загорается,
## и после ямы герой появляется здесь (в точке SpawnPoint), а не на старте.
## Срабатывает один раз: проход назад мимо старой кофейни чекпоинт не меняет.

## Цвет окна, когда кофейня зажжена
@export var lit_window_color: Color = Color(1.0, 0.85, 0.4, 1.0)
## Цвет окна, пока кофейня тёмная
@export var dark_window_color: Color = Color(0.2, 0.22, 0.3, 1.0)
## Скорость, с которой поднимается пар
@export var steam_speed: float = 3.0
## На сколько пикселей поднимается пар, пока тает
@export var steam_rise: float = 4.0

var time: float = 0.0

# Кофейня уже зажжена
var _active: bool = false
# Где пар стоит в сцене (от этой точки он поднимается)
var _steam_start_y: float = 0.0

@onready var _sign_label: Label = $Sign/Label
@onready var window: Polygon2D = $Window
@onready var steam: Node2D = $Steam
@onready var _spawn_point: Marker2D = $SpawnPoint


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_steam_start_y = steam.position.y
	_set_lit(false)


## Пар над чашкой поднимается и тает
func _process(delta: float) -> void:
	if not _active:
		return
	time += delta
	var phase: float = fmod(time * steam_speed, 1.0)
	steam.position.y = _steam_start_y - phase * steam_rise
	steam.modulate.a = 1.0 - phase


func _on_body_entered(body: Node2D) -> void:
	if _active:
		return
	if body is Player:
		_active = true
		_set_lit(true)
		Sfx.play(&"checkpoint")
		Progress.mark_done(&"checkpoint")
		GameState.set_checkpoint(_spawn_point.global_position)


## Зажечь или погасить вывеску, окно и пар
func _set_lit(lit: bool) -> void:
	steam.visible = lit
	if lit:
		_sign_label.modulate = Color(1, 1, 1, 1)
		window.color = lit_window_color
	else:
		_sign_label.modulate = Color(0.5, 0.5, 0.5, 1)
		window.color = dark_window_color
