extends MenuScreen

## Экран редактора. Полотно и панель свойств работают с EditorSession;
## тайлы/объекты берутся из LevelTiles и LevelCatalog.

const BUTTON_SCENE: PackedScene = preload("res://ui/components/game_button.tscn")
const TUTORIAL_SCRIPT: GDScript = preload("res://ui/editor/editor_tutorial.gd")
const DOCK_TITLES: Array[String] = ["Палитра", "Инструменты", "Свойства", "Карта"]
const MODE_TITLES: Array[String] = ["Строить", "Править", "Удалить"]
const PALETTE_SCROLL_STEP: int = 120
const CATEGORY_ORDER: Array[int] = [LevelCatalog.Category.START, LevelCatalog.Category.BONUS,
		LevelCatalog.Category.ENEMY, LevelCatalog.Category.TRANSPORT,
		LevelCatalog.Category.HAZARD, LevelCatalog.Category.DECOR, LevelCatalog.Category.HINT]

@onready var header: ScreenHeader = %Header
@onready var toolbar: GridContainer = %Toolbar
@onready var canvas: EditorCanvas = %Canvas
@onready var status: Label = %Status
@onready var issue_list: VBoxContainer = %IssueList
@onready var property_list: VBoxContainer = %PropertyList
@onready var minimap: EditorMinimap = %Minimap
@onready var categories: HBoxContainer = %Categories
@onready var choices: HBoxContainer = %Choices
@onready var auto_save_timer: Timer = %AutoSaveTimer
@onready var _dock_slot: Control = %DockSlot
@onready var _drawer: PanelContainer = %Drawer
@onready var _pages: Control = %Pages
@onready var _dock_bar: HBoxContainer = %DockBar
var _tool_status: Label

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
var _dock_buttons: Array[GameButton] = []
var _drawer_toggle: IconButton
var _dock_page: int = -1
var _drawer_tween: Tween
var _drawer_height: float = 0.0:
	set(value):
		# Сохраняем нижнюю часть уровня в поле зрения при выезде панели.
		canvas.camera_center.y += (value - _drawer_height) / (2.0 * canvas.zoom)
		_drawer_height = value
		_dock_slot.custom_minimum_size.y = value


func _ready() -> void:
	header.back_pressed.connect(go_back)
	header.back_button.grab_focus()
	if LevelEditorRuntime.session == null:
		GameState.go_to_scene(UiRouter.previous(), true)
		return
	var session: EditorSession = LevelEditorRuntime.session
	_tool_status = Label.new()
	_tool_status.theme_type_variation = &"LabelCaption"
	if LevelEditorRuntime.campus_active:
		_build_campus_exercise(session)
		return
	header.get_node("Slot").add_child(_tool_status)
	header.title = session.data.title
	header.back_button.text = ""
	header.back_button.tooltip_text = "Назад"
	header.back_button.custom_minimum_size.x = UiTokens.TOUCH_MIN
	(header.get_node("Title") as Label).add_theme_font_size_override(&"font_size", UiTokens.FONT_SUBTITLE)
	canvas.bind_session(session)
	minimap.bind(canvas, session)
	session.selection_changed.connect(_refresh_properties)
	session.selection_changed.connect(_refresh_history)
	session.validation_changed.connect(_refresh_issues)
	session.changed.connect(_on_session_changed)
	auto_save_timer.timeout.connect(_auto_save)
	_build_toolbar()
	_build_dock()
	_build_categories()
	_refresh_choices()
	_refresh_properties()
	_update_tool_status()
	session.validate()
	if not Progress.is_done(&"editor_tutorial"):
		_show_tutorial()


func _build_campus_exercise(session: EditorSession) -> void:
	header.title = "Г‑415Г"
	header.back_button.text = "В класс"
	header.back_button.tooltip_text = "В класс"
	(header.get_node("Title") as Label).add_theme_font_size_override(&"font_size", UiTokens.FONT_SUBTITLE)
	canvas.exercise_cells = LevelEditorRuntime.CAMPUS.MISSING
	canvas.bind_session(session)
	canvas.tile_kind = LevelTiles.Kind.GROUND
	canvas.camera_center = Vector2(184, 91)
	canvas.zoom = 1.35
	var layout := header.get_parent()
	layout.add_child(_tool_status)
	layout.move_child(_tool_status, header.get_index() + 1)
	_tool_status.text = "Закрась 7 клеток → плейтест"
	var playtest := _add_button(header.get_node("Slot"), "Плейтест", &"play",
			_campus_playtest, GameButton.Variant.PRIMARY)
	playtest.name = "CampusPlaytest"


func _campus_playtest() -> void:
	if not LevelEditorRuntime.start_playtest(false, Vector2.ZERO):
		Toast.show_message(self, "Сначала заполни все выделенные клетки", &"info")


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


