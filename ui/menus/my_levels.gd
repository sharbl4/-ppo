extends MenuScreen

## Библиотека пользовательских уровней: выбор, создание и управление черновиками.

const BUTTON_SCENE: PackedScene = preload("res://ui/components/game_button.tscn")
const CARD_SCENE: PackedScene = preload("res://ui/components/card.tscn")
const EDITOR_SCENE: String = "res://ui/editor/editor_screen.tscn"

@onready var header: ScreenHeader = %Header
@onready var create_button: GameButton = %CreateButton
@onready var import_button: GameButton = %ImportButton
@onready var list: VBoxContainer = %LevelList
@onready var empty_state: Label = %EmptyState
@onready var detail_title: Label = %DetailTitle
@onready var detail_subtitle: Label = %DetailSubtitle
@onready var detail_status: Label = %DetailStatus
@onready var actions: VBoxContainer = %Actions
@onready var _detail_scroll: ScrollContainer = %DetailScroll

var selected_id: String = ""
var _create_district: String = "central"
var _districts: Array[String] = []
var _edit_button: GameButton


func _ready() -> void:
	Sfx.music.zone(self, &"menu")
	_detail_scroll.get_v_scroll_bar().custom_minimum_size.x = UiTokens.SPACE_2
	header.back_pressed.connect(go_back)
	create_button.pressed.connect(_show_create_sheet)
	import_button.pressed.connect(_show_import_sheet)
	_build_actions()
	_refresh_list()
	_refresh_details()


func _build_actions() -> void:
	actions.add_child(_make_button("Играть", &"play", _play_selected,
			GameButton.Variant.PRIMARY))
	_edit_button = _make_button("Править", &"pencil-ruler", _edit_selected)
	actions.add_child(_edit_button)
	actions.add_child(_make_button("Переименовать", &"pencil-ruler", _rename_selected,
			GameButton.Variant.SECONDARY))
	actions.add_child(_make_button("Дублировать", &"layers", _duplicate_selected,
			GameButton.Variant.SECONDARY))
	actions.add_child(_make_button("Удалить", &"trash-2", _delete_selected,
			GameButton.Variant.DANGER))
	actions.add_child(_make_button("Код уровня", &"info", _share_selected,
			GameButton.Variant.SECONDARY))


func _refresh_list() -> void:
	for child: Node in list.get_children():
		child.queue_free()
	var levels: Array[LevelData] = LevelEditorRuntime.repository.list_levels()
	empty_state.visible = levels.is_empty()
	for data: LevelData in levels:
		var card: Card = CARD_SCENE.instantiate()
		card.interactive = true
		card.selected = data.id == selected_id
		card.pressed.connect(_select_level.bind(data.id))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
		var labels: VBoxContainer = VBoxContainer.new()
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title: Label = Label.new()
		title.text = data.title
		title.theme_type_variation = &"LabelBold"
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		labels.add_child(title)
		var subtitle: Label = Label.new()
		subtitle.text = _district_name(data.district) + " · " + ("пройден автором" if data.verified else "черновик")
		subtitle.theme_type_variation = &"LabelSmall"
		labels.add_child(subtitle)
		row.add_child(labels)
		var badge: Badge = Badge.new()
		badge.tone = Badge.Tone.PRIMARY if data.verified else Badge.Tone.NEUTRAL
		badge.text = "✓" if data.verified else "…"
		row.add_child(badge)
		card.add_child(row)
		list.add_child(card)
	if not selected_id.is_empty() and LevelEditorRuntime.repository.load_level(selected_id) == null:
		selected_id = ""
	if selected_id.is_empty() and not levels.is_empty():
		selected_id = levels[0].id
	_refresh_details()


func _select_level(level_id: String) -> void:
	selected_id = level_id
	_detail_scroll.scroll_vertical = 0
	_refresh_list()


