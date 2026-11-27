class_name Carousel
extends EdgeFade

## Карусель карточек: текущая — в центре и крупнее, соседние — меньше
## (CAROUSEL_SIDE_SCALE) и бледнее. Листается пальцем или мышью (быстрый взмах —
## на соседнюю, даже если сдвиг мал), стрелками клавиатуры и пульта и через select().
## Касание текущей карточки — item_activated, касание соседней — она едет в центр.
## Переезд — пружиной; «Меньше анимаций» — сразу. Карточки кладут через add_item():
## размер им ставит карусель, касания ловит она сама (у карточек — IGNORE).
## К левому и правому краю карточки мягко тают (EdgeFade), за края не залезают
## (под стрелки).

## Текущая карточка сменилась (листанием, касанием соседней, стрелкой или select())
signal current_changed(index: int)
## Текущую карточку выбрали: касание по ней, Enter
signal item_activated(index: int)

## Размер карточки
@export var card_size: Vector2 = Vector2(UiTokens.CAROUSEL_CARD_WIDTH, UiTokens.CAROUSEL_CARD_HEIGHT)

## Текущая карточка
var current: int = 0

var _items: Array[Control] = []
# Где карусель сейчас: дробный номер карточки в центре (во время переезда — между)
var _shown: float = 0.0:
	set(value):
		_shown = value
		_place()
var _tween: Tween
var _pressed: bool = false
var _dragging: bool = false
var _press_x: float = 0.0
var _drag_from: float = 0.0
var _drag_speed: float = 0.0
var _pan_steps := 0.0
# Рисунок самой карусели — маска, поэтому рамка фокуса рисуется отдельно.
var _frame: Control = Control.new()


func _init() -> void:
	super()
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame, false, Node.INTERNAL_MODE_BACK)
	focus_entered.connect(_frame.queue_redraw)
	focus_exited.connect(_frame.queue_redraw)
	resized.connect(_fit_frame)
	resized.connect(_place)


## Добавить карточку в конец
func add_item(item: Control) -> void:
	item.custom_minimum_size = card_size
	item.size = card_size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Control in item.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Подписи с переносом пересчитывают высоту, когда узнают ширину, — подгоняем размер
	item.minimum_size_changed.connect(_place, CONNECT_DEFERRED)
	_items.append(item)
	add_child(item)
	_place()


## Убрать все карточки
func clear_items() -> void:
	if _tween != null:
		_tween.kill()
	_pressed = false
	_dragging = false
	for item: Control in _items:
		remove_child(item)
		item.queue_free()
	_items.clear()
	current = 0
	_shown = 0.0


func item_count() -> int:
	return _items.size()


func get_item(index: int) -> Control:
	return _items[index]


## Сделать карточку index текущей. animate — переезд пружиной (иначе сразу)
func select(index: int, animate: bool = true) -> void:
	if _items.is_empty():
		return
	index = clampi(index, 0, _items.size() - 1)
	var changed: bool = index != current
	current = index
	_tween = UiMotion.restart(self, _tween)
	if animate:
		UiMotion.spring_property(_tween, self, ^"_shown", float(index))
	else:
		_tween.kill()
		_shown = float(index)
	_frame.queue_redraw()
	if changed:
		Sfx.play(UiTokens.SOUND_SLIDER_TICK)
		current_changed.emit(index)


## Естественный размер карточек до масштабирования: высота вмещает все подписи.
func item_size() -> Vector2:
	var height: float = card_size.y
	for item: Control in _items:
		height = maxf(height, item.get_combined_minimum_size().y)
	return Vector2(card_size.x, height)


## Шаг между центрами соседних карточек
func step() -> float:
	var card: Vector2 = item_size()
	return _step_for(card.x * _fit_scale(card))


## Видимые границы карточки: по ним проверяем касания и размещаем рамку фокуса.
func item_rect(index: int) -> Rect2:
	var card: Vector2 = item_size()
	var fitted: Vector2 = card * _fit_scale(card)
	var visual: Vector2 = fitted * _side_scale(index)
	return Rect2(_center_at(index, fitted.x) - visual / 2.0, visual)


func _fit_scale(card: Vector2) -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 1.0
	var edge: float = minf(UiTokens.CAROUSEL_EDGE_FADE, size.x / 4.0)
	var width: float = maxf(1.0, size.x - 2.0 * (edge + UiTokens.SPACE_1))
	# Запас для рамки фокуса сверху и снизу; текст сохраняет свою раскладку.
	var height: float = maxf(1.0, size.y - 2.0 * UiTokens.SPACE_2)
	return minf(1.0, minf(width / card.x, height / card.y))


