extends Area2D

# Яма: герой, попавший сюда, теряет жизнь


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.hurt()
