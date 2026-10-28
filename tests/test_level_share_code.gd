extends SceneTree

## Текстовый обмен: переносимость, лимиты, контрольная сумма и отсутствие доверия чужому verify.

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var data_script: GDScript
var share_script: GDScript
var tiles: GDScript
var issue_script: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	data_script = load("res://core/level_format/level_data.gd")
	share_script = load("res://core/level_format/level_share_code.gd")
	tiles = load("res://core/level_format/level_tiles.gd")
	issue_script = load("res://core/level_format/level_issue.gd")
	test_round_trip()
	test_invalid_codes()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func issue_list() -> Array:
	return Array([], TYPE_OBJECT, &"RefCounted", issue_script)


func sample() -> RefCounted:
	var data: RefCounted = data_script.new()
	data.id = "share_test"
	data.title = "Любинский проспект"
	data.author = "Август"
	data.district = "central"
	data.verified = true
	var cells: Dictionary = {}
	for x: int in 40:
		cells[Vector2i(x, 20)] = tiles.Kind.GROUND
		cells[Vector2i(x, 21)] = tiles.Kind.GROUND
	data.set_cells(cells)
	data.add_object("start", Vector2i(2, 19))
	data.add_object("finish_flag", Vector2i(36, 19))
	data.add_object("gazelle", Vector2i(10, 19), Vector2i.ZERO,
			{"speed_ratio": 0.55, "offset": [320, 0]})
	return data


func test_round_trip() -> void:
	print("Код обмена")
	var original: RefCounted = sample()
	var code: String = share_script.encode(original)
	check(code.begins_with("OMSK1."), "присутствует версия формата")
	check(code == share_script.encode(original), "одинаковый уровень даёт одинаковый код")
	var issues: Array = issue_list()
	var imported: RefCounted = share_script.decode(code, issues)
	check(imported != null and issues.is_empty(), "код распознан без ошибок")
	if imported != null:
		check(imported.content_hash() == original.content_hash() and imported.title == original.title,
				"данные уровня перенесены без потерь")
		check(not imported.verified, "отметка прохождения не импортируется")


func test_invalid_codes() -> void:
	print("Защита кода обмена")
	var issues: Array = issue_list()
	check(share_script.decode("чужой код", issues) == null and not issues.is_empty(),
			"неизвестный префикс отвергнут")
	issues = issue_list()
	check(share_script.decode("OMSK2.abc.xyz", issues) == null, "неизвестная версия отвергнута")
	var parts: PackedStringArray = share_script.encode(sample()).split(".")
	parts[1] = "0" + parts[1].substr(1)
	issues = issue_list()
	check(share_script.decode(".".join(parts), issues) == null,
			"подмена контрольной суммы обнаружена")
	issues = issue_list()
	var too_long: String = "x".repeat(share_script.MAX_CODE_BYTES + 1)
	check(share_script.decode(too_long, issues) == null, "слишком длинный код отвергнут")