func _build_dock() -> void:
	for index: int in DOCK_TITLES.size():
		var button: GameButton = _add_button(_dock_bar, DOCK_TITLES[index], &"",
				_toggle_dock_page.bind(index), GameButton.Variant.SECONDARY)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_dock_buttons.append(button)
	_drawer_toggle = IconButton.new()
	_drawer_toggle.icon_name = &"layers"
	_drawer_toggle.tooltip_text = "Развернуть панель"
	_drawer_toggle.pressed.connect(_toggle_drawer)
	_dock_bar.add_child(_drawer_toggle)
	_drawer.offset_bottom = UiTokens.EDITOR_DRAWER_HEIGHT
	var panel_style: StyleBox = _drawer.get_theme_stylebox(&"panel").duplicate()
	panel_style.set_content_margin(SIDE_TOP, UiTokens.SPACE_2)
	panel_style.set_content_margin(SIDE_BOTTOM, UiTokens.SPACE_2)
	_drawer.add_theme_stylebox_override(&"panel", panel_style)
	for scroll: ScrollContainer in [_pages.get_node("Palette/CategoriesScroll"), %ChoicesScroll]:
		scroll.custom_minimum_size.y = UiTokens.BUTTON_HEIGHT + UiTokens.SPACE_4
		scroll.get_h_scroll_bar().custom_minimum_size.y = UiTokens.SPACE_1
		scroll.gui_input.connect(_scroll_palette.bind(scroll))
		_add_scroll_inset(scroll)
	for scroll: ScrollContainer in [_pages.get_node("Tools"), _pages.get_node("Properties"),
			_pages.get_node("Overview/IssuesScroll")]:
		scroll.get_v_scroll_bar().custom_minimum_size.x = UiTokens.SPACE_1
		_add_scroll_inset(scroll)


func _add_scroll_inset(scroll: ScrollContainer) -> void:
	var inset: StyleBoxEmpty = StyleBoxEmpty.new()
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		inset.set_content_margin(side, UiTokens.SPACE_1)
	scroll.add_theme_stylebox_override(&"panel", inset)


func _toggle_dock_page(index: int) -> void:
	_show_dock_page(-1 if _dock_page == index else index)


func _toggle_drawer() -> void:
	_show_dock_page(-1 if _dock_page >= 0 else 0)


func _show_dock_page(index: int) -> void:
	var opened: bool = index >= 0
	_dock_page = index
	for i: int in _dock_buttons.size():
		_dock_buttons[i].variant = GameButton.Variant.PRIMARY if i == index else GameButton.Variant.SECONDARY
	_drawer_toggle.icon_name = &"x" if opened else &"layers"
	_drawer_toggle.tooltip_text = "Свернуть панель" if opened else "Развернуть панель"
	if opened:
		for i: int in _pages.get_child_count():
			(_pages.get_child(i) as Control).visible = i == index
		_drawer.show()
	var target: float = UiTokens.EDITOR_DRAWER_HEIGHT if opened else 0.0
	_drawer_tween = UiMotion.restart(self, _drawer_tween)
	UiMotion.ease_property(_drawer_tween, self, ^"_drawer_height", target,
			UiMotion.motion_time(UiTokens.DURATION_SHEET), UiTokens.EASE_APPEAR)
	if not opened:
		_drawer_tween.tween_callback(_drawer.hide)


func _scroll_palette(event: InputEvent, scroll: ScrollContainer) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll.scroll_horizontal -= PALETTE_SCROLL_STEP
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll.scroll_horizontal += PALETTE_SCROLL_STEP
		else:
			return
		scroll.accept_event()


func _update_tool_status() -> void:
	var text: String = MODE_TITLES[canvas.tool_mode]
	if canvas.tool_mode == EditorCanvas.ToolMode.BUILD:
		var tool: String = str(LevelCatalog.get_entry(canvas.selected_type).get("title", ""))
		match canvas.tile_kind:
			LevelTiles.Kind.GROUND: tool = "Земля"
			LevelTiles.Kind.PLATFORM: tool = "Платформа"
			LevelTiles.Kind.WALL: tool = "Стена"
		if not tool.is_empty():
			text += " · " + tool
	_tool_status.text = text


func _add_mode_button(text: String, mode: EditorCanvas.ToolMode, icon_name: StringName,
		variant: GameButton.Variant = GameButton.Variant.SECONDARY) -> void:
	var button: GameButton = _make_button(text, icon_name, variant)
	button.toggle_mode = true
	button.button_pressed = mode == EditorCanvas.ToolMode.BUILD
	button.pressed.connect(_set_mode.bind(mode))
	toolbar.add_child(button)
	_compact_tool_button(button)
	_mode_buttons[mode] = button


