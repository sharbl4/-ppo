extends Area2D

# Финиш уровня: герой касается — экран итогов уровня, а с него — следующий
# уровень (или финал, если уровень последний)

## Путь к следующему уровню. Пусто — значит, это последний уровень
@export_file("*.tscn") var next_level: String = ""

const LEVEL_COMPLETE: String = "res://ui/level_complete.tscn"

# Чтобы финиш не сработал дважды
var finished: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if finished:
		return
	if body is Player:
		finished = true
		Sfx.play(&"finish")
		# Ключ рекорда — путь сцены уровня
		GameState.finish_level(get_tree().current_scene.scene_file_path)
		GameState.last_next_level = next_level
		# Отладочная скорость держится до следующего уровня (change_level откладывает
		# переход, чтобы не менять сцену посреди физики)
		GameState.change_level(LEVEL_COMPLETE)
