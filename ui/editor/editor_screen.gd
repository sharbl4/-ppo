extends MenuScreen

## Экран редактора. Полотно и панель свойств работают с EditorSession;
## тайлы/объекты берутся из LevelTiles и LevelCatalog.

const BUTTON_SCENE: PackedScene = preload("res://ui/components/game_button.tscn")
const TUTORIAL_SCRIPT: GDScript = preload("res://ui/editor/editor_tutorial.gd")
const CATEGORY_ORDER: Array[int] = [LevelCatalog.Category.START, LevelCatalog.Category.BONUS,
		LevelCatalog.Category.ENEMY, LevelCatalog.Category.TRANSPORT,
		LevelCatalog.Category.HAZARD, LevelCatalog.Category.DECOR, LevelCatalog.Category.HINT]

@onready var header: ScreenHeader = %Header
@onready var toolbar: HFlowContainer = %Toolbar
@onready var canvas: EditorCanvas = %Canvas
@onready var status: Label = %Status
@onready var issue_list: VBoxContainer = %IssueList
@onready var property_list: VBoxContainer = %PropertyList
@onready var minimap: EditorMinimap = %Minimap
@onready var categories: HBoxContainer = %Categories
@onready var choices: HFlowContainer = %Choices
@onready var auto_save_timer: Timer = %AutoSaveTimer

var _category: int = LevelCatalog.Category.START
var _mode_buttons: Dictionary = {}
var _undo_button: GameButton
var _redo_button: GameButton
var _copy_button: GameButton
var _paste_button: GameButton
var _property_title: Label
var _tutorial_sheet: Sheet
var _tutorial_label: Label
var _tutorial_button: GameButton
var _tutorial_step: int = 0


func _ready() -> void:
	header.back_pressed.connect(go_back)
	header.back_button.grab_focus()
	if LevelEditorRuntime.session == null:
		GameState.go_to_scene(UiRouter.previous(), true)
		return
	var session: EditorSession = LevelEditorRuntime.session
	header.title = session.data.title
	canvas.bind_session(session)
	minimap.bind(canvas, session)
	session.selection_changed.connect(_refresh_properties)
	session.selection_changed.connect(_refresh_history)
	session.validation_changed.connect(_refresh_issues)
	session.changed.connect(_on_session_changed)
	auto_save_timer.timeout.connect(_auto_save)
	_build_toolbar()
	_build_categories()
	_refresh_choices()
	_refresh_properties()
	session.validate()
	if not Progress.is_done(&"editor_tutorial"):
		_show_tutorial()


func _exit_tree() -> void:
	if LevelEditorRuntime.session != null and LevelEditorRuntime.session.is_dirty:
		LevelEditorRuntime.save_current()
	super()


func _build_toolbar() -> void:
	_add_mode_button("Строить", EditorCanvas.ToolMode.BUILD, &"pencil-ruler")
	_add_mode_button("Править", EditorCanvas.ToolMode.EDIT, &"hand")
	_add_mode_button("Удалить", EditorCanvas.ToolMode.DELETE, &"trash-2", GameButton.Variant.DANGER)
	_undo_button = _add_button(toolbar, "Отменить", &"rotate-ccw", _undo, GameButton.Variant.SECONDARY)
	_redo_button = _add_button(toolbar, "Повторить", &"rotate-ccw", _redo, GameButton.Variant.SECONDARY)
	_copy_button = _add_button(toolbar, "Копировать", &"layers", _copy_selected,
			GameButton.Variant.SECONDARY)
	_paste_button = _add_button(toolbar, "Вставить", &"layers", _paste_selected,
			GameButton.Variant.SECONDARY)
	_add_button(toolbar, "Сохранить", &"check", _save, GameButton.Variant.SECONDARY)
	_add_button(toolbar, "Проверить", &"check", _validate, GameButton.Variant.SECONDARY)
	_add_button(toolbar, "Плейтест", &"play", _open_playtest_sheet, GameButton.Variant.PRIMARY)
	_refresh_history()