func _refresh_details() -> void:
	var data: LevelData = LevelEditorRuntime.repository.load_level(selected_id) if not selected_id.is_empty() else null
	var has_level: bool = data != null
	actions.visible = has_level
	for child: Node in actions.get_children():
		(child as GameButton).disabled = not has_level
	_edit_button.disabled = not has_level or not Progress.editor_access
	detail_title.text = data.title if has_level else "Выбери уровень"
	detail_subtitle.text = _district_name(data.district) if has_level else "Уровни хранятся на устройстве"
	if not has_level:
		detail_status.text = "Создай уровень или выбери его в списке." if Progress.editor_access \
				else "Редактор можно открыть в компьютерном классе главы «Бедные люди»."
		return
	var validator: LevelValidator = LevelValidator.new(1.2)
	var issues: Array[LevelIssue] = validator.validate(data)
	var errors: int = 0
	for issue: LevelIssue in issues:
		if issue.is_error():
			errors += 1
	detail_status.text = "Пройден автором" if data.verified else "Ошибок: %d · замечаний: %d" \
				% [errors, issues.size() - errors]


func _show_create_sheet() -> void:
	if not Progress.editor_access:
		Toast.show_message(self, "Загляни в компьютерный класс главы «Бедные люди»", &"lock")
		return
	_districts.clear()
	for item: Dictionary in ShopCatalog.items_of(ShopCatalog.LOCATION):
		if LevelEditorRuntime.repository.can_use_district(item["id"]):
			_districts.append(item["id"])
	if _districts.is_empty():
		Toast.show_message(self, "Сначала пройди уровень в нужном округе", &"lock")
		return
	_create_district = _districts[0]
	var sheet: Sheet = Sheet.new()
	sheet.title = "Новый уровень"
	var label: Label = Label.new()
	label.text = "Название"
	label.theme_type_variation = &"LabelCaption"
	sheet.body.add_child(label)
	var title: LineEdit = LineEdit.new()
	title.placeholder_text = "Например, Любинский проспект"
	title.max_length = 48
	title.text = "Новый уровень"
	sheet.body.add_child(title)
	var location_label: Label = Label.new()
	location_label.text = "Локация"
	location_label.theme_type_variation = &"LabelCaption"
	sheet.body.add_child(location_label)
	if _districts.size() == 1:
		var location: Label = Label.new()
		location.text = _district_name(_create_district)
		location.theme_type_variation = &"LabelBold"
		sheet.body.add_child(location)
	else:
		var location: OptionButton = load("res://ui/components/sound_option_button.gd").new()
		for district: String in _districts:
			location.add_item(_district_name(district))
		location.select(0)
		location.item_selected.connect(func(index: int) -> void: _create_district = _districts[index])
		sheet.body.add_child(location)
	var create: GameButton = _make_button("Создать", &"pencil-ruler", _create_level.bind(title, sheet))
	sheet.bottom_bar.add_child(create)
	title.text_submitted.connect(_create_level.bind(title, sheet).unbind(1))
	sheet.open(self)
	title.grab_focus()
	title.select_all()


func _create_level(title: LineEdit, sheet: Sheet) -> void:
	if not sheet.is_open:
		return
	if not LevelEditorRuntime.create_level(title.text, _create_district):
		Toast.show_message(self, "Не удалось создать уровень", &"info")
		return
	sheet.close()
	GameState.go_to_scene(EDITOR_SCENE)


func _edit_selected() -> void:
	if not Progress.editor_access:
		return
	if not LevelEditorRuntime.open_level(selected_id):
		Toast.show_message(self, "Не удалось открыть уровень", &"info")
		_refresh_list()
		return
	GameState.go_to_scene(EDITOR_SCENE)


func _share_selected() -> void:
	var data: LevelData = LevelEditorRuntime.repository.load_level(selected_id)
	if data == null:
		return
	var code: String = LevelEditorRuntime.encode_share_code(data)
	if code.is_empty():
		Toast.show_message(self, "Уровень слишком велик для кода обмена", &"info")
		return
	var sheet: Sheet = Sheet.new()
	sheet.title = "Код уровня"
	sheet.max_share = 0.8
	var note: Label = Label.new()
	note.text = "Передай эту строку другу. Код содержит только данные уровня."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet.body.add_child(note)
	var code_text: TextEdit = _make_code_field()
	code_text.text = code
	code_text.editable = false
	code_text.selecting_enabled = true
	sheet.body.add_child(code_text)
	var copy: GameButton = _make_button("Скопировать", &"layers", func() -> void:
		DisplayServer.clipboard_set(code)
		Toast.show_message(self, "Код скопирован", &"check"))
	sheet.bottom_bar.add_child(copy)
	sheet.open(self)


