extends MenuScreen

## Итоги уровня: появляется после каждого финиша. Название уровня, время и очки
## (с «новый рекорд!»), бонус за жизни, жетоны за уровень и в кошельке.
## Строки появляются по очереди со звуком tally, рекорд — со звуком new_record.
## Касание, клик или клавиша во время появления — сразу всё (кнопки при этом
## не нажимаются). Escape и «назад» — «В меню».
## Кнопки: «Дальше» (следующий уровень; после последнего основного — «Финал»,
## экран победы; после бонусного — «К уровням»), «Заново» (этот уровень ещё раз,
## счёт откатывается), «В меню».

const LEVEL_SELECT: String = "res://ui/menus/level_select.tscn"
const WIN_SCREEN: String = "res://ui/screens/win_screen.tscn"
## Цвет строки с новым рекордом
const RECORD_COLOR: Color = Color(1.0, 0.85, 0.3)

## Пауза перед первой строкой и между строками, секунд
@export var first_delay: float = 0.3
@export var row_delay: float = 0.25

# Строки по порядку появления (только видимые)
var rows: Array[Label] = []
# Строки ещё появляются
var revealing: bool = false

# Строки с новым рекордом
var _record_rows: Array[Label] = []
var _reveal_tween: Tween
# Звук рекорда уже был (при пропуске играем его один раз)
var _record_sound_played: bool = false
# Куда ведёт первая кнопка
var _next_target: String = ""
# После пропуска касанием ещё немного глотаем касания и клики: на телефоне одно
# касание приходит и как касание, и как клик мыши — второе не должно нажать кнопку
var _swallow_pointer_until: int = 0

@onready var _level_title: Label = $Center/VBox/LevelTitle
@onready var time_label: Label = $Center/VBox/Stats/TimeLabel
@onready var _level_score_label: Label = $Center/VBox/Stats/LevelScoreLabel
@onready var _life_bonus_label: Label = $Center/VBox/Stats/LifeBonusLabel
@onready var _level_tokens_label: Label = $Center/VBox/Stats/LevelTokensLabel
@onready var wallet_label: Label = $Center/VBox/Stats/WalletLabel
@onready var _debug_label: Label = $Center/VBox/Stats/DebugLabel
@onready var _buttons: HBoxContainer = $Center/VBox/Buttons
@onready var _next_button: Button = $Center/VBox/Buttons/NextButton
@onready var restart_button: Button = $Center/VBox/Buttons/RestartButton
@onready var menu_button: Button = $Center/VBox/Buttons/MenuButton


func _ready() -> void:
	_fill_labels()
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


## Тексты строк по итогам GameState.last_*
func _fill_labels() -> void:
	var index: int = Levels.find(GameState.last_level_path)
	if index >= 0:
		_level_title.text = Levels.LIST[index]["title"]
	else:
		_level_title.text = GameState.last_level_path.get_file().get_basename()

	var record: Dictionary = Progress.get_record(GameState.last_level_path)
	time_label.text = "Время: " + GameState.format_time(GameState.last_level_time)
	if GameState.last_new_time_record:
		time_label.text += " — новый рекорд!"
		_record_rows.append(time_label)
	elif record.has("time"):
		time_label.text += " (лучшее %s)" % GameState.format_time(record["time"])

	_level_score_label.text = "Очки за уровень: %d" % GameState.last_level_score
	if GameState.last_new_score_record:
		_level_score_label.text += " — новый рекорд!"
		_record_rows.append(_level_score_label)
	elif record.has("score"):
		_level_score_label.text += " (лучший %d)" % record["score"]

	_life_bonus_label.text = "Бонус за жизни: +%d" % GameState.last_life_bonus
	_level_tokens_label.text = "Жетоны за уровень: %d" % GameState.last_level_tokens
	wallet_label.text = "Всего жетонов: %d" % Progress.wallet_tokens
	_debug_label.visible = GameState.last_debug_tuned
	for row: Label in [time_label, _level_score_label, _life_bonus_label, _level_tokens_label,
			wallet_label, _debug_label]:
		if row.visible:
			rows.append(row)


## «Дальше», «Финал» или «К уровням» — смотря что за уровень пройден
func _setup_next_button() -> void:
	var index: int = Levels.find(GameState.last_level_path)
	if index >= 0 and Levels.LIST[index]["kind"] == "bonus":
		_next_button.text = "К уровням"
		_next_target = LEVEL_SELECT
	elif GameState.last_next_level != "":
		_next_button.text = "Дальше"
		_next_target = GameState.last_next_level
	else:
		_next_button.text = "Финал"
		_next_target = WIN_SCREEN


## Строки по очереди, кнопки — в конце
func _start_reveal() -> void:
	revealing = true
	for row: Label in rows:
		row.modulate.a = 0.0
	_set_buttons_shown(false)
	_reveal_tween = create_tween()
	_reveal_tween.tween_interval(first_delay)
	for row: Label in rows:
		_reveal_tween.tween_callback(_show_row.bind(row))
		_reveal_tween.tween_interval(row_delay)
	_reveal_tween.tween_callback(_finish_reveal)


func _show_row(row: Label) -> void:
	if row in _record_rows:
		row.modulate = RECORD_COLOR
		_play_record_sound()
		_pulse(row)
	else:
		row.modulate = Color.WHITE
		Sfx.play(&"tally")


func _play_record_sound() -> void:
	if not _record_sound_played:
		_record_sound_played = true
		Sfx.play(&"new_record")


## Рекорд мерцает пару раз. С «меньше вспышек» — просто золотой
func _pulse(row: Label) -> void:
	if Settings.reduce_flashes:
		return
	var tween: Tween = create_tween().set_loops(3)
	tween.tween_property(row, "modulate", Color.WHITE, 0.15)
	tween.tween_property(row, "modulate", RECORD_COLOR, 0.15)


## Показать всё сразу (пропуск касанием или конец появления)
func _finish_reveal() -> void:
	if not revealing:
		return
	revealing = false
	if _reveal_tween != null:
		_reveal_tween.kill()
	for row: Label in rows:
		row.modulate = RECORD_COLOR if row in _record_rows else Color.WHITE
	if not _record_rows.is_empty():
		_play_record_sound()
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
