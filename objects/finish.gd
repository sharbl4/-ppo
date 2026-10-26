extends Area2D

# Финиш уровня: герой касается — переходим на следующий уровень или экран победы

## Путь к следующему уровню. Пусто — значит, это последний уровень
@export_file("*.tscn") var next_level: String = ""
## Куда идём, если следующего уровня нет
@export_file("*.tscn") var win_screen: String = "res://ui/win_screen.tscn"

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
		var target: String = next_level
		if target == "":
			target = win_screen
		# Откладываем переход, чтобы не менять сцену посреди физики
		get_tree().change_scene_to_file.call_deferred(target)
