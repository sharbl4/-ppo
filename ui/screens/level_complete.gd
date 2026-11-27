extends MenuScreen

## Итоги уровня: появляется после каждого финиша. На живом фоне GD-надпись
## «Уровень пройден!», под ней карточка: название уровня и строки с иконками — время
## и очки (с «новый рекорд!»), бонус за жизни, жетоны за уровень и в кошельке.
## Строки появляются по очереди со звуком tally, рекорд — золотой, с кубком и звуком
## new_record, мерцает (с «меньше вспышек» — нет) и сыплет конфетти (с «меньше анимаций» — нет).
## Строки начинают появляться, когда поднялась шторка перехода (UiRouter).
## Касание, клик или клавиша во время появления — сразу всё (кнопки при этом
## не нажимаются). Escape и «назад» — «В меню».
## Кнопки: «Дальше» (следующий уровень; после последнего основного — «Финал»,
## экран победы; после бонусного — «К уровням»), «Заново» (этот уровень ещё раз,
## счёт откатывается), «В меню».

const LEVEL_SELECT: String = "res://ui/menus/level_select.tscn"
const WIN_SCREEN: String = "res://ui/screens/win_screen.tscn"
const FINAL_SCENE: String = "res://ui/screens/final_scene.tscn"

## Пауза перед первой строкой и между строками, секунд
@export var first_delay: float = UiTokens.TALLY_FIRST_DELAY
@export var row_delay: float = UiTokens.TALLY_ROW_DELAY

# Строки по порядку появления (только видимые)
var rows: Array[Control] = []
# Строки с новым рекордом
var record_rows: Array[Control] = []
# Строки ещё появляются
var revealing: bool = false

var _reveal_tween: Tween
# Звук рекорда уже был (при пропуске играем его один раз)
var _record_sound_played: bool = false
# Конфетти уже было
var _confetti_done: bool = false
# Куда ведёт первая кнопка
var _next_target: String = ""
# После пропуска касанием ещё немного глотаем касания и клики: на телефоне одно
# касание приходит и как касание, и как клик мыши — второе не должно нажать кнопку
var _swallow_pointer_until: int = 0

