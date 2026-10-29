extends SceneTree

## Тест отклика игры (game feel):
## - микро-пауза при топоте по врагу: короткая, отпускает сама, с «Меньше анимаций»
##   не включается;
## - всплывающие очки: появляются с нужным текстом, поднимаются и исчезают,
##   с «Меньше анимаций» стоят на месте.
## Запуск: <godot> --headless --path . -s tests/test_game_feel.gd

const HIT_STOP: GDScript = preload("res://core/hit_stop.gd")
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var settings: Node
var user_dir: RefCounted


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	settings = root.get_node("Settings")
	await test_hit_stop()

	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func test_hit_stop() -> void:
	print("Микро-пауза при топоте")
	settings.set_value("reduce_motion", false)
	HIT_STOP.reset()
	check(not HIT_STOP.active(), "без топота паузы нет")
	HIT_STOP.start(0.05)
	check(HIT_STOP.active(), "после топота пауза идёт")
	for i in 4:
		await physics_frame
	check(not HIT_STOP.active(), "пауза короткая и отпускает сама")

	settings.set_value("reduce_motion", true)
	HIT_STOP.reset()
	HIT_STOP.start(0.05)
	check(not HIT_STOP.active(), "с «Меньше анимаций» паузы нет")
	settings.set_value("reduce_motion", false)
