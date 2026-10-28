class_name LevelIssue
extends RefCounted

## Проблема уровня: что не так, где и насколько серьёзно. Общая для сборки (LevelBuilder),
## перевода сцены в JSON (LevelSerializer), проверки (LevelValidator), check_level и редактора.
## Текст — по-русски, его можно показать игроку; тесты смотрят на code.

## Ошибка — уровень не пройти или не собрать; предупреждение — стоит проверить
enum Severity { ERROR, WARNING }

## Клетки нет (проблема всего уровня)
const NO_CELL: Vector2i = Vector2i(-2147483648, -2147483648)

var severity: Severity = Severity.ERROR
## Короткий код проблемы (gap_too_wide, no_finish…) — для тестов и редактора
var code: StringName = &""
## Клетка уровня, к которой относится проблема (NO_CELL — ко всему уровню)
var cell: Vector2i = NO_CELL
## Текст для человека
var text: String = ""


func _init(issue_severity: Severity, issue_code: StringName, issue_text: String,
		issue_cell: Vector2i = NO_CELL) -> void:
	severity = issue_severity
	code = issue_code
	text = issue_text
	cell = issue_cell


## Ошибка: уровень не пройти или не собрать
static func error(issue_code: StringName, issue_text: String,
		issue_cell: Vector2i = NO_CELL) -> LevelIssue:
	return LevelIssue.new(Severity.ERROR, issue_code, issue_text, issue_cell)


## Предупреждение: стоит проверить
static func warning(issue_code: StringName, issue_text: String,
		issue_cell: Vector2i = NO_CELL) -> LevelIssue:
	return LevelIssue.new(Severity.WARNING, issue_code, issue_text, issue_cell)


## Это ошибка, а не предупреждение
func is_error() -> bool:
	return severity == Severity.ERROR


## Есть ли среди проблем ошибки
static func has_errors(issues: Array[LevelIssue]) -> bool:
	for issue: LevelIssue in issues:
		if issue.is_error():
			return true
	return false


## Строка для консоли (check_level): «ОШИБКА: …» или «ПРЕДУПРЕЖДЕНИЕ: …»
func describe() -> String:
	return ("ОШИБКА: " if is_error() else "ПРЕДУПРЕЖДЕНИЕ: ") + text
