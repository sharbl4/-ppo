class_name SegmentedTabs
extends PanelContainer

## Вкладки-сегменты: в ряд кнопки с названиями, под выбранной — зелёный индикатор,
## он плавно переезжает к новой. Страницы — дети узла pages (обычный Control, не контейнер:
## страницы растянуты на него целиком); новая страница въезжает со стороны перехода
## и проявляется. «Меньше анимаций» — индикатор сразу на месте, страница только проявляется.
## С клавиатуры и пульта — стрелки влево/вправо между вкладками, Enter — выбрать.

## Выбрана вкладка index (не при начальной настройке)
signal tab_changed(index: int)

## Названия вкладок
@export var tabs: PackedStringArray = []:
	set(value):
		tabs = value
		if is_node_ready():
			_build()
## Узел со страницами: ребёнок i — страница вкладки i
@export var pages: Control

## Выбранная вкладка
var current: int = 0

var _area: Control
var _row: HBoxContainer
var _indicator: Panel
var _buttons: Array[GameButton] = []
var _indicator_tween: Tween
var _page_tween: Tween


func _init() -> void:
	theme_type_variation = &"SegmentTrack"


func _ready() -> void:
	_area = Control.new()
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_area)
	_indicator = Panel.new()
	_indicator.theme_type_variation = &"SegmentIndicator"
	_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(_indicator)
	_row = HBoxContainer.new()
	_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_row.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	_row.minimum_size_changed.connect(_fit_area)
	_area.add_child(_row)
	_area.resized.connect(_snap_indicator)
	_build()


## Выбрать вкладку (как нажатие): индикатор переезжает, страница меняется, сигнал
func select(index: int) -> void:
	if index < 0 or index >= _buttons.size() or index == current:
		return
	var direction: float = signf(index - current)
	current = index
	_move_indicator(true)
	_show_page(direction)
	tab_changed.emit(index)


## Кнопка вкладки (для фокуса и тестов)
func get_tab_button(index: int) -> GameButton:
	return _buttons[index]


func _build() -> void:
	for button: GameButton in _buttons:
		button.queue_free()
	_buttons.clear()
	for i: int in tabs.size():
		var button: GameButton = GameButton.new()
		button.text = tabs[i]
		button.variant = GameButton.Variant.GHOST
		button.size_preset = GameButton.Size.SMALL
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(select.bind(i))
		_row.add_child(button)
		_buttons.append(button)
	current = clampi(current, 0, maxi(tabs.size() - 1, 0))
	_show_page(0.0)
	_snap_indicator.call_deferred()


func _fit_area() -> void:
	_area.custom_minimum_size = _row.get_combined_minimum_size()


func _snap_indicator() -> void:
	_move_indicator(false)


## Индикатор — под выбранной кнопкой; animate — плавно
func _move_indicator(animate: bool) -> void:
	if _buttons.is_empty():
		_indicator.visible = false
		return
	_indicator.visible = true
	var target: Control = _buttons[current]
	var rect: Rect2 = Rect2(target.position, target.size)
	_indicator_tween = UiMotion.restart(self, _indicator_tween)
	var time: float = UiMotion.motion_time(UiTokens.DURATION_NORMAL) if animate else 0.0
	_indicator_tween.set_parallel(true)
	UiMotion.ease_property(_indicator_tween, _indicator, ^"position", rect.position, time, UiTokens.EASE_CHANGE)
	UiMotion.ease_property(_indicator_tween, _indicator, ^"size", rect.size, time, UiTokens.EASE_CHANGE)


## Показать страницу current; direction — откуда въезжает (−1 слева, 1 справа, 0 — без сдвига)
func _show_page(direction: float) -> void:
	if pages == null:
		return
	var page: Control = null
	for i: int in pages.get_child_count():
		var child: Control = pages.get_child(i) as Control
		if child == null:
			continue
		child.visible = i == current
		if i == current:
			page = child
	if page == null:
		return
	_page_tween = UiMotion.restart(self, _page_tween)
	page.modulate.a = 0.0 if direction != 0.0 else 1.0
	var shift: float = 0.0 if UiMotion.reduced() else direction * UiTokens.PAGE_SHIFT
	page.position.x = shift
	_page_tween.set_parallel(true)
	UiMotion.ease_property(_page_tween, page, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
	UiMotion.ease_property(_page_tween, page, ^"position:x", 0.0,
			UiMotion.motion_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
