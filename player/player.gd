class_name Player
extends CharacterBody2D

## Скорость бега, пикселей в секунду
@export var speed: float = 120.0
## Начальная скорость прыжка (минус — вверх)
@export var jump_velocity: float = -320.0
## Гравитация, пикселей в секунду за секунду
@export var gravity: float = 980.0
## Если герой упал ниже этой высоты — это как яма
@export var fall_limit_y: float = 600.0

# Точка старта, куда герой возвращается после потери жизни
var start_position: Vector2


func _ready() -> void:
	start_position = global_position


func _physics_process(delta: float) -> void:
	# Упал за нижнюю границу уровня
	if global_position.y > fall_limit_y:
		hurt()
		return


	# Падаем, пока не стоим на земле
	if not is_on_floor():
		velocity.y += gravity * delta

	# Прыжок только с земли
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	# -1 влево, 1 вправо, 0 стоим
	var direction: float = Input.get_axis("move_left", "move_right")
	velocity.x = direction * speed

	move_and_slide()


## Герой теряет жизнь и возвращается на старт
func hurt() -> void:
	GameState.lose_life()
	respawn()


## Вернуть героя в точку старта
func respawn() -> void:
	global_position = start_position
	velocity = Vector2.ZERO