func _add_mode_button(text: String, mode: EditorCanvas.ToolMode, icon_name: StringName,
		variant: GameButton.Variant = GameButton.Variant.SECONDARY) -> void:
	var button: GameButton = _make_button(text, icon_name, variant)
	button.toggle_mode = true
	button.button_pressed = mode == EditorCanvas.ToolMode.BUILD
	button.pressed.connect(_set_mode.bind(mode))
	toolbar.add_child(button)
	_mode_buttons[mode] = button


func _set_mode(mode: EditorCanvas.ToolMode) -> void:
	canvas.tool_mode = mode
	for button_mode: int in _mode_buttons:
		(_mode_buttons[button_mode] as GameButton).button_pressed = button_mode == mode


func _build_categories() -> void:
	for category: int in CATEGORY_ORDER:
		var button: GameButton = _make_button(LevelCatalog.CATEGORY_TITLES[category], &"",
				GameButton.Variant.SECONDARY)
		button.toggle_mode = true
		button.button_pressed = category == _category
		button.pressed.connect(_select_category.bind(category, button))
		categories.add_child(button)
	var ground: GameButton = _make_button("Земля", &"layers", GameButton.Variant.SECONDARY)
	ground.pressed.connect(_select_tile.bind(LevelTiles.Kind.GROUND, ground))
	categories.add_child(ground)
	var platform: GameButton = _make_button("Платформа", &"", GameButton.Variant.SECONDARY)
	platform.pressed.connect(_select_tile.bind(LevelTiles.Kind.PLATFORM, platform))
	categories.add_child(platform)
	var wall: GameButton = _make_button("Стена", &"house", GameButton.Variant.SECONDARY)
	wall.pressed.connect(_select_tile.bind(LevelTiles.Kind.WALL, wall))
	categories.add_child(wall)


func _select_category(category: int, button: GameButton) -> void:
	_category = category
	for child: Node in categories.get_children():
		if child is GameButton and (child as GameButton).toggle_mode:
			(child as GameButton).button_pressed = child == button
	canvas.tile_kind = -1
	_refresh_choices()


func _refresh_choices() -> void:
	for child: Node in choices.get_children():
		child.queue_free()
	for type: String in LevelCatalog.palette_types(_category):
		var entry: Dictionary = LevelCatalog.get_entry(type)
		var button: GameButton = _make_button(entry["title"], StringName(entry["icon"]),
				GameButton.Variant.SECONDARY)
		button.pressed.connect(_select_type.bind(type))
		choices.add_child(button)


func _select_type(type: String) -> void:
	canvas.selected_type = type
	canvas.tile_kind = -1


func _select_tile(kind: int, button: GameButton) -> void:
	canvas.tile_kind = kind
	canvas.selected_type = ""
	for child: Node in categories.get_children():
		if child is GameButton:
			(child as GameButton).button_pressed = child == button


func _refresh_properties() -> void:
	for child: Node in property_list.get_children():
		child.queue_free()
	var item: Dictionary = LevelEditorRuntime.session.selected
	if item.is_empty():
		return
	var entry: Dictionary = LevelCatalog.get_entry(item["type"])
	_property_title = Label.new()
	_property_title.text = entry["title"]
	_property_title.theme_type_variation = &"LabelBold"
	property_list.add_child(_property_title)
	var specs: Dictionary = entry["props"]
	for name: String in specs:
		var spec: Dictionary = specs[name]
		if spec.get("hidden", false):
			continue
		_add_property(item, name, spec)


