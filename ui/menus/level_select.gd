extends MenuScreen

## Выбор уровня: карусель карточек по списку Levels.LIST (Carousel). Под ней —
## точки страниц и «Играть» для текущей карточки; по бокам — стрелки.
## На карточке: «Уровень N» или «Бонус», название, округ и статус — рекорд (время
## и очки), «Не пройден», «Закрыт» (почему) или «В разработке». Нельзя сыграть —
## «Играть» выключена. Уровень в работе (wip) в обычной сборке — «В разработке»,
## в отладочной — играбелен, с бейджем «В работе». Открывается на первом открытом,
## готовом и ещё не пройденном уровне.
## В отладочной сборке клавиша U (в русской раскладке «г») открывает все уровни
## до выхода из игры (Levels.debug_unlock_all) — чтобы проверять с замками.

const DEBUG_UNLOCK_ACTION: StringName = &"debug_unlock_all"
const DEBUG_UNLOCK_KEY: Key = KEY_U
const TITLE: String = "Выбор уровня"

@onready var header: ScreenHeader = %Header
@onready var carousel: Carousel = %Carousel
@onready var _dots: PageDots = %Dots
@onready var _play_button: GameButton = %PlayButton
@onready var _restart_button: GameButton = %RestartChapterButton
@onready var _prev_button: IconButton = %PrevButton
@onready var _next_button: IconButton = %NextButton
@onready var _margin: MarginContainer = $Margin
@onready var _layout: VBoxContainer = $Margin/Layout


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	_layout.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	$Margin/Layout/Actions.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	if OS.is_debug_build() and not InputMap.has_action(DEBUG_UNLOCK_ACTION):
		# Действие создаём здесь, а не в project.godot, чтобы его не было в релизе
		InputMap.add_action(DEBUG_UNLOCK_ACTION)
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = DEBUG_UNLOCK_KEY
		InputMap.action_add_event(DEBUG_UNLOCK_ACTION, key)
	header.back_pressed.connect(go_back)
	carousel.current_changed.connect(_update_controls.unbind(1))
	carousel.item_activated.connect(_on_item_activated)
	_play_button.pressed.connect(_play_current)
	_restart_button.pressed.connect(_restart_chapter)
	_prev_button.pressed.connect(func() -> void: carousel.select(carousel.current - 1))
	_next_button.pressed.connect(func() -> void: carousel.select(carousel.current + 1))
	_make_cards()
	carousel.select(_start_index(), false)
	_update_controls()
	carousel.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed(DEBUG_UNLOCK_ACTION):
		get_viewport().set_input_as_handled()
		Levels.debug_unlock_all = not Levels.debug_unlock_all
		var keep: int = carousel.current
		_make_cards()
		carousel.select(keep, false)
		_update_controls()
		return
	super(event)


## Можно ли сыграть уровень index: доступен в этой сборке и открыт
func is_playable(index: int) -> bool:
	return Levels.is_available(index) and Levels.is_unlocked(index)


## Карточки по списку уровней (заново — после отладочного «открыть все»)
func _make_cards() -> void:
	carousel.clear_items()
	for i: int in Levels.LIST.size():
		carousel.add_item(_make_card(i))
	_dots.count = Levels.LIST.size()
	header.title = TITLE + (" · отладка: всё открыто" if Levels.debug_unlock_all else "")


## Сначала активное прохождение, иначе первый открытый непройденный уровень.
func _start_index() -> int:
	var chapter: int = Levels.find(Levels.CHAPTER_ONE)
	if chapter >= 0 and is_playable(chapter) and GameState.has_saved_checkpoint(Levels.CHAPTER_ONE):
		return chapter
	for i: int in Levels.LIST.size():
		if Levels.LIST[i]["kind"] in ["story", "main"] and is_playable(i) and not Levels.is_completed(i):
			return i
	return 0


