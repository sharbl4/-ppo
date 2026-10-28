class_name Dialog
extends Overlay

## Диалог «Да / Отмена» по центру экрана: заголовок, текст, две кнопки. Фокус на «Отмена» —
## случайный Enter ничего не сделает. «Да» — основная кнопка (danger — красная: сброс,
## удаление). Появляется с масштаба DIALOG_APPEAR_SCALE с пружиной, уходит быстро.
## Касание по затемнению диалог не закрывает (выбор нужен явный), Escape и «назад» — закрывают
## как «Отмена». Открыть: Dialog.ask() (на экране меню — MenuScreen.confirm()).

## Нажата «Да» (окно к этому времени уже закрывается)
signal confirmed
## Закрыли без «Да»: «Отмена», Escape, «назад» телефона
signal canceled

## Заголовок
var title: String = "":
	set(value):
		title = value
		_title_label.text = value
## Текст под заголовком
var text: String = "":
	set(value):
		text = value
		_text_label.text = value
		_text_label.visible = value != ""
## Надпись на «Да»
var ok_text: String = "Да":
	set(value):
		ok_text = value
		_ok_button.text = value
## «Да» — красная (опасное действие)
var danger: bool = false:
	set(value):
		danger = value
		_ok_button.variant = GameButton.Variant.DANGER if value else GameButton.Variant.PRIMARY

var _panel: PanelContainer
var _title_label: Label
var _text_label: Label
var _ok_button: GameButton
var _cancel_button: GameButton
var _confirming: bool = false


func _init() -> void:
	super()
	close_on_backdrop = false
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.theme_type_variation = &"PanelDialog"
	_panel.resized.connect(func() -> void: UiMotion.center_pivot(_panel))
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_panel.add_child(column)
	_title_label = _make_label(&"LabelSubtitle")
	column.add_child(_title_label)
	_text_label = _make_label(&"")
	_text_label.visible = false
	column.add_child(_text_label)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	column.add_child(row)
	_cancel_button = _make_button("Отмена", GameButton.Variant.SECONDARY, UiTokens.SOUND_BACK)
	_cancel_button.name = "CancelButton"
	_cancel_button.pressed.connect(_on_cancel_pressed)
	row.add_child(_cancel_button)
	_ok_button = _make_button(ok_text, GameButton.Variant.PRIMARY, UiTokens.SOUND_PRESS)
	_ok_button.name = "OkButton"
	_ok_button.pressed.connect(_on_ok_pressed)
	row.add_child(_ok_button)
	resized.connect(_fit_width)


## Открыть диалог поверх host: заголовок, текст, «Да» с надписью ok_text и «Отмена».
## on_ok — по «Да». danger — «Да» красная. Закрыли любым способом — удаляется сам
static func ask(host: Node, dialog_title: String, dialog_text: String, ok: String, on_ok: Callable,
		is_danger: bool = false) -> Dialog:
	var dialog: Dialog = Dialog.new()
	dialog.title = dialog_title
	dialog.text = dialog_text
	dialog.ok_text = ok
	dialog.danger = is_danger
	dialog.confirmed.connect(on_ok)
	dialog.open(host)
	return dialog


func get_ok_button() -> GameButton:
	return _ok_button


func get_cancel_button() -> GameButton:
	return _cancel_button


func focus_target() -> Control:
	return _cancel_button


## Закрыли не через «Да» — это отмена
func close(play_sound: bool = true) -> void:
	if is_open and not _confirming:
		canceled.emit()
	super(play_sound)


func _animate_in(parallel: Tween) -> void:
	_panel.modulate.a = 0.0
	_panel.scale = Vector2.ONE * (1.0 if UiMotion.reduced() else UiTokens.DIALOG_APPEAR_SCALE)
	UiMotion.ease_property(parallel, _panel, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_FAST), UiTokens.EASE_APPEAR)
	UiMotion.spring_property(parallel, _panel, ^"scale", Vector2.ONE)


func _animate_out(parallel: Tween) -> void:
	UiMotion.ease_property(parallel, _panel, ^"modulate:a", 0.0,
			UiMotion.fade_time(UiTokens.DURATION_FAST), UiTokens.EASE_LEAVE)
	UiMotion.ease_property(parallel, _panel, ^"scale", Vector2.ONE * UiTokens.DIALOG_APPEAR_SCALE,
			UiMotion.motion_time(UiTokens.DURATION_FAST), UiTokens.EASE_LEAVE)


func _make_label(variation: StringName) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _make_button(label: String, button_variant: GameButton.Variant, button_sound: StringName) -> GameButton:
	var button: GameButton = GameButton.new()
	button.text = label
	button.variant = button_variant
	button.sound = button_sound
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


## Ширина — DIALOG_WIDTH, на узком экране — экран минус поля
func _fit_width() -> void:
	_panel.custom_minimum_size.x = minf(UiTokens.DIALOG_WIDTH, size.x - UiTokens.SPACE_4 * 2)


func _on_ok_pressed() -> void:
	if not is_open:
		return
	# Сначала закрываемся: обработчик «Да» волен сам поставить фокус куда нужно
	_confirming = true
	close(false)
	confirmed.emit()


func _on_cancel_pressed() -> void:
	close(false)
