class_name LevelJson
extends RefCounted

## Канонический текст JSON уровня: один и тот же уровень — один и тот же текст
## на любой платформе (на нём держатся хэш и сравнение файлов).
## - Ключи словарей — в порядке добавления (LevelData кладёт их в постоянном порядке).
## - Дробные числа — не больше LevelCatalog.FLOAT_DECIMALS знаков, без хвостовых нулей;
##   без дробной части — целые. Не JSON.stringify: его вывод дробных зависит от точности.
## - Красиво для diff: словари верхних уровней — по строке на ключ, список из строк
##   (rows) — по строке на элемент, объект в списке (objects, hints) — одной строкой.


## Красивый текст (для файла)
static func write(value: Variant, indent: String) -> String:
	return _write(value, indent, 0)


## Всё в одну строку (для хэша и сортировки)
static func write_inline(value: Variant) -> String:
	if value is Dictionary:
		var parts: PackedStringArray = []
		for key: Variant in value:
			parts.append(_scalar(str(key)) + ": " + write_inline(value[key]))
		return "{" + ", ".join(parts) + "}"
	if value is Array:
		var parts: PackedStringArray = []
		for item: Variant in value:
			parts.append(write_inline(item))
		return "[" + ", ".join(parts) + "]"
	return _scalar(value)


## Каноническое значение из JSON: дробные — до FLOAT_DECIMALS знаков, без дробной
## части — целые (внутри списков и словарей тоже)
static func canonical(value: Variant) -> Variant:
	if value is float:
		return LevelCatalog.snapped_float(value, pow(0.1, LevelCatalog.FLOAT_DECIMALS))
	if value is Array:
		var result: Array = []
		for item: Variant in value:
			result.append(canonical(item))
		return result
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[str(key)] = canonical(value[key])
		return result
	return value


static func _write(value: Variant, indent: String, depth: int) -> String:
	var pad: String = indent.repeat(depth + 1)
	var close: String = indent.repeat(depth)
	if value is Dictionary and not value.is_empty():
		var lines: PackedStringArray = []
		for key: Variant in value:
			lines.append(pad + _scalar(str(key)) + ": " + _write(value[key], indent, depth + 1))
		return "{\n" + ",\n".join(lines) + "\n" + close + "}"
	if value is Array and not _is_flat(value):
		var lines: PackedStringArray = []
		for item: Variant in value:
			lines.append(pad + write_inline(item))
		return "[\n" + ",\n".join(lines) + "\n" + close + "]"
	return write_inline(value)


## Список только из чисел и да/нет (или пустой) — пишется одной строкой
static func _is_flat(value: Array) -> bool:
	for item: Variant in value:
		if not (item is int or item is float or item is bool):
			return false
	return true


## Строка, число, да/нет или null в тексте JSON
static func _scalar(value: Variant) -> String:
	if value is String or value is StringName:
		return JSON.stringify(str(value))
	if value is bool:
		return "true" if value else "false"
	if value is int:
		return str(value)
	if value is float:
		var number: Variant = LevelCatalog.snapped_float(value, 0.0)
		if number is int:
			return str(number)
		return String.num(value, LevelCatalog.FLOAT_DECIMALS)
	if value == null:
		return "null"
	return JSON.stringify(str(value))
