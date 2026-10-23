extends CanvasLayer

# Сердечки по порядку: первое, второе, третье
@onready var hearts: Array[Node] = $Margin/VBox/Hearts.get_children()
@onready var score_label: Label = $Margin/VBox/ScoreLabel


func _ready() -> void:
	GameState.lives_changed.connect(_on_lives_changed)
	GameState.score_changed.connect(_on_score_changed)
	# Сразу показываем текущие значения
	_on_lives_changed(GameState.lives)
	_on_score_changed(GameState.score)


func _on_lives_changed(lives: int) -> void:
	for i in hearts.size():
		# Потерянные сердечки делаем тусклыми
		if i < lives:
			hearts[i].modulate = Color(1, 1, 1, 1)
		else:
			hearts[i].modulate = Color(1, 1, 1, 0.25)


func _on_score_changed(score: int) -> void:
	score_label.text = "Счёт: %d" % score
