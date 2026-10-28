extends MenuScreen

## Экран победы (финал): вся игра пройдена. На живом фоне золотой кубок, GD-надпись
## и карточка: общий счёт, общее время прохождения всех уровней и жетоны в кошельке.
## Кубок, надпись, карточка и кнопки появляются лесенкой, сверху сыплется конфетти
## («Меньше анимаций» — без пружин и конфетти). Итоги последнего уровня — на экране
## итогов (level_complete) перед этим экраном. Позже перед ним встанет финальная сцена.
## «Играть заново» — с первого основного уровня, «В меню»; Escape и «назад» — в меню.

var _tween: Tween

@onready var score_label: Label = %ScoreLabel
@onready var time_label: Label = %TimeLabel
@onready var wallet_label: Label = %WalletLabel
@onready var restart_button: GameButton = %RestartButton
@onready var menu_button: GameButton = %MenuButton
@onready var _layout: VBoxContainer = %Layout
@onready var _trophy: TextureRect = %Trophy
@onready var _confetti: Confetti = %Confetti
@onready var _margin: MarginContainer = $Margin


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	_layout.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	(%Stats as VBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	(%Buttons as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_trophy.texture = load(UiTokens.ICON_DIR + "trophy.svg")
	_trophy.custom_minimum_size = Vector2.ONE * UiTokens.ICON_SIZE * 2.0
	_trophy.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_trophy.modulate = UiTokens.GOLD_DARK
	score_label.text = "Общий счёт: %d" % GameState.score
	time_label.text = "Общее время: " + GameState.format_time(GameState.run_time)
	wallet_label.text = "Жетонов метро: %d" % Progress.wallet_tokens
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(go_back)
	restart_button.grab_focus()
	_appear.call_deferred()


## Лесенка сверху вниз и конфетти
func _appear() -> void:
	_tween = UiMotion.restart(self, _tween).set_parallel(true)
	UiMotion.pop_in_each(_tween, _layout.get_children(), UiTokens.STAGGER)
	_confetti.burst()


func _on_restart_pressed() -> void:
	GameState.reset_game()
	GameState.go_to_scene(Levels.first_main())
