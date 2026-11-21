extends OptionButton

## Выбор из списка со звуками интерфейса, в том числе на паузе.
func _ready() -> void:
	pressed.connect(_on_pressed)
	item_selected.connect(_on_item_selected)


func _on_pressed() -> void:
	Sfx.play(UiTokens.SOUND_PRESS)


func _on_item_selected(_index: int) -> void:
	Sfx.play(UiTokens.SOUND_PRESS)
