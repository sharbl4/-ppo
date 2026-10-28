extends SceneTree

## Тест обучения редактора: короткие пять шагов, все с заголовком и инструкцией.

var failed: int = 0


func _initialize() -> void:
	var tutorial: GDScript = load("res://ui/editor/editor_tutorial.gd")
	var steps: Array[Dictionary] = tutorial.steps()
	check(steps.size() == 5, "обучение состоит из пяти шагов")
	for step: Dictionary in steps:
		check(not str(step.get("title", "")).is_empty(), "у шага есть заголовок")
		check(not str(step.get("text", "")).is_empty(), "у шага есть инструкция")
	print("Итого провалов: ", failed)
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)
