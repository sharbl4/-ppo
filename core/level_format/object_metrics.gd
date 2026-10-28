class_name ObjectMetrics
extends RefCounted

## Что знает о себе сцена объекта: хитбокс (CollisionShape2D) и значения всех полей
## скрипта по умолчанию. Каталог (LevelCatalog) эти числа не дублирует — проверка
## уровня (LevelValidator) и сериализатор берут их отсюда. Сцена создаётся один раз
## на тип и сразу удаляется, результат запоминается.

# Тип объекта → {"shape_size", "shape_position", "values"}
static var _cache: Dictionary = {}


## Размер хитбокса типа (Vector2.ZERO — хитбокса нет или он не прямоугольник/круг)
static func shape_size(type: String) -> Vector2:
	return _of(type)["shape_size"]


## Где центр хитбокса относительно точки объекта
static func shape_position(type: String) -> Vector2:
	return _of(type)["shape_position"]


## Значение поля скрипта у свежей сцены типа (как в сцене по умолчанию)
static func value(type: String, property: String) -> Variant:
	return _of(type)["values"].get(property)


## Все поля скрипта свежей сцены типа: имя → значение
static func values(type: String) -> Dictionary:
	return _of(type)["values"]


## Поля скрипта узла (то, что хранится в сцене): имя → значение
static func script_values(node: Node) -> Dictionary:
	var result: Dictionary = {}
	for property: Dictionary in node.get_property_list():
		var usage: int = property["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			result[property["name"]] = node.get(property["name"])
	return result


static func _of(type: String) -> Dictionary:
	if _cache.has(type):
		return _cache[type]
	var metrics: Dictionary = {"shape_size": Vector2.ZERO, "shape_position": Vector2.ZERO,
			"values": {}}
	var scene: PackedScene = load(LevelCatalog.get_entry(type).get("scene", ""))
	if scene != null:
		var node: Node = scene.instantiate()
		var shape_node: CollisionShape2D = node.get_node_or_null("CollisionShape2D")
		if shape_node != null and shape_node.shape is RectangleShape2D:
			metrics["shape_size"] = (shape_node.shape as RectangleShape2D).size
		elif shape_node != null and shape_node.shape is CircleShape2D:
			var radius: float = (shape_node.shape as CircleShape2D).radius
			metrics["shape_size"] = Vector2(radius, radius) * 2.0
		if shape_node != null:
			metrics["shape_position"] = shape_node.position
		metrics["values"] = script_values(node)
		node.free()
	_cache[type] = metrics
	return metrics