func _add_property(item: Dictionary, name: String, spec: Dictionary) -> void:
	var label: Label = Label.new()
	label.text = spec["title"]
	label.theme_type_variation = &"LabelCaption"
	property_list.add_child(label)
	var kind: String = spec["kind"]
	var value: Variant = LevelCatalog.json_value(item, name)
	match kind:
		"enum":
			var option: GameButton = _make_button(str(value).capitalize(), &"chevron-right",
					GameButton.Variant.SECONDARY)
			option.pressed.connect(_cycle_enum.bind(item, name, spec["values"].keys()))
			property_list.add_child(option)
		"bool":
			var toggle: GameButton = _make_button("Включено" if value else "Выключено",
					"check" if value else "x", GameButton.Variant.SECONDARY)
			toggle.pressed.connect(_toggle_bool.bind(item, name))
			property_list.add_child(toggle)
		"text":
			var text: LineEdit = LineEdit.new()
			text.text = str(value)
			text.max_length = int(spec.get("max_length", 120))
			text.text_submitted.connect(_on_text_changed.bind(item, name))
			text.focus_exited.connect(_on_text_focus_exited.bind(text, item, name))
			property_list.add_child(text)
		"int", "float":
			var row: HBoxContainer = HBoxContainer.new()
			row.add_child(_step_button("−", item, name, spec, -1))
			var shown: Label = Label.new()
			shown.text = str(value)
			shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(shown)
			row.add_child(_step_button("+", item, name, spec, 1))
			property_list.add_child(row)
		"vector", "tile_size":
			var vector: Array = value
			for axis: int in 2:
				var row: HBoxContainer = HBoxContainer.new()
				var axis_label: Label = Label.new()
				axis_label.text = "X" if axis == 0 else "Y"
				row.add_child(axis_label)
				row.add_child(_step_vector_button("−", item, name, spec, axis, -1))
				var shown: Label = Label.new()
				shown.text = str(vector[axis])
				shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				row.add_child(shown)
				row.add_child(_step_vector_button("+", item, name, spec, axis, 1))
				property_list.add_child(row)
	var hint: Label = Label.new()
	hint.text = _property_hint(spec)
	hint.theme_type_variation = &"LabelSmall"
	property_list.add_child(hint)


func _property_hint(spec: Dictionary) -> String:
	if spec.has("min") and spec.has("max"):
		return "Допустимо: %s — %s" % [spec["min"], spec["max"]]
	if spec.has("max_length"):
		return "До %d символов" % int(spec["max_length"])
	return "Из каталога объектов"


func _step_button(text: String, item: Dictionary, name: String, spec: Dictionary,
		direction: int) -> GameButton:
	var button: GameButton = _make_button(text, &"", GameButton.Variant.SECONDARY)
	button.pressed.connect(_step_number.bind(item, name, spec, direction))
	return button


func _step_vector_button(text: String, item: Dictionary, name: String, spec: Dictionary,
		axis: int, direction: int) -> GameButton:
	var button: GameButton = _make_button(text, &"", GameButton.Variant.SECONDARY)
	button.pressed.connect(_step_vector.bind(item, name, spec, axis, direction))
	return button


func _cycle_enum(item: Dictionary, name: String, values: Array) -> void:
	if values.is_empty():
		return
	var current: Variant = LevelCatalog.json_value(item, name)
	var index: int = values.find(current)
	_set_property(item, name, values[(index + 1) % values.size()])


func _toggle_bool(item: Dictionary, name: String) -> void:
	_set_property(item, name, not bool(LevelCatalog.json_value(item, name)))


func _step_number(item: Dictionary, name: String, spec: Dictionary, direction: int) -> void:
	var current: float = float(LevelCatalog.json_value(item, name))
	var step: float = float(spec.get("step", 1.0))
	var next: float = clampf(current + step * direction, float(spec["min"]), float(spec["max"]))
	_set_property(item, name, int(next) if spec["kind"] == "int" else next)


func _step_vector(item: Dictionary, name: String, spec: Dictionary, axis: int, direction: int) -> void:
	var current: Array = LevelCatalog.json_value(item, name).duplicate()
	current[axis] = clampi(int(current[axis]) + direction,
			int(spec["min"][axis]), int(spec["max"][axis]))
	_set_property(item, name, current)


func _on_text_changed(value: String, item: Dictionary, name: String) -> void:
	_set_property(item, name, value)


func _on_text_focus_exited(text: LineEdit, item: Dictionary, name: String) -> void:
	_set_property(item, name, text.text)


func _set_property(item: Dictionary, name: String, value: Variant) -> void:
	var session: EditorSession = LevelEditorRuntime.session
	session.begin_transaction()
	if session.set_property(item, name, value):
		session.commit_transaction()
	else:
		session.cancel_transaction()
	_refresh_properties()


