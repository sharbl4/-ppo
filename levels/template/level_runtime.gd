extends Node2D

## Хост динамического JSON-уровня. Сцену переключает UiRouter; этот узел лишь
## собирает LevelData в дочернюю сцену и сохраняет исходный level_path.

var level_path: String = ""


func _enter_tree() -> void:
	level_path = LevelEditorRuntime.runtime_path


func _ready() -> void:
	var level: Node2D = LevelEditorRuntime.build_runtime_level()
	if level == null:
		push_error("RuntimeLevel: не удалось собрать " + level_path)
		if LevelEditorRuntime.is_playtest:
			LevelEditorRuntime.cancel_playtest()
		else:
			GameState.go_to_scene("res://ui/menus/my_levels.tscn")
		return
	add_child(level)
