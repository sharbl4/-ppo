extends Overlay

## Реплики идут по одной в общей теме и с обычной кнопкой проекта.
signal finished
const RUSSO: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const MAX_PANEL_WIDTH: float = 640.0

var completed: bool = false
var _lines: Array
var _index: int = 0
var _speaker: Label
var _line: Label
var _next: GameButton
var _dismiss: GameButton
var _skip: GameButton
var _margin: MarginContainer
var _portrait: TextureRect
var _portraits: Dictionary
var _final_caption: String
var _dismiss_caption: String


func _init() -> void:
	super()
	close_on_backdrop = false
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.color = Color(0.10, 0.14, 0.20, 0.25)
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_margin.offset_top = -122
	_margin.offset_bottom = -10
	add_child(_margin)
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"PanelDialog"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_margin.add_child(panel)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 4)
	panel.add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(48, 48)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait.hide()
	heading.add_child(_portrait)
	_speaker = Label.new()
	_speaker.theme_type_variation = &"LabelBold"
	_speaker.add_theme_font_override(&"font", RUSSO)
	_speaker.add_theme_color_override(&"font_color", UiTokens.PRIMARY_DARK)
	_speaker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_speaker)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	stack.add_child(row)
	_line = Label.new()
	_line.add_theme_font_override(&"font", RUSSO)
	_line.add_theme_font_size_override(&"font_size", 15)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_line)
	_next = GameButton.new()
	_next.name = "Next"
	_next.text = "Дальше"
	_next.size_preset = GameButton.Size.SMALL
	_next.size_flags_vertical = Control.SIZE_SHRINK_END
	_next.pressed.connect(advance)
	row.add_child(_next)
	_dismiss = GameButton.new()
	_dismiss.variant = GameButton.Variant.SECONDARY
	_dismiss.size_preset = GameButton.Size.SMALL
	_dismiss.size_flags_vertical = Control.SIZE_SHRINK_END
	_dismiss.pressed.connect(close.bind(false))
	_dismiss.hide()
	row.add_child(_dismiss)
	_skip = GameButton.new()
	_skip.name = "Skip"
	_skip.text = "Пропустить"
	_skip.variant = GameButton.Variant.SECONDARY
	_skip.size_preset = GameButton.Size.SMALL
	_skip.size_flags_vertical = Control.SIZE_SHRINK_END
	_skip.pressed.connect(_finish)
	_skip.hide()
	stack.add_child(_skip)


func play(host: Node, lines: Array, portraits: Dictionary = {}, final_caption: String = "Готово",
		dismiss_caption: String = "", skippable: bool = false) -> void:
	_lines = lines
	_portraits = portraits
	_final_caption = final_caption
	_dismiss_caption = dismiss_caption
	_skip.visible = skippable
	_show_line()
	open(host)
	var reason := get_instance_id()
	Sfx.music.duck(reason, Sfx.music.DUCK_DB)
	tree_exiting.connect(Sfx.music.duck.bind(reason, 0.0), CONNECT_ONE_SHOT)
	SafeArea.watch(self, _fit)
	GameState.game_paused.connect(_suspend)
	GameState.game_resumed.connect(_restore)


func _suspend() -> void:
	if is_open:
		hide()
		remove_from_group(UiTokens.OVERLAY_GROUP)


func _restore() -> void:
	if is_open:
		show()
		add_to_group(UiTokens.OVERLAY_GROUP)
		_next.grab_focus.call_deferred()


func _fit() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	var width: float = get_viewport().get_visible_rect().size.x
	var safe_width: float = maxf(0.0, width - insets.x - insets.z - 36)
	var half_width: float = minf(MAX_PANEL_WIDTH, safe_width) / 2.0
	var center: float = (insets.x - insets.z) / 2.0
	_margin.offset_left = center - half_width
	_margin.offset_right = center + half_width
	_margin.offset_bottom = -insets.w - 10
	_margin.offset_top = _margin.offset_bottom - 92


func focus_target() -> Control:
	return _next


func advance() -> void:
	if not is_open or GameState.paused_by_player:
		return
	_index += 1
	if _index >= _lines.size():
		_finish()
	else:
		_show_line()


func _finish() -> void:
	if not is_open or GameState.paused_by_player:
		return
	completed = true
	close(false)
	finished.emit()


func _show_line() -> void:
	_speaker.text = _lines[_index][0]
	_portrait.texture = _portraits.get(_speaker.text)
	_portrait.visible = _portrait.texture != null
	_line.text = _lines[_index][1]
	var last_line: bool = _index == _lines.size() - 1
	_next.text = _final_caption if last_line else "Дальше"
	_dismiss.text = _dismiss_caption
	_dismiss.visible = last_line and not _dismiss_caption.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or GameState.paused_by_player or top(get_tree()) != self:
		return
	if event.is_action_pressed(&"action_a"):
		get_viewport().set_input_as_handled()
		advance()
	elif _skip.visible and (event.is_action_pressed(&"action_b") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_finish()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if not _dismiss_caption.is_empty():
			close()
		else:
			GameState.pause_game()