func _show_import_sheet() -> void:
	var sheet: Sheet = Sheet.new()
	sheet.title = "Импорт уровня"
	var note: Label = Label.new()
	note.text = "Вставь код уровня. Локации открываются за прохождение."
	note.theme_type_variation = &"LabelCaption"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet.body.add_child(note)
	var code_text: TextEdit = _make_code_field()
	code_text.placeholder_text = "OMSK1.…"
	sheet.body.add_child(code_text)
	var import_button: GameButton = _make_button("Импортировать", &"check",
		func() -> void: _import_code(code_text.text, sheet))
	sheet.bottom_bar.add_child(import_button)
	sheet.open(self)
	code_text.grab_focus()


func _make_code_field() -> TextEdit:
	var field: TextEdit = TextEdit.new()
	field.custom_minimum_size.y = UiTokens.SPACE_7 * 2
	var field_style: StyleBox = get_theme_stylebox(&"normal", &"LineEdit")
	field.add_theme_stylebox_override(&"normal", field_style)
	field.add_theme_stylebox_override(&"read_only", field_style)
	field.add_theme_stylebox_override(&"focus", get_theme_stylebox(&"focus", &"LineEdit"))
	field.add_theme_color_override(&"font_color", UiTokens.INK)
	field.add_theme_color_override(&"font_readonly_color", UiTokens.INK)
	field.add_theme_color_override(&"font_placeholder_color", UiTokens.TEXT_MUTED)
	field.add_theme_color_override(&"caret_color", UiTokens.INK)
	return field


func _import_code(code: String, sheet: Sheet) -> void:
	var imported: LevelData = LevelEditorRuntime.import_share_code(code)
	if imported == null:
		var text: String = "Код не принят"
		if not LevelEditorRuntime.last_import_issues.is_empty():
			text = LevelEditorRuntime.last_import_issues[0].text
		Toast.show_message(self, text, &"info")
		return
	selected_id = imported.id
	sheet.close()
	_refresh_list()


func _play_selected() -> void:
	if not LevelEditorRuntime.open_level(selected_id) \
			or not LevelEditorRuntime.start_playtest(false, Vector2.ZERO, "res://ui/menus/my_levels.tscn"):
		Toast.show_message(self, "Не удалось запустить уровень", &"info")


func _rename_selected() -> void:
	var data: LevelData = LevelEditorRuntime.repository.load_level(selected_id)
	if data == null:
		return
	_open_text_sheet("Переименовать", data.title, "Сохранить", func(text: String) -> void:
		if LevelEditorRuntime.repository.rename_level(selected_id, text):
			_refresh_list())


func _duplicate_selected() -> void:
	var copy: LevelData = LevelEditorRuntime.repository.duplicate_level(selected_id)
	if copy == null:
		Toast.show_message(self, "Не удалось дублировать уровень", &"info")
		return
	selected_id = copy.id
	_refresh_list()


func _delete_selected() -> void:
	var data: LevelData = LevelEditorRuntime.repository.load_level(selected_id)
	if data == null:
		return
	var id: String = selected_id
	confirm("Удалить уровень?", "«%s» будет удалён с устройства." % data.title, "Удалить",
		func() -> void:
			LevelEditorRuntime.repository.delete_level(id)
			selected_id = ""
			_refresh_list(), true)


func _open_text_sheet(title_text: String, initial: String, action_text: String,
		callback: Callable) -> void:
	var sheet: Sheet = Sheet.new()
	sheet.title = title_text
	sheet.max_share = 0.6
	var input: LineEdit = LineEdit.new()
	input.text = initial
	input.max_length = 48
	sheet.body.add_child(input)
	var save: GameButton = _make_button(action_text, &"check", func() -> void:
		callback.call(input.text)
		sheet.close())
	sheet.bottom_bar.add_child(save)
	sheet.open(self)
	input.grab_focus()
	input.select_all()


func _district_name(id: String) -> String:
	var item: Dictionary = ShopCatalog.find(id)
	return str(item.get("name", "Локация"))


func _make_button(text: String, icon_name: StringName, callback: Callable,
		variant: GameButton.Variant = GameButton.Variant.PRIMARY) -> GameButton:
	var button: GameButton = BUTTON_SCENE.instantiate()
	button.text = text
	button.icon_name = icon_name
	button.variant = variant
	button.size_preset = GameButton.Size.SMALL
	button.pressed.connect(callback)
	return button
