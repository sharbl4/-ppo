class_name Sheet
extends Overlay

## Шторка у края экрана. edge — откуда: TOP (по умолчанию: настройки, пауза) опускается
## сверху, BOTTOM — выезжает снизу (мелкие панели). Наверху шторки — заголовок с крестиком,
## у внутреннего края — ручка. Содержимое кладут в body; длинное — прокручивается,
## шторка не выше max_share экрана. Что не должно уезжать при прокрутке (вкладки) —
## в top_bar под заголовком или в bottom_bar под содержимым.
## Закрыть: крестик, касание по затемнению, Escape, «назад» телефона или смахнуть к её краю
## (сверху — вверх, снизу — вниз) за ручку или заголовок: дальше SHEET_DISMISS_SHARE высоты
## или быстрее SHEET_FLING_SPEED — закрывается, иначе плавно возвращается на место.
## «Меньше анимаций» — не выезжает, а проявляется.

enum Edge { TOP, BOTTOM }

## Откуда шторка: сверху или снизу. Ставить до open()
var edge: Edge = Edge.TOP:
	set(value):
		edge = value
		_arrange()
## Заголовок
var title: String = "":
	set(value):
		title = value
		_title_label.text = value
## Сюда кладут содержимое шторки
var body: VBoxContainer
## Под заголовком, не прокручивается (вкладки); пустая — не видна
var top_bar: VBoxContainer
## Нижние действия остаются доступны при прокрутке формы.
var bottom_bar: VBoxContainer
## Шторка не выше этой доли экрана
var max_share: float = UiTokens.SHEET_MAX_HEIGHT:
	set(value):
		max_share = value
		_layout()
## Желаемая ширина до учёта безопасной области.
var preferred_width: float = UiTokens.SHEET_WIDTH:
	set(value):
		preferred_width = value
		_layout()
## Высота всегда max_share экрана, а не по содержимому (вкладки разной длины — шторка
## не прыгает при переключении)
var fixed_height: bool = false:
	set(value):
		fixed_height = value
		_layout()
## Крестик «Закрыть»
var close_button: IconButton

var _panel: PanelContainer
var _column: VBoxContainer
var _header: HBoxContainer
var _grip: VBoxContainer
var _scroll: ScrollContainer
var _body_inset: MarginContainer
var _title_label: Label
var _safe_insets: Vector4
# На сколько px шторка сейчас сдвинута за свой край экрана (0 — открыта)
var _drop: float = 0.0:
	set(value):
		_drop = value
		_place()
var _drag_tween: Tween
var _dragging: bool = false
# Где был палец при касании относительно сдвига шторки, и скорость последнего движения к краю
var _drag_origin: float = 0.0
var _drag_speed: float = 0.0


