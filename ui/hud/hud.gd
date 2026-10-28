extends CanvasLayer

## Бонус скоро кончится: последние столько настоящих секунд отсчёт красный

const BONUS_WARNING_SECONDS: float = 1.5
const WARNING_COLOR: Color = Color(1.0, 0.3, 0.25)

# Сердечки по порядку: первое, второе, третье
@onready var _hearts: Array[Node] = $Margin/VBox/Hearts.get_children()
@onready var score_label: Label = $Margin/VBox/ScoreLabel
# Жетоны за уровень (значок «М» и число)
@onready var _tokens_label: Label = $Margin/VBox/Tokens/CountLabel
# Таймер прохождения уровня, сверху по центру
@onready var _level_time_label: Label = $LevelTime
# Кнопка паузы в правом верхнем углу: видно 32×32, касание ловится в 48×48
@onready var _pause_button: Button = $PauseButton
# Строки бонусов (значок + обратный отсчёт): имя бонуса -> строка.
# Новый бонус: добавь строку в сцену и запись сюда
@onready var _bonus_rows: Dictionary[StringName, Control] = {
	&"glide": $Margin/VBox/GlideBonus,
	&"coffee": $Margin/VBox/CoffeeBonus,
}


func _ready() -> void:
	GameState.lives_changed.connect(_on_lives_changed)
	GameState.score_changed.connect(_on_score_changed)
	GameState.tokens_changed.connect(_on_tokens_changed)
	GameState.bonus_started.connect(_on_bonus_started)
	GameState.bonus_ended.connect(_on_bonus_ended)
	_pause_button.pressed.connect(GameState.pause_game)
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	# Сразу показываем текущие значения
	_on_lives_changed(GameState.lives)
	_on_score_changed(GameState.score)
	_on_tokens_changed(GameState.level_tokens)
	for id: StringName in _bonus_rows:
		_bonus_rows[id].visible = GameState.has_bonus(id)


## Обновляем таймер уровня и, пока бонусы идут, их отсчёт.
## Бонус считается в игровых секундах, а показываем настоящие:
## при ускоренной игре (time_scale > 1) их меньше
func _process(_delta: float) -> void:
	_level_time_label.text = GameState.format_time(GameState.level_time)
	for id: StringName in _bonus_rows:
		var row: Control = _bonus_rows[id]
		if row.visible:
			var time_label: Label = row.get_node("TimeLabel")
			var seconds: float = GameState.get_bonus_time(id) / Engine.time_scale
			time_label.text = "%.1f" % seconds
			time_label.modulate = WARNING_COLOR if seconds < BONUS_WARNING_SECONDS else Color.WHITE


## Таймер прохождения можно спрятать в настройках (сам он идёт дальше)
func _on_settings_changed() -> void:
	_level_time_label.visible = Settings.show_timer


func _on_lives_changed(lives: int) -> void:
	for i in _hearts.size():
		# Потерянные сердечки делаем тусклыми
		if i < lives:
			_hearts[i].modulate = Color(1, 1, 1, 1)
		else:
			_hearts[i].modulate = Color(1, 1, 1, 0.25)


func _on_score_changed(score: int) -> void:
	score_label.text = "Счёт: %d" % score


func _on_tokens_changed(level_tokens: int) -> void:
	_tokens_label.text = str(level_tokens)


func _on_bonus_started(id: StringName, _duration: float) -> void:
	if _bonus_rows.has(id):
		_bonus_rows[id].visible = true


func _on_bonus_ended(id: StringName) -> void:
	if _bonus_rows.has(id):
		_bonus_rows[id].visible = false
