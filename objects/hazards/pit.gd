extends Area2D

## Яма: герой, попавший сюда, теряет жизнь

## Размер ямы в пикселях
@export var size: Vector2 = Vector2(64.0, 32.0)


func _ready() -> void:
	# У каждой ямы своя форма (local to scene), так что размер не влияет на другие
	$CollisionShape2D.shape.size = size
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.hurt()