func _refresh_issues(values: Array[LevelIssue]) -> void:
	for child: Node in issue_list.get_children():
		child.queue_free()
	var errors: int = 0
	for issue: LevelIssue in values:
		if issue.is_error():
			errors += 1
	status.text = "Проверка: %d ошибок, %d замечаний" % [errors, values.size() - errors]
	for index: int in mini(values.size(), 4):
		var label: Label = Label.new()
		label.text = "• " + values[index].text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.theme_type_variation = &"LabelSmall"
		issue_list.add_child(label)


func _on_session_changed() -> void:
	auto_save_timer.start()
	_refresh_history()
	if LevelEditorRuntime.session != null:
		LevelEditorRuntime.session.validate()


func _auto_save() -> void:
	if LevelEditorRuntime.session != null and LevelEditorRuntime.session.is_dirty:
		_save()


func _save() -> void:
	if LevelEditorRuntime.save_current():
		Toast.show_message(self, "Уровень сохранён", &"check")
	else:
		Toast.show_message(self, "Не удалось сохранить уровень", &"info")


func _validate() -> void:
	if LevelEditorRuntime.session != null:
		LevelEditorRuntime.session.validate()


func _open_playtest_sheet() -> void:
	var sheet: Sheet = Sheet.new()
	sheet.title = "Плейтест"
	sheet.max_share = 0.45
	var from_start: GameButton = _make_button("С начала", &"rotate-ccw")
	from_start.pressed.connect(_playtest_from_start)
	var from_here: GameButton = _make_button("Отсюда", &"map", GameButton.Variant.SECONDARY)
	from_here.pressed.connect(_playtest_from_here)
	sheet.body.add_child(from_start)
	sheet.body.add_child(from_here)
	sheet.open(self)


func _show_tutorial() -> void:
	_tutorial_sheet = Sheet.new()
	_tutorial_sheet.title = "Первый уровень"
	_tutorial_sheet.max_share = 0.55
	_tutorial_label = Label.new()
	_tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_sheet.body.add_child(_tutorial_label)
	var row: HBoxContainer = HBoxContainer.new()
	_tutorial_sheet.body.add_child(row)
	var skip: GameButton = _make_button("Пропустить", &"x", GameButton.Variant.GHOST)
	skip.pressed.connect(_finish_tutorial)
	row.add_child(skip)
	_tutorial_button = _make_button("Дальше", &"chevron-right")
	_tutorial_button.pressed.connect(_next_tutorial_step)
	row.add_child(_tutorial_button)
	_tutorial_sheet.closed.connect(_on_tutorial_closed)
	_show_tutorial_step()
	_tutorial_sheet.open(self)


func _show_tutorial_step() -> void:
	var steps: Array[Dictionary] = TUTORIAL_SCRIPT.steps()
	if _tutorial_step >= steps.size():
		_finish_tutorial()
		return
	var step: Dictionary = steps[_tutorial_step]
	_tutorial_sheet.title = step["title"]
	_tutorial_label.text = step["text"]
	_tutorial_button.text = "Готово" if _tutorial_step == steps.size() - 1 else "Дальше"


func _next_tutorial_step() -> void:
	_tutorial_step += 1
	_show_tutorial_step()


func _finish_tutorial() -> void:
	Progress.mark_done(&"editor_tutorial")
	if _tutorial_sheet != null and _tutorial_sheet.is_open:
		_tutorial_sheet.close()


func _on_tutorial_closed() -> void:
	Progress.mark_done(&"editor_tutorial")
	_tutorial_sheet = null


func _playtest_from_start() -> void:
	if not LevelEditorRuntime.start_playtest(false, Vector2.ZERO):
		Toast.show_message(self, "Не удалось сохранить уровень", &"info")


func _playtest_from_here() -> void:
	var position: Vector2 = canvas.camera_center
	var selected: Dictionary = LevelEditorRuntime.session.selected
	if not selected.is_empty():
		position = LevelCatalog.world_position(selected["type"], selected["at"], selected["off"])
	if not LevelEditorRuntime.start_playtest(true, position):
		Toast.show_message(self, "Не удалось сохранить уровень", &"info")


func _undo() -> void:
	LevelEditorRuntime.session.undo()
	_refresh_history()


func _redo() -> void:
	LevelEditorRuntime.session.redo()
	_refresh_history()


func _copy_selected() -> void:
	var session: EditorSession = LevelEditorRuntime.session
	if not session.selected.is_empty():
		session.copy_object(session.selected)
	_refresh_history()


