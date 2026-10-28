extends CanvasLayer

## Экран проигрыша: появляется поверх уровня, когда кончились жизни. Затемнение
## и карточка: красное сердце, «Омск не отпустил», счёт за попытку, сколько жетонов
## сгорит, «Заново» и «В меню». Карточка появляется пружиной, строки — лесенкой
## («Меньше анимаций» — только проявляются).
## Работает на паузе (process_mode = When Paused), остальная игра стоит.

## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/menus/main_menu.tscn"

var _tween: Tween

@onready var score_label: Label = %ScoreLabel
@onready var _lost_tokens_label: Label = %LostTokensLabel
@onready var restart_button: GameButton = %RestartButton
@onready var menu_button: GameButton = %MenuButton
@onready var _root: Control = $Root
@onready var _center: Control = $Root/Center
@onready var _backdrop: ColorRect = %Backdrop
@onready var _card: PanelContainer = %Card
@onready var _lines: VBoxContainer = %Lines
@onready var _heart: TextureRect = %Heart


func _ready() -> void:
	visible = false
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_backdrop.color = UiTokens.OVERLAY
	_lines.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	(%Buttons as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_heart.texture = load(UiTokens.ICON_DIR + "heart.svg")
	_heart.custom_minimum_size = Vector2.ONE * UiTokens.ICON_SIZE * 2.0
	_heart.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_heart.modulate = UiTokens.DANGER
	GameState.game_over.connect(_on_game_over)
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)


func _apply_safe_area() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	_center.offset_left = insets.x
	_center.offset_top = insets.y
	_center.offset_right = -insets.z
	_center.offset_bottom = -insets.w


## Рамка фокуса — только после клавиатуры (общая логика в MenuScreen)
func _input(event: InputEvent) -> void:
	if visible and MenuScreen.note_input(event):
		MenuScreen.apply_focus_frame(_root)


func _on_game_over() -> void:
	MenuScreen.apply_focus_frame(_root)
	# Счёт ещё не откачен: показываем, сколько набрано за попытку
	score_label.text = "Счёт: %d" % GameState.score
	# Жетоны за попытку сгорят при перезапуске. Нет жетонов — строку прячем
	_lost_tokens_label.text = "Потеряно жетонов: %d" % GameState.level_tokens
	_lost_tokens_label.visible = GameState.level_tokens > 0
	visible = true
	restart_button.grab_focus()
	_appear.call_deferred()


## Затемнение проявляется, карточка — пружиной, строки в ней — лесенкой
func _appear() -> void:
	_tween = UiMotion.restart(self, _tween).set_parallel(true)
	_backdrop.modulate.a = 0.0
	UiMotion.ease_property(_tween, _backdrop, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_NORMAL), UiTokens.EASE_APPEAR)
	UiMotion.pop_in(_tween, _card, 0.0)
	UiMotion.pop_in_each(_tween, _lines.get_children(), UiTokens.STAGGER)


func _on_restart_pressed() -> void:
	GameState.restart_level()


func _on_menu_pressed() -> void:
	if LevelEditorRuntime.is_playtest:
		LevelEditorRuntime.cancel_playtest()
	else:
		GameState.go_to_scene(main_menu)