func _init() -> void:
	super()
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	add_child(_panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_panel.add_child(_column)

	# Ручка: зона касания выше самой полоски
	_grip = VBoxContainer.new()
	_grip.name = "Grip"
	_grip.alignment = BoxContainer.ALIGNMENT_CENTER
	_grip.custom_minimum_size.y = UiTokens.SPACE_4
	_grip.mouse_filter = Control.MOUSE_FILTER_STOP
	_grip.gui_input.connect(_on_grip_input)
	var handle: Panel = Panel.new()
	handle.theme_type_variation = &"SheetHandle"
	handle.custom_minimum_size = Vector2(UiTokens.SHEET_HANDLE_WIDTH, UiTokens.SHEET_HANDLE_HEIGHT)
	handle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grip.add_child(handle)

	_header = HBoxContainer.new()
	_header.name = "Header"
	_header.mouse_filter = Control.MOUSE_FILTER_STOP
	_header.gui_input.connect(_on_grip_input)
	_title_label = Label.new()
	_title_label.theme_type_variation = &"LabelSubtitle"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header.add_child(_title_label)
	close_button = IconButton.new()
	close_button.name = "CloseButton"
	close_button.icon_name = &"x"
	close_button.sound = UiTokens.SOUND_BACK
	close_button.tooltip_text = "Закрыть"
	close_button.pressed.connect(close.bind(false))
	_header.add_child(close_button)

	top_bar = VBoxContainer.new()
	top_bar.name = "TopBar"
	top_bar.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	# Пустая не занимает места (и отступа в столбике): видна, когда в неё что-то положили
	top_bar.visible = false
	top_bar.child_entered_tree.connect(func(_child: Node) -> void: top_bar.visible = true)
	bottom_bar = VBoxContainer.new()
	bottom_bar.name = "BottomBar"
	bottom_bar.visible = false
	bottom_bar.child_entered_tree.connect(func(_child: Node) -> void: bottom_bar.visible = true)
	bottom_bar.minimum_size_changed.connect(_layout)

	_scroll = preload("res://ui/components/drag_scroll.gd").new()
	# Содержимое прокручивается при крайней тесноте и не расширяет панель за safe area.
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.get_v_scroll_bar().custom_minimum_size.x = UiTokens.SPACE_2
	_body_inset = MarginContainer.new()
	_body_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Рамки фокуса и масштаб кнопок остаются внутри области прокрутки.
	_body_inset.add_theme_constant_override(&"margin_left", UiTokens.SPACE_4)
	_body_inset.add_theme_constant_override(&"margin_right", UiTokens.SPACE_4)
	_body_inset.add_theme_constant_override(&"margin_top", UiTokens.SPACE_1)
	_body_inset.add_theme_constant_override(&"margin_bottom", UiTokens.SPACE_1)
	_body_inset.minimum_size_changed.connect(_layout)
	_scroll.add_child(_body_inset)
	body = VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_body_inset.add_child(body)
	_arrange()
	resized.connect(_layout)
	SafeArea.watch(self, _layout)


func focus_target() -> Control:
	return close_button


## Высота шторки: по содержимому, но не выше max_share экрана (fixed_height — ровно max_share)
func sheet_height() -> float:
	var safe_height: float = maxf(size.y - _safe_insets.y - _safe_insets.w, 0.0)
	if fixed_height:
		return safe_height * max_share
	var wanted: float = _panel.get_combined_minimum_size().y + _body_inset.get_combined_minimum_size().y
	return minf(wanted, safe_height * max_share)


## Порядок частей по направлению: ручка — у края, который смотрит в экран
func _arrange() -> void:
	if _column == null:
		return
	_panel.theme_type_variation = &"PanelSheetTop" if edge == Edge.TOP else &"PanelSheet"
	var order: Array[Control] = [_header, top_bar, _scroll, bottom_bar, _grip]
	if edge == Edge.BOTTOM:
		order = [_grip, _header, top_bar, _scroll, bottom_bar]
	for i: int in order.size():
		if order[i].get_parent() == null:
			_column.add_child(order[i])
		_column.move_child(order[i], i)
	_layout()


## В какую сторону по y шторка уходит за край: снизу — вниз (+1), сверху — вверх (−1)
func _away() -> float:
	return -1.0 if edge == Edge.TOP else 1.0


func _animate_in(parallel: Tween) -> void:
	_layout()
	_kill_drag_tween()
	if UiMotion.reduced():
		_drop = 0.0
		_panel.modulate.a = 0.0
		UiMotion.ease_property(parallel, _panel, ^"modulate:a", 1.0,
				UiMotion.fade_time(UiTokens.DURATION_SHEET), UiTokens.EASE_APPEAR)
		return
	_drop = _hidden_drop()
	UiMotion.ease_property(parallel, self, ^"_drop", 0.0, UiTokens.DURATION_SHEET, UiTokens.EASE_APPEAR)


func _animate_out(parallel: Tween) -> void:
	_kill_drag_tween()
	_dragging = false
	if UiMotion.reduced():
		UiMotion.ease_property(parallel, _panel, ^"modulate:a", 0.0,
				UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_LEAVE)
		return
	UiMotion.ease_property(parallel, self, ^"_drop", _hidden_drop(), UiTokens.DURATION_SMOOTH,
			UiTokens.EASE_LEAVE)


func _layout() -> void:
	if _panel == null:
		return
	_safe_insets = SafeArea.viewport_insets(get_viewport())
	var safe_width: float = maxf(size.x - _safe_insets.x - _safe_insets.z, 0.0)
	_panel.size = Vector2(minf(preferred_width, safe_width), sheet_height())
	_place()


## Насколько сдвинуть шторку, чтобы она целиком ушла за край (вместе с отступом выреза)
func _hidden_drop() -> float:
	return sheet_height() + (_safe_insets.y if edge == Edge.TOP else _safe_insets.w)


## Шторка у своего края по центру, сдвинута за край на _drop
func _place() -> void:
	if _panel == null:
		return
	var insets: Vector4 = _safe_insets
	var y: float = insets.y - _drop if edge == Edge.TOP \
			else size.y - insets.w - _panel.size.y + _drop
	_panel.position = Vector2(insets.x + maxf(size.x - insets.x - insets.z - _panel.size.x, 0.0) / 2.0, y)


func _kill_drag_tween() -> void:
	if _drag_tween != null:
		_drag_tween.kill()


## Смахивание к краю за ручку или заголовок (мышь; касание телефон присылает как мышь)
func _on_grip_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_kill_drag_tween()
			_dragging = true
			_drag_speed = 0.0
			_drag_origin = event.global_position.y - _away() * _drop
		elif _dragging:
			_dragging = false
			_release_drag()
	elif event is InputEventMouseMotion and _dragging:
		# От края шторка не тянется — она и так на месте
		_drop = maxf(_away() * (event.global_position.y - _drag_origin), 0.0)
		_drag_speed = _away() * event.velocity.y


func _release_drag() -> void:
	if _drop > sheet_height() * UiTokens.SHEET_DISMISS_SHARE or _drag_speed > UiTokens.SHEET_FLING_SPEED:
		close()
		return
	# Без пружины: перелёт оторвал бы шторку от края экрана
	_drag_tween = UiMotion.restart(self, _drag_tween)
	UiMotion.ease_property(_drag_tween, self, ^"_drop", 0.0, UiMotion.motion_time(UiTokens.DURATION_NORMAL),
			UiTokens.EASE_APPEAR)