func _paste_selected() -> void:
	var session: EditorSession = LevelEditorRuntime.session
	var at: Vector2i = canvas.cell_at(canvas.get_local_mouse_position())
	if not session.selected.is_empty():
		at = session.selected["at"] + Vector2i.RIGHT
	session.begin_transaction()
	if session.paste_object(at):
		session.commit_transaction()
	else:
		session.cancel_transaction()
	_refresh_history()


func _refresh_history() -> void:
	if LevelEditorRuntime.session == null:
		return
	_undo_button.disabled = not LevelEditorRuntime.session.can_undo
	_redo_button.disabled = not LevelEditorRuntime.session.can_redo
	var selected: Dictionary = LevelEditorRuntime.session.selected
	var copyable: bool = false
	if not selected.is_empty():
		var group: String = str(LevelCatalog.get_entry(selected["type"]).get("group", ""))
		copyable = group != "start" and group != "finish"
	_copy_button.disabled = not copyable
	_paste_button.disabled = not LevelEditorRuntime.session.has_clipboard


func _make_button(text: String, icon_name: StringName,
		variant: GameButton.Variant = GameButton.Variant.PRIMARY) -> GameButton:
	var button: GameButton = BUTTON_SCENE.instantiate()
	button.text = text
	button.icon_name = icon_name
	button.variant = variant
	button.size_preset = GameButton.Size.SMALL
	return button


func _add_button(parent: Node, text: String, icon_name: StringName, callback: Callable,
		variant: GameButton.Variant = GameButton.Variant.PRIMARY) -> GameButton:
	var button: GameButton = _make_button(text, icon_name, variant)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: InputEventKey = event
		if key.ctrl_pressed and key.keycode == KEY_S:
			_save()
			get_viewport().set_input_as_handled()
			return
		if key.ctrl_pressed and key.keycode == KEY_Z:
			_undo()
			get_viewport().set_input_as_handled()
			return
		if key.ctrl_pressed and key.keycode == KEY_Y:
			_redo()
			get_viewport().set_input_as_handled()
			return
		if key.ctrl_pressed and key.keycode == KEY_C:
			var selected: Dictionary = LevelEditorRuntime.session.selected
			LevelEditorRuntime.session.copy_object(selected)
			_refresh_history()
			get_viewport().set_input_as_handled()
			return
		if key.ctrl_pressed and key.keycode == KEY_V:
			var session: EditorSession = LevelEditorRuntime.session
			var at: Vector2i = canvas.cell_at(canvas.get_local_mouse_position())
			if not session.selected.is_empty():
				at = session.selected["at"] + Vector2i.RIGHT
			session.begin_transaction()
			if session.paste_object(at):
				session.commit_transaction()
			else:
				session.cancel_transaction()
			get_viewport().set_input_as_handled()
			return
		if key.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			_nudge_selection(_key_direction(key.keycode))
			get_viewport().set_input_as_handled()
			return
		if key.keycode == KEY_DELETE and not LevelEditorRuntime.session.selected.is_empty():
			var item: Dictionary = LevelEditorRuntime.session.selected
			LevelEditorRuntime.session.begin_transaction()
			LevelEditorRuntime.session.remove_object(item)
			LevelEditorRuntime.session.commit_transaction()
			get_viewport().set_input_as_handled()
			return
	super(event)


func _key_direction(key: Key) -> Vector2i:
	match key:
		KEY_LEFT: return Vector2i.LEFT
		KEY_RIGHT: return Vector2i.RIGHT
		KEY_UP: return Vector2i.UP
	return Vector2i.DOWN


func _nudge_selection(direction: Vector2i) -> void:
	var session: EditorSession = LevelEditorRuntime.session
	if session.selected.is_empty():
		canvas.pan_by(Vector2(direction) * LevelCatalog.TILE * 2.0)
		return
	session.begin_transaction()
	session.move_object(session.selected, session.selected["at"] + direction)
	session.commit_transaction()


func go_back() -> void:
	if LevelEditorRuntime.session != null and LevelEditorRuntime.session.is_dirty:
		LevelEditorRuntime.save_current()
	super()