func _set_mode(mode: EditorCanvas.ToolMode) -> void:
	canvas.tool_mode = mode
	for button_mode: int in _mode_buttons:
		(_mode_buttons[button_mode] as GameButton).button_pressed = button_mode == mode
	_update_tool_status()


func _build_categories() -> void:
	_add_tile_button("Земля", &"layers", LevelTiles.Kind.GROUND)
	_add_tile_button("Платформа", &"", LevelTiles.Kind.PLATFORM)
	_add_tile_button("Стена", &"house", LevelTiles.Kind.WALL)
	for category: int in CATEGORY_ORDER:
		var button: GameButton = _make_button(LevelCatalog.CATEGORY_TITLES[category], &"",
				GameButton.Variant.SECONDARY)
		button.toggle_mode = true
		button.button_pressed = category == _category
		button.pressed.connect(_select_category.bind(category, button))
		categories.add_child(button)


func _add_tile_button(text: String, icon_name: StringName, kind: int) -> void:
	var button: GameButton = _make_button(text, icon_name, GameButton.Variant.SECONDARY)
	button.toggle_mode = true
	button.pressed.connect(_select_tile.bind(kind, button))
	categories.add_child(button)


func _select_category(category: int, button: GameButton) -> void:
	_category = category
	for child: Node in categories.get_children():
		if child is GameButton and (child as GameButton).toggle_mode:
			(child as GameButton).button_pressed = child == button
	canvas.tile_kind = -1
	var types: Array[String] = LevelCatalog.palette_types(_category)
	if not types.is_empty():
		canvas.selected_type = types[0]
	_set_mode(EditorCanvas.ToolMode.BUILD)
	_refresh_choices()


func _refresh_choices() -> void:
	for child: Node in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	%ChoicesScroll.scroll_horizontal = 0
	for type: String in LevelCatalog.palette_types(_category):
		var entry: Dictionary = LevelCatalog.get_entry(type)
		var button: GameButton = _make_button(entry["title"], StringName(entry["icon"]),
				GameButton.Variant.SECONDARY)
		button.toggle_mode = true
		button.button_pressed = canvas.selected_type == type
		button.set_meta(&"object_type", type)
		button.pressed.connect(_select_type.bind(type))
		choices.add_child(button)


func _select_type(type: String) -> void:
	canvas.selected_type = type
	canvas.tile_kind = -1
	for child: Node in choices.get_children():
		(child as GameButton).button_pressed = child.get_meta(&"object_type") == type
	_set_mode(EditorCanvas.ToolMode.BUILD)


func _select_tile(kind: int, button: GameButton) -> void:
	canvas.tile_kind = kind
	canvas.selected_type = ""
	for child: Node in categories.get_children():
		if child is GameButton:
			(child as GameButton).button_pressed = child == button
	for child: Node in choices.get_children():
		(child as GameButton).button_pressed = false
	_set_mode(EditorCanvas.ToolMode.BUILD)


func _refresh_properties() -> void:
	for child: Node in property_list.get_children():
		child.queue_free()
	var item: Dictionary = LevelEditorRuntime.session.selected
	if item.is_empty():
		var hint: Label = Label.new()
		hint.text = "Выбери объект на поле в режиме «Править»."
		hint.theme_type_variation = &"LabelCaption"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		property_list.add_child(hint)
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
	for issue: LevelIssue in values:
		var label: Label = Label.new()
		label.text = "• " + issue.text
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
		_show_dock_page(3)


func _open_playtest_sheet() -> void:
	var sheet: Sheet = Sheet.new()
	sheet.edge = Sheet.Edge.BOTTOM
	sheet.title = "Плейтест"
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
	_tutorial_label = Label.new()
	_tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_sheet.body.add_child(_tutorial_label)
	var row: HBoxContainer = HBoxContainer.new()
	_tutorial_sheet.bottom_bar.add_child(row)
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
	var pointer: Vector2 = canvas.get_local_mouse_position()
	if not Rect2(Vector2.ZERO, canvas.size).has_point(pointer):
		pointer = canvas.size * 0.5
	var at: Vector2i = canvas.cell_at(pointer)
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
	if parent == toolbar:
		_compact_tool_button(button)
	return button


func _compact_tool_button(button: GameButton) -> void:
	button.icon_name = &""
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override(&"font_size", UiTokens.FONT_CAPTION)


func _unhandled_input(event: InputEvent) -> void:
	if LevelEditorRuntime.campus_active:
		super(event)
		return
	if LevelEditorRuntime.session == null:
		return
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


func cancel_pressed() -> void:
	if _dock_page >= 0:
		_show_dock_page(-1)
	else:
		super()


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
	if LevelEditorRuntime.campus_active:
		LevelEditorRuntime.leave_campus()
		return
	if LevelEditorRuntime.session != null and LevelEditorRuntime.session.is_dirty:
		LevelEditorRuntime.save_current()
	super()
