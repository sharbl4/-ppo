class_name Player
extends CharacterBody2D

## Скорость бега, пикселей в секунду
@export var speed: float = 120.0
## Начальная скорость прыжка (минус — вверх)
@export var jump_velocity: float = -320.0
## Гравитация, пикселей в секунду за секунду
@export var gravity: float = 980.0


func _physics_process(delta: float) -> void:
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