func _step_for(fitted_width: float) -> float:
	return fitted_width * (1.0 + UiTokens.CAROUSEL_SIDE_SCALE) / 2.0 + UiTokens.CAROUSEL_GAP


func _center_at(index: int, fitted_width: float) -> Vector2:
	return size / 2.0 + Vector2((index - _shown) * _step_for(fitted_width), 0.0)


func _side_scale(index: int) -> float:
	return lerpf(1.0, UiTokens.CAROUSEL_SIDE_SCALE, minf(absf(index - _shown), 1.0))


func _place() -> void:
	var card: Vector2 = item_size()
	var fit: float = _fit_scale(card)
	for i: int in _items.size():
		var item: Control = _items[i]
		var distance: float = minf(absf(i - _shown), 1.0)
		item.size = card
		item.position = _center_at(i, card.x * fit) - card / 2.0
		item.pivot_offset = card / 2.0
		item.scale = Vector2.ONE * fit * _side_scale(i)
		item.modulate.a = lerpf(1.0, UiTokens.CAROUSEL_SIDE_ALPHA, distance)
	_order()
	_frame.queue_redraw()


## Ближняя к центру — поверх соседних: рисуется последней. Порядок детей, а не z_index:
## отрицательный ушёл бы под фон экрана, положительный — поверх окон
func _order() -> void:
	var nearest: int = clampi(roundi(_shown), 0, maxi(_items.size() - 1, 0))
	var by_distance: Array[Control] = _items.duplicate()
	by_distance.sort_custom(func(a: Control, b: Control) -> bool:
		return absi(_items.find(a) - nearest) > absi(_items.find(b) - nearest))
	for item: Control in by_distance:
		move_child(item, -1)


func _fit_frame() -> void:
	_frame.size = size


func _draw_frame() -> void:
	# Рамка фокуса — вокруг текущей карточки (из темы; без клавиатуры тема её гасит)
	if has_focus() and not _items.is_empty():
		_frame.draw_style_box(get_theme_stylebox(&"focus", &"Button"), item_rect(current))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			if _tween != null:
				_tween.kill()
			_pressed = true
			_dragging = false
			_press_x = event.position.x
			_drag_from = _shown
			_drag_speed = 0.0
		elif _pressed:
			_pressed = false
			_release(event.position)
	elif event is InputEventMouseMotion and _pressed:
		var shift: float = event.position.x - _press_x
		if absf(shift) > UiTokens.DRAG_THRESHOLD:
			_dragging = true
		if _dragging:
			accept_event()
			if _tween != null:
				_tween.kill()
			# За края — не дальше CAROUSEL_OVERSCROLL шага
			var limit: float = UiTokens.CAROUSEL_OVERSCROLL
			_shown = clampf(_drag_from - shift / step(), -limit, _items.size() - 1 + limit)
			_drag_speed = event.velocity.x
	elif event is InputEventMouseButton and event.pressed and event.button_index in [
			MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_RIGHT, MOUSE_BUTTON_WHEEL_DOWN]:
		var backwards: bool = event.button_index in [MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_UP]
		select(current + (-1 if backwards else 1))
		accept_event()
	elif event is InputEventPanGesture and absf(event.delta.x) >= absf(event.delta.y):
		_pan_steps += event.delta.x
		var step_count := int(_pan_steps)
		if step_count != 0:
			_pan_steps -= float(step_count)
			select(current + step_count)
		accept_event()
	elif event.is_action_pressed("ui_left"):
		accept_event()
		select(current - 1)
	elif event.is_action_pressed("ui_right"):
		accept_event()
		select(current + 1)
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		item_activated.emit(current)


## Отпустили: листали — на ближайшую (быстрый взмах — на соседнюю), касание — по карточке
func _release(at: Vector2) -> void:
	if _dragging:
		var target: int = roundi(_shown)
		if absf(_drag_speed) > UiTokens.SWIPE_SPEED and target == current:
			target = current - int(signf(_drag_speed))
		# select() не поедет, если карточка та же, — возвращаем пружиной сами
		if clampi(target, 0, _items.size() - 1) == current:
			_tween = UiMotion.restart(self, _tween)
			UiMotion.spring_property(_tween, self, ^"_shown", float(current))
		else:
			select(target)
		return
	for i: int in _items.size():
		if item_rect(i).has_point(at):
			if i == current:
				item_activated.emit(i)
			else:
				select(i)
			return
