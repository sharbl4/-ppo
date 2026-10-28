class_name Sheet
extends Overlay

## Шторка снизу (настройки, выбор): выезжает снизу, сверху ручка и заголовок с крестиком.
## Содержимое кладут в body; длинное — прокручивается, шторка не выше SHEET_MAX_HEIGHT экрана.
## Закрыть: крестик, касание по затемнению, Escape, «назад» телефона или смахнуть вниз за
## ручку/заголовок (дальше SHEET_DISMISS_SHARE высоты или быстрее SHEET_FLING_SPEED —
## закрывается, иначе плавно возвращается на место).
## «Меньше анимаций» — не выезжает, а проявляется.

## Заголовок
var title: String = "":
	set(value):
		title = value
		_title_label.text = value
## Сюда кладут содержимое шторки
var body: VBoxContainer
## Крестик «Закрыть»
var close_button: IconButton

var _panel: PanelContainer
var _grip: VBoxContainer
var _title_label: Label
# На сколько px шторка сейчас ниже своего места (0 — открыта)
var _drop: float = 0.0:
	set(value):
		_drop = value
		_place()
var _drag_tween: Tween
var _dragging: bool = false
# Где был палец при касании относительно сдвига шторки, и скорость последнего движения
var _drag_origin: float = 0.0
var _drag_speed: float = 0.0


func _init() -> void:
	super()
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.theme_type_variation = &"PanelSheet"
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_panel.add_child(column)

	_grip = VBoxContainer.new()
	_grip.name = "Grip"
	_grip.mouse_filter = Control.MOUSE_FILTER_STOP
	_grip.gui_input.connect(_on_grip_input)
	column.add_child(_grip)
	var handle: Panel = Panel.new()
	handle.theme_type_variation = &"SheetHandle"
	handle.custom_minimum_size = Vector2(UiTokens.SHEET_HANDLE_WIDTH, UiTokens.SHEET_HANDLE_HEIGHT)
	handle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grip.add_child(handle)
	var header: HBoxContainer = HBoxContainer.new()
	_grip.add_child(header)
	_title_label = Label.new()
	_title_label.theme_type_variation = &"LabelSubtitle"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_title_label)
	close_button = IconButton.new()
	close_button.name = "CloseButton"
	close_button.icon_name = &"x"
	close_button.sound = UiTokens.SOUND_BACK
	close_button.tooltip_text = "Закрыть"
	close_button.pressed.connect(close.bind(false))
	header.add_child(close_button)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	body = VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	body.minimum_size_changed.connect(_layout)
	scroll.add_child(body)
	resized.connect(_layout)


func focus_target() -> Control:
	return close_button


## Высота шторки: по содержимому, но не выше SHEET_MAX_HEIGHT экрана
func sheet_height() -> float:
	var wanted: float = _panel.get_combined_minimum_size().y + body.get_combined_minimum_size().y
	return minf(wanted, size.y * UiTokens.SHEET_MAX_HEIGHT)


func _animate_in(parallel: Tween) -> void:
	_layout()
	_kill_drag_tween()
	if UiMotion.reduced():
		_drop = 0.0
		_panel.modulate.a = 0.0
		UiMotion.ease_property(parallel, _panel, ^"modulate:a", 1.0,
				UiMotion.fade_time(UiTokens.DURATION_SHEET), UiTokens.EASE_APPEAR)
		return
	_drop = sheet_height()
	UiMotion.ease_property(parallel, self, ^"_drop", 0.0, UiTokens.DURATION_SHEET, UiTokens.EASE_APPEAR)


func _animate_out(parallel: Tween) -> void:
	_kill_drag_tween()
	_dragging = false
	if UiMotion.reduced():
		UiMotion.ease_property(parallel, _panel, ^"modulate:a", 0.0,
				UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_LEAVE)
		return
	UiMotion.ease_property(parallel, self, ^"_drop", sheet_height(), UiTokens.DURATION_SMOOTH,
			UiTokens.EASE_LEAVE)


func _layout() -> void:
	if _panel == null:
		return
	_panel.size = Vector2(minf(UiTokens.SHEET_WIDTH, size.x), sheet_height())
	_place()


## Шторка у нижнего края по центру, ниже на _drop
func _place() -> void:
	if _panel == null:
		return
	_panel.position = Vector2((size.x - _panel.size.x) / 2.0, size.y - _panel.size.y + _drop)


func _kill_drag_tween() -> void:
	if _drag_tween != null:
		_drag_tween.kill()


## Смахивание вниз за ручку или заголовок (мышь; касание телефон присылает как мышь)
func _on_grip_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_kill_drag_tween()
			_dragging = true
			_drag_speed = 0.0
			_drag_origin = event.global_position.y - _drop
		elif _dragging:
			_dragging = false
			_release_drag()
	elif event is InputEventMouseMotion and _dragging:
		# Вверх шторка не тянется — она и так на месте
		_drop = maxf(event.global_position.y - _drag_origin, 0.0)
		_drag_speed = event.velocity.y


func _release_drag() -> void:
	if _drop > sheet_height() * UiTokens.SHEET_DISMISS_SHARE or _drag_speed > UiTokens.SHEET_FLING_SPEED:
		close()
		return
	# Без пружины: перелёт вверх оторвал бы шторку от края экрана
	_drag_tween = UiMotion.restart(self, _drag_tween)
	UiMotion.ease_property(_drag_tween, self, ^"_drop", 0.0, UiMotion.motion_time(UiTokens.DURATION_NORMAL),
			UiTokens.EASE_APPEAR)
