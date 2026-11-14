extends Area2D

## Финиш уровня: герой касается — экран итогов уровня, а с него — следующий
## уровень (или финал, если уровень последний)

const LEVEL_COMPLETE: String = "res://ui/screens/level_complete.tscn"

## Герой коснулся финиша.
signal reached

## Следующий уровень — только чтобы переопределить порядок. Пусто (обычно) —
## следующий основной по списку Levels.LIST, а после последнего — финал
@export_file("*.tscn") var next_level: String = ""
## У границы районов продолжить сразу под шторкой перехода.
@export var continue_directly: bool = false

# Чтобы финиш не сработал дважды
var finished: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if finished:
		return
	if body is Player:
		finished = true
		reached.emit()
		Sfx.play(&"finish")
		if LevelEditorRuntime.is_playtest:
			LevelEditorRuntime.finish_playtest()
			return
		# Ключ рекорда — источник уровня (путь .tscn или .json)
		GameState.finish_level(GameState.current_level_path)
		var next: String = next_level
		if next == "":
			next = Levels.next_main(GameState.current_level_path)
		GameState.last_next_level = next
		# Отладочная скорость держится до следующего уровня (change_level откладывает
		# переход, чтобы не менять сцену посреди физики)
		GameState.change_level(next if continue_directly and not next.is_empty() else LEVEL_COMPLETE)
