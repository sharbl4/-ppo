extends RefCounted

## Текстовый код обмена уровнями: версия, SHA-256 содержимого и сжатый канонический JSON.
## Код переносится вручную, без сервера и сетевых запросов.

const PREFIX: String = "OMSK1"
const MAX_CODE_BYTES: int = 96 * 1024
const MAX_JSON_BYTES: int = 1024 * 1024
const HASH_LENGTH: int = 64


## Сжать уровень в переносимую строку с префиксом версии и контрольной суммой
static func encode(data: LevelData) -> String:
	if data == null:
		return ""
	var source: PackedByteArray = data.to_json().to_utf8_buffer()
	if source.size() > MAX_JSON_BYTES:
		return ""
	var compressed: PackedByteArray = source.compress(FileAccess.COMPRESSION_DEFLATE)
	if compressed.is_empty():
		return ""
	var payload: String = Marshalls.raw_to_base64(compressed).replace("+", "-").replace("/", "_")
	while payload.ends_with("="):
		payload = payload.left(payload.length() - 1)
	return "%s.%s.%s" % [PREFIX, data.content_hash(), payload]


## Прочитать код; ошибка или несовпадение хэша — null и понятная проблема в issues
static func decode(code: String, issues: Array[LevelIssue]) -> LevelData:
	var clean: String = code.strip_edges()
	if clean.to_utf8_buffer().size() > MAX_CODE_BYTES:
		issues.append(LevelIssue.error(&"share_too_large", "Код уровня слишком длинный"))
		return null
	var parts: PackedStringArray = clean.split(".", false, 3)
	if parts.size() != 3 or parts[0] != PREFIX:
		issues.append(LevelIssue.error(&"share_format", "Неизвестный или повреждённый код уровня"))
		return null
	if not _is_hash(parts[1]):
		issues.append(LevelIssue.error(&"share_hash_format", "В коде уровня повреждена контрольная сумма"))
		return null
	var base64: String = parts[2].replace("-", "+").replace("_", "/")
	while base64.length() % 4 != 0:
		base64 += "="
	var compressed: PackedByteArray = Marshalls.base64_to_raw(base64)
	if compressed.is_empty():
		issues.append(LevelIssue.error(&"share_payload", "Не удалось прочитать данные кода уровня"))
		return null
	var source: PackedByteArray = compressed.decompress(MAX_JSON_BYTES, FileAccess.COMPRESSION_DEFLATE)
	if source.is_empty():
		issues.append(LevelIssue.error(&"share_payload", "Данные кода уровня повреждены или слишком велики"))
		return null
	var data: LevelData = LevelData.parse(source.get_string_from_utf8(), issues)
	if data == null:
		return null
	if data.content_hash() != parts[1]:
		issues.append(LevelIssue.error(&"share_hash_mismatch", "Контрольная сумма кода не совпадает с уровнем"))
		return null
	# Отметку прохождения нельзя импортировать: каждый автор подтверждает свой запуск
	data.verified = false
	return data


static func _is_hash(value: String) -> bool:
	if value.length() != HASH_LENGTH:
		return false
	for index: int in value.length():
		var code: int = value.unicode_at(index)
		if not (code >= 48 and code <= 57 or code >= 97 and code <= 102):
			return false
	return true
