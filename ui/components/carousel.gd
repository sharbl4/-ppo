class_name Carousel
extends Control

## Карусель карточек: текущая — в центре и крупнее, соседние — меньше
## (CAROUSEL_SIDE_SCALE) и бледнее. Листается пальцем или мышью (быстрый взмах —
## на соседнюю, даже если сдвиг мал), стрелками клавиатуры и пульта и через select().
## Касание текущей карточки — item_activated, касание соседней — она едет в центр.
## Переезд — пружиной; «Меньше анимаций» — сразу. Карточки кладут через add_item():
## размер им ставит карусель, касания ловит она сама (у карточек — IGNORE).
## К левому и правому краю карточки мягко тают (CAROUSEL_EDGE_FADE): карусель рисует
## маску — белую полосу с прозрачными краями, а карточки видны только по ней
## (clip_children), поэтому свой рисунок у карусели — только маска.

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
var _mask: GradientTexture2D = GradientTexture2D.new()
# Рамка фокуса вокруг текущей карточки: отдельный узел поверх карточек
# (рисунок самой карусели — маска)
var _frame: Control = Control.new()


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Карточки видны только по маске: у краёв тают, за края не залезают (под стрелки)
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_mask.gradient = Gradient.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame, false, Node.INTERNAL_MODE_BACK)
	focus_entered.connect(_frame.queue_redraw)
	focus_exited.connect(_frame.queue_redraw)
	resized.connect(_update_mask)
	resized.connect(_place)


## Добавить карточку в конец
func add_item(item: Control) -> void:
	item.custom_minimum_size = card_size
	item.size = card_size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Подписи с переносом пересчитывают высоту, когда узнают ширину, — подгоняем размер
	item.minimum_size_changed.connect(_place, CONNECT_DEFERRED)
	_items.append(item)
	add_child(item)
	_place()


## Убрать все карточки
func clear_items() -> void:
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


## Размер карточек сейчас: ширина card_size, высота — не меньше самой высокой карточки
## (все одной высоты). Карточки не прячем (за краем их обрезает clip_contents): у скрытой
## подписи с переносом нет ширины, и её высота раздулась бы на весь столбик слов
func item_size() -> Vector2:
	var height: float = card_size.y
	for item: Control in _items:
		height = maxf(height, item.get_combined_minimum_size().y)
	return Vector2(card_size.x, height)


## Шаг между центрами соседних карточек
func step() -> float:
	return card_size.x * (1.0 + UiTokens.CAROUSEL_SIDE_SCALE) / 2.0 + UiTokens.CAROUSEL_GAP


## Где на карусели карточка index (без учёта масштаба)
func item_rect(index: int) -> Rect2:
	var center: Vector2 = size / 2.0 + Vector2((index - _shown) * step(), 0.0)
	var card: Vector2 = item_size()
	return Rect2(center - card / 2.0, card)


func _place() -> void:
	var card: Vector2 = item_size()
	for i: int in _items.size():
		var item: Control = _items[i]
		var distance: float = minf(absf(i - _shown), 1.0)
		item.size = card
		item.position = item_rect(i).position
		item.pivot_offset = card / 2.0
		item.scale = Vector2.ONE * lerpf(1.0, UiTokens.CAROUSEL_SIDE_SCALE, distance)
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


## Маска по ширине карусели: прозрачно у краёв, непрозрачно на CAROUSEL_EDGE_FADE от них
func _update_mask() -> void:
	var edge: float = clampf(UiTokens.CAROUSEL_EDGE_FADE / maxf(size.x, 1.0), 0.0, 0.5)
	_mask.gradient.offsets = PackedFloat32Array([0.0, edge, 1.0 - edge, 1.0])
	_mask.gradient.colors = PackedColorArray([Color.TRANSPARENT, Color.WHITE, Color.WHITE,
			Color.TRANSPARENT])
	_mask.width = maxi(roundi(size.x), 1)
	_mask.height = 1
	_frame.size = size
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_mask, Rect2(Vector2.ZERO, size), false)


func _draw_frame() -> void:
	# Рамка фокуса — вокруг текущей карточки (из темы; без клавиатуры тема её гасит)
	if has_focus() and not _items.is_empty():
		_frame.draw_style_box(get_theme_stylebox(&"focus", &"Button"), item_rect(current))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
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
