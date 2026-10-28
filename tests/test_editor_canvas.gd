extends SceneTree

## Тест камеры полотна редактора: преобразование координат, масштаб и панорамирование.

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	var canvas: Control = load("res://ui/editor/editor_canvas.gd").new()
	canvas.size = Vector2(640, 360)
	canvas.camera_center = Vector2(320, 160)
	test_transform(canvas)
	test_zoom(canvas)
	test_pan(canvas)
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func test_transform(canvas: Control) -> void:
	print("Камера полотна")
	var world: Vector2 = Vector2(416, 208)
	var screen: Vector2 = canvas.world_to_screen(world)
	check(canvas.screen_to_world(screen).is_equal_approx(world), "координаты туда-обратно")
	check(canvas.cell_at(screen) == Vector2i(26, 13), "позиция попадает в клетку 16×16")


func test_zoom(canvas: Control) -> void:
	var anchor: Vector2 = Vector2(410, 100)
	var world_before: Vector2 = canvas.screen_to_world(anchor)
	canvas.zoom_at(anchor, 2.0)
	check(is_equal_approx(canvas.zoom, 2.0), "масштаб увеличился")
	check(canvas.screen_to_world(anchor).is_equal_approx(world_before), "увеличение вокруг указателя")
	canvas.zoom_at(anchor, 100.0)
	check(is_equal_approx(canvas.zoom, 3.0), "масштаб ограничен сверху")
	canvas.zoom_at(anchor, 0.001)
	check(is_equal_approx(canvas.zoom, 0.35), "масштаб ограничен снизу")


func test_pan(canvas: Control) -> void:
	var before: Vector2 = canvas.camera_center
	canvas.pan_by(Vector2(32, -16))
	check(canvas.camera_center != before, "панорамирование сдвигает камеру")
