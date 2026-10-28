extends MenuScreen

## Выбор уровня: карточки по списку Levels.LIST, в ряд с прокруткой.
## На карточке — название, округ, тип и лучшее время и очки (или «не пройден»).
## Закрытые и ещё не сделанные уровни — серые, нажать нельзя.
## В отладочной сборке клавиша U (в русской раскладке «г») открывает все уровни
## до выхода из игры (Levels.debug_unlock_all) — чтобы проверять с замками.

const CARD_SIZE: Vector2 = Vector2(150, 236)
const GREY: Color = Color(0.7, 0.74, 0.82)
const ACCENT: Color = Color(0.91, 0.46, 0.17)
const DEBUG_UNLOCK_ACTION: StringName = &"debug_unlock_all"
const DEBUG_UNLOCK_KEY: Key = KEY_U
const TITLE: String = "Выбор уровня"

@onready var cards: HBoxContainer = $Margin/VBox/Scroll/Cards
@onready var title: Label = $Margin/VBox/Header/Title


func _ready() -> void:
	if OS.is_debug_build() and not InputMap.has_action(DEBUG_UNLOCK_ACTION):
		# Действие создаём здесь, а не в project.godot, чтобы его не было в релизе
		InputMap.add_action(DEBUG_UNLOCK_ACTION)
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = DEBUG_UNLOCK_KEY
		InputMap.action_add_event(DEBUG_UNLOCK_ACTION, key)
	_make_cards()
	# Для клавиатуры и пульта — фокус на первом открытом уровне
	for card: Node in cards.get_children():
		if not card.disabled:
			card.grab_focus()
			break


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed(DEBUG_UNLOCK_ACTION):
		get_viewport().set_input_as_handled()
		Levels.debug_unlock_all = not Levels.debug_unlock_all
		_make_cards()
		return
	super(event)


## Карточки по списку уровней (заново — после отладочного «открыть все»)
func _make_cards() -> void:
	for old: Node in cards.get_children():
		cards.remove_child(old)
		old.queue_free()
	for i: int in Levels.LIST.size():
		cards.add_child(_make_card(i))
	title.text = TITLE + (" · отладка: всё открыто" if Levels.debug_unlock_all else "")


## Карточка уровня — большая кнопка с надписями внутри
func _make_card(index: int) -> Button:
	var level: Dictionary = Levels.LIST[index]
	var card: Button = Button.new()
	card.name = "Card%d" % index
	card.custom_minimum_size = CARD_SIZE
	var playable: bool = Levels.exists(index) and Levels.is_unlocked(index)
	card.disabled = not playable
	card.pressed.connect(_on_card_pressed.bind(level["path"]))

	var lines: VBoxContainer = VBoxContainer.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 4)
	card.add_child(lines)

	var bonus: bool = level["kind"] == "bonus"
	_add_line(lines, "Бонусный" if bonus else "Основной", 12, ACCENT if bonus else GREY)
	_add_line(lines, level["title"], 18, Color.WHITE)
	_add_line(lines, level["district"], 12, GREY)
	# Распорка: статус — внизу карточки
	var gap: Control = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(gap)

	if not Levels.exists(index):
		_add_line(lines, "в разработке", 14, GREY)
	elif not Levels.is_unlocked(index):
		_add_line(lines, "закрыт", 14, GREY)
		_add_line(lines, "купи в магазине" if bonus else "пройди предыдущий", 12, GREY)
	else:
		var record: Dictionary = Progress.get_record(level["path"])
		if record.is_empty():
			_add_line(lines, "не пройден", 14, GREY)
		else:
			if record.has("time"):
				_add_line(lines, "Время: " + GameState.format_time(record["time"]), 14, Color.WHITE)
			if record.has("score"):
				_add_line(lines, "Очки: %d" % record["score"], 14, Color.WHITE)
	return card


func _add_line(lines: VBoxContainer, text: String, font_size: int, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	lines.add_child(label)


func _on_card_pressed(path: String) -> void:
	GameState.reset_game()
	GameState.go_to_scene(path)
