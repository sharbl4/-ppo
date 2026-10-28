class_name EditorSession
extends RefCounted

## Состояние редактора. Все правки LevelData проходят транзакциями, чтобы один жест
## (например, свайп кистью) был одной командой отмены. Сцены создаёт только LevelBuilder.

signal changed
signal selection_changed
signal history_changed(can_undo: bool, can_redo: bool)
signal validation_changed(issues: Array[LevelIssue])

const MAX_HISTORY: int = 50

var data: LevelData
var selected: Dictionary = {}
var issues: Array[LevelIssue] = []
var is_dirty: bool = false
var can_undo: bool:
	get: return not _undo.is_empty()
var can_redo: bool:
	get: return not _redo.is_empty()
var has_clipboard: bool:
	get: return not _clipboard.is_empty()

var _undo: Array[LevelData] = []
var _redo: Array[LevelData] = []
var _before: LevelData
var _cells: Dictionary = {}
var _clipboard: Dictionary = {}


## Начать групповую правку; повторный вызов внутри транзакции ничего не делает
func begin_transaction() -> void:
	if data == null or _before != null:
		return
	_before = data.duplicate_level()
	_cells = data.used_cells()


## Нарисовать клетку внутри текущей транзакции; AIR стирает тайл
func set_tile(cell: Vector2i, kind: int) -> void:
	if _before == null:
		return
	if kind == LevelTiles.Kind.AIR:
		_cells.erase(cell)
	else:
		_cells[cell] = kind


## Поставить объект или подсказку; старт/финиш перемещаются, а не дублируются
func place_object(type: String, at: Vector2i, off: Vector2i = Vector2i.ZERO,
		props: Dictionary = {}) -> void:
	if _before == null or not LevelCatalog.has_type(type):
		return
	var group: String = String(LevelCatalog.get_entry(type).get("group", ""))
	if group == "start" or group == "finish":
		for item: Dictionary in data.all_objects():
			if LevelCatalog.get_entry(item["type"]).get("group") == group:
				item["at"] = at
				item["off"] = off
				item["props"] = props.duplicate(true)
				return
	data.add_object(type, at, off, props.duplicate(true))


## Переместить выбранный объект в клетку
func move_object(item: Dictionary, at: Vector2i, off: Vector2i = Vector2i.ZERO) -> void:
	if _before == null or not _contains_item(item):
		return
	item["at"] = at
	item["off"] = off


## Задать свойство из схемы каталога; значение по умолчанию удаляется из JSON
func set_property(item: Dictionary, name: String, value: Variant) -> bool:
	if _before == null or not _contains_item(item):
		return false
	var type: String = item["type"]
	var spec: Dictionary = LevelCatalog.prop_spec(type, name)
	if spec.is_empty() or LevelCatalog.type_error(spec, value) != "":
		return false
	if value == spec["default"]:
		item["props"].erase(name)
	else:
		item["props"][name] = value
	return true


## Удалить выбранный объект (тайлы меняются через set_tile)
func remove_object(item: Dictionary) -> bool:
	if _before == null:
		return false
	if data.objects.has(item):
		data.objects.erase(item)
	elif data.hints.has(item):
		data.hints.erase(item)
	else:
		return false
	if selected == item:
		selected = {}
		selection_changed.emit()
	return true


## Завершить транзакцию: зафиксировать одну точку отмены только если данные изменились
func commit_transaction() -> bool:
	if _before == null:
		return false
	data.set_cells(_cells)
	_cells.clear()
	data.sort_objects()
	var before: LevelData = _before
	_before = null
	if before.content_hash() == data.content_hash():
		return false
	_push_history(_undo, before)
	_redo.clear()
	data.verified = false
	is_dirty = true
	_validate()
	changed.emit()
	_emit_history()
	return true


## Отменить незавершённую транзакцию без добавления в историю
func cancel_transaction() -> void:
	if _before == null:
		return
	data = _before
	_before = null
	_cells.clear()
	selected = {}
	_validate()
	changed.emit()
	selection_changed.emit()


## Отменить последнюю зафиксированную правку
func undo() -> bool:
	if _before != null:
		cancel_transaction()
		return true
	if _undo.is_empty():
		return false
	_push_history(_redo, data.duplicate_level())
	data = _undo.pop_back()
	_after_restore()
	return true


## Повторить отменённую правку
func redo() -> bool:
	if _before != null or _redo.is_empty():
		return false
	_push_history(_undo, data.duplicate_level())
	data = _redo.pop_back()
	_after_restore()
	return true


## Выбрать объект уровня или снять выделение
func select(item: Dictionary = {}) -> void:
	selected = item
	selection_changed.emit()


## Скопировать объект; копия не зависит от последующих изменений оригинала
func copy_object(item: Dictionary) -> bool:
	if not _contains_item(item):
		return false
	var group: String = str(LevelCatalog.get_entry(item["type"]).get("group", ""))
	if group == "start" or group == "finish":
		return false
	_clipboard = item.duplicate(true)
	return true


## Вставить скопированный объект в новую клетку внутри текущей транзакции
func paste_object(at: Vector2i) -> bool:
	if _before == null or _clipboard.is_empty():
		return false
	var type: String = _clipboard["type"]
	place_object(type, at, _clipboard.get("off", Vector2i.ZERO), _clipboard.get("props", {}))
	var placed: Array[Dictionary] = data.objects_of(type)
	if not placed.is_empty():
		selected = placed.back()
		selection_changed.emit()
	return true


## Сбросить состояние «сохранено» после записи LevelRepository
func mark_saved() -> void:
	is_dirty = false


## Клетки для отрисовки: включая ещё не завершённый жест рисования
func current_cells() -> Dictionary:
	return _cells.duplicate() if _before != null else data.used_cells()


## Перепроверить данные общим валидатором
func validate(game_speed: float = 1.2) -> Array[LevelIssue]:
	if data == null:
		return []
	var validator: LevelValidator = LevelValidator.new(game_speed)
	issues = validator.validate(data)
	validation_changed.emit(issues)
	return issues


func _validate() -> void:
	validate()


func _contains_item(item: Dictionary) -> bool:
	return data.objects.has(item) or data.hints.has(item)


func _push_history(stack: Array[LevelData], snapshot: LevelData) -> void:
	stack.append(snapshot)
	if stack.size() > MAX_HISTORY:
		stack.pop_front()


func _after_restore() -> void:
	selected = {}
	is_dirty = true
	_validate()
	changed.emit()
	selection_changed.emit()
	_emit_history()


func _emit_history() -> void:
	history_changed.emit(can_undo, can_redo)