func _make_card(index: int) -> Card:
	var level: Dictionary = Levels.LIST[index]
	var card: Card = Card.new()
	card.name = "Card%d" % index
	card.set_meta(&"playable", is_playable(index))
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	card.add_child(lines)

	var bonus: bool = level["kind"] == "bonus"
	var kind: Badge = Badge.new()
	kind.text = "Тренировка" if level["kind"] == "training" else ("Бонус" if bonus else "Уровень %d" % (index + 1))
	if level.has("chapter"):
		kind.text = "Глава %d" % level["chapter"]
	elif level["kind"] == "main":
		var district_number: int = 0
		for i: int in range(index + 1):
			district_number += int(Levels.LIST[i]["kind"] == "main")
		kind.text = "Уровень %d" % district_number
	kind.tone = Badge.Tone.GOLD if bonus else Badge.Tone.PRIMARY
	var badges: HBoxContainer = HBoxContainer.new()
	badges.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	badges.add_child(kind)
	if Levels.is_wip(index) and Levels.is_available(index):
		badges.add_child(_status_badge("В работе", &"", Badge.Tone.WARNING))
	lines.add_child(badges)
	lines.add_child(_label(level["title"], &"LabelHeading"))
	lines.add_child(_label(level["district"], &"LabelCaption"))
	# Распорка: статус — внизу карточки
	var gap: Control = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(gap)

	if not Levels.is_available(index):
		lines.add_child(_status_badge("В разработке", &"timer", Badge.Tone.WARNING))
	elif not Levels.is_unlocked(index):
		lines.add_child(_status_badge("Закрыт", &"lock", Badge.Tone.NEUTRAL))
		lines.add_child(_label("Пройди основные уровни" if bonus else "Пройди предыдущий", &"LabelCaption"))
	else:
		var record: Dictionary = Progress.get_record(level["path"])
		if not Levels.is_completed(index):
			lines.add_child(_status_badge("Не пройден", &"", Badge.Tone.NEUTRAL))
		elif record.is_empty():
			lines.add_child(_status_badge("Пройден", &"check", Badge.Tone.PRIMARY))
		else:
			if record.has("time"):
				lines.add_child(_icon_line(&"timer", GameState.format_time(record["time"])))
			if record.has("score"):
				lines.add_child(_icon_line(&"star", "%d очков" % record["score"]))
	return card


func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _status_badge(text: String, icon: StringName, tone: Badge.Tone) -> Badge:
	var badge: Badge = Badge.new()
	badge.text = text
	badge.icon_name = icon
	badge.tone = tone
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return badge


## Строка рекорда: иконка (ink) и текст
func _icon_line(icon: StringName, text: String) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	var picture: TextureRect = TextureRect.new()
	picture.texture = load(UiTokens.ICON_DIR + icon + ".svg")
	picture.custom_minimum_size = Vector2.ONE * UiTokens.FONT_BODY_SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.modulate = UiTokens.INK
	line.add_child(picture)
	# Короткая строка — без переноса (перенос в ряду без растяжения сжал бы её в ноль)
	var label: Label = _label(text, &"LabelBold")
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_child(label)
	return line


## Текущая карточка поменялась: выделение, точки, стрелки, «Играть»
func _update_controls() -> void:
	var index: int = carousel.current
	for i: int in carousel.item_count():
		(carousel.get_item(i) as Card).selected = i == index and is_playable(i)
	_dots.current = index
	_prev_button.disabled = index <= 0
	_next_button.disabled = index >= carousel.item_count() - 1
	_play_button.disabled = not is_playable(index)
	var can_resume: bool = not _play_button.disabled and GameState.has_saved_checkpoint(Levels.LIST[index]["path"])
	_play_button.text = "Продолжить" if can_resume else "Играть"
	_restart_button.visible = can_resume


func _on_item_activated(index: int) -> void:
	if is_playable(index):
		_play_current()
	else:
		Sfx.play(UiTokens.SOUND_ERROR)


func _play_current() -> void:
	var index: int = carousel.current
	if not is_playable(index):
		return
	GameState.reset_game()
	GameState.go_to_scene(Levels.LIST[index]["path"])


func _restart_chapter() -> void:
	if _restart_button.visible:
		GameState.start_from_beginning(Levels.CHAPTER_ONE)