@onready var _level_title: Label = %LevelTitle
@onready var _stats: VBoxContainer = %Stats
@onready var _buttons: HBoxContainer = %Buttons
@onready var _next_button: GameButton = %NextButton
@onready var restart_button: GameButton = %RestartButton
@onready var menu_button: GameButton = %MenuButton
@onready var _confetti: Confetti = %Confetti
@onready var _margin: MarginContainer = $Margin


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	(%Layout as VBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	(%Lines as VBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_stats.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	_buttons.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_fill_rows()
	_setup_next_button()
	_next_button.pressed.connect(_on_next_pressed)
	restart_button.pressed.connect(GameState.replay_last_level)
	menu_button.pressed.connect(go_back)
	_start_reveal()


## Касание, клик или клавиша (кроме Escape — это «В меню») пропускают появление
func _input(event: InputEvent) -> void:
	super(event)
	var pointer: bool = event is InputEventMouseButton or event is InputEventScreenTouch
	if pointer and Time.get_ticks_msec() < _swallow_pointer_until:
		get_viewport().set_input_as_handled()
		return
	if not revealing:
		return
	var pressed: bool = false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo and not event.is_action("ui_cancel")
	elif pointer:
		pressed = event.pressed
	if pressed:
		get_viewport().set_input_as_handled()
		_swallow_pointer_until = Time.get_ticks_msec() + 200
		_finish_reveal()


## Строки по итогам GameState.last_*
func _fill_rows() -> void:
	var index: int = Levels.find(GameState.last_level_path)
	if index >= 0:
		_level_title.text = Levels.LIST[index]["title"]
	else:
		_level_title.text = Levels.archived_title(GameState.last_level_path)
		if _level_title.text.is_empty():
			_level_title.text = GameState.last_level_path.get_file().get_basename()

	var record: Dictionary = Progress.get_record(GameState.last_level_path)
	var time_text: String = "Время: " + GameState.format_time(GameState.last_level_time)
	if GameState.last_new_time_record:
		time_text += " — новый рекорд!"
	elif record.has("time"):
		time_text += " (лучшее %s)" % GameState.format_time(record["time"])
	_add_row("TimeLabel", &"timer", time_text, GameState.last_new_time_record)

	var score_text: String = "Очки за уровень: %d" % GameState.last_level_score
	if GameState.last_new_score_record:
		score_text += " — новый рекорд!"
	elif record.has("score"):
		score_text += " (лучший %d)" % record["score"]
	_add_row("LevelScoreLabel", &"star", score_text, GameState.last_new_score_record)

	_add_row("LifeBonusLabel", &"heart", "Бонус за жизни: +%d" % GameState.last_life_bonus)
	_add_row("LevelTokensLabel", &"coins", "Жетоны за уровень: %d" % GameState.last_level_tokens)
	_add_row("WalletLabel", &"coins", "Всего жетонов: %d" % Progress.wallet_tokens)
	if GameState.last_debug_tuned:
		_add_row("DebugLabel", &"info", "отладка: рекорд не засчитан")


## Строка: иконка и надпись label_name. Рекорд — кубок и золото
func _add_row(label_name: String, icon: StringName, text: String, is_record: bool = false) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = label_name.trim_suffix("Label") + "Row"
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	var picture: TextureRect = TextureRect.new()
	picture.texture = load(UiTokens.ICON_DIR + ("trophy" if is_record else String(icon)) + ".svg")
	picture.custom_minimum_size = Vector2.ONE * UiTokens.ICON_SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.modulate = UiTokens.GOLD_DARK if is_record else UiTokens.TEXT_MUTED
	row.add_child(picture)
	var label: Label = Label.new()
	label.name = label_name
	label.text = text
	label.theme_type_variation = &"LabelBold" if is_record else &""
	if is_record:
		label.add_theme_color_override(&"font_color", UiTokens.GOLD_DARK)
	row.add_child(label)
	_stats.add_child(row)
	rows.append(row)
	if is_record:
		record_rows.append(row)


## «Дальше», «Финал» или «К уровням» — смотря что за уровень пройден
func _setup_next_button() -> void:
	var next := GameState.last_next_level
	if not next.is_empty() and (UiRouter.allow_level_fixtures or not Levels.is_retired(next)):
		_next_button.text = "Дальше"
		_next_target = next
	elif GameState.last_level_path == Levels.CHAPTER_SIX:
		_next_button.text = "Финал"
		_next_button.icon_name = &"trophy"
		_next_target = FINAL_SCENE
	else:
		_next_button.text = "К уровням"
		_next_target = LEVEL_SELECT


## Строки по очереди, кнопки — в конце. Под шторкой — ждём, пока она поднимется
func _start_reveal() -> void:
	revealing = true
	for row: Control in rows:
		row.modulate.a = 0.0
	_set_buttons_shown(false)
	if UiRouter.is_busy():
		await UiRouter.transition_finished
		if not revealing:
			return
	_reveal_tween = create_tween()
	_reveal_tween.tween_interval(first_delay)
	for row: Control in rows:
		_reveal_tween.tween_callback(_show_row.bind(row))
		_reveal_tween.tween_interval(row_delay)
	_reveal_tween.tween_callback(_finish_reveal)


func _show_row(row: Control) -> void:
	row.modulate.a = 1.0
	if row in record_rows:
		_celebrate()
		_blink(row)
	else:
		Sfx.play(&"tally")


## Рекорд: звук и конфетти — один раз, даже если рекордных строк две
func _celebrate() -> void:
	if not _record_sound_played:
		_record_sound_played = true
		Sfx.play(&"new_record")
	if not _confetti_done:
		_confetti_done = true
		_confetti.burst()


## Рекорд мерцает пару раз. С «меньше вспышек» — просто золотой
func _blink(row: Control) -> void:
	if Settings.reduce_flashes:
		return
	var half: float = UiTokens.RECORD_BLINK_TIME / 2.0
	var tween: Tween = create_tween().set_loops(UiTokens.RECORD_BLINKS)
	tween.tween_property(row, ^"modulate:a", UiTokens.RECORD_BLINK_ALPHA, half)
	tween.tween_property(row, ^"modulate:a", 1.0, half)


## Показать всё сразу (пропуск касанием или конец появления)
func _finish_reveal() -> void:
	if not revealing:
		return
	revealing = false
	if _reveal_tween != null:
		_reveal_tween.kill()
	for row: Control in rows:
		row.modulate.a = 1.0
	if not record_rows.is_empty():
		_celebrate()
	_set_buttons_shown(true)
	_next_button.grab_focus()


## Кнопки прячем прозрачностью, а не visible: так строки не прыгают
func _set_buttons_shown(shown: bool) -> void:
	_buttons.modulate.a = 1.0 if shown else 0.0
	for button: Node in _buttons.get_children():
		button.disabled = not shown


func _on_next_pressed() -> void:
	if _next_target == WIN_SCREEN or _next_target == LEVEL_SELECT:
		GameState.go_to_scene(_next_target)
	else:
		GameState.change_level(_next_target)
