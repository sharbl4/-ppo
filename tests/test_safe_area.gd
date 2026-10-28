extends SceneTree

## Тест перевода safe area из пикселей окна в координаты viewport разных пропорций.

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	var safe_area: GDScript = load("res://ui/components/safe_area.gd")
	test_no_cutout(safe_area)
	test_landscape_notch(safe_area)
	test_wide_viewport(safe_area)
	test_invalid_rect(safe_area)
	test_margin_offsets()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func test_no_cutout(script: GDScript) -> void:
	print("Экран без выреза")
	var insets: Vector4 = script.insets_for_rect(Rect2i(0, 0, 1280, 720),
			Rect2i(0, 0, 1280, 720), Vector2(640, 360))
	check(insets == Vector4.ZERO, "полноэкранная область даёт нулевые отступы")


func test_landscape_notch(script: GDScript) -> void:
	print("Альбомная ориентация с вырезом")
	var insets: Vector4 = script.insets_for_rect(Rect2i(48, 24, 1184, 672),
			Rect2i(0, 0, 1280, 720), Vector2(640, 360))
	check(insets.is_equal_approx(Vector4(24, 12, 24, 12)), "вырез переведён в viewport 640×360")


func test_wide_viewport(script: GDScript) -> void:
	print("Широкий viewport canvas_items/expand")
	var insets: Vector4 = script.insets_for_rect(Rect2i(0, 40, 2340, 1000),
			Rect2i(0, 0, 2340, 1080), Vector2(780, 360))
	check(insets.is_equal_approx(Vector4(0, 13.333333, 0, 13.333333)),
			"неравномерный aspect масштабируется по осям отдельно")


func test_invalid_rect(script: GDScript) -> void:
	print("Fallback API дисплея")
	check(script.insets_for_rect(Rect2i(2000, 2000, 0, 0), Rect2i(0, 0, 100, 100),
			Vector2(640, 360)) == Vector4.ZERO, "пустой/непересекающийся rect безопасно даёт нули")


func test_margin_offsets() -> void:
	print("SafeAreaMargin сохраняет дизайн-отступы")
	var margin: MarginContainer = MarginContainer.new()
	margin.offset_left = 8.0
	margin.offset_top = 4.0
	margin.offset_right = -8.0
	margin.offset_bottom = -4.0
	var safe_margin: GDScript = load("res://ui/components/safe_area_margin.gd")
	safe_margin.apply_insets(margin, Vector4(10, 20, 30, 40))
	check(Vector4(margin.offset_left, margin.offset_top, margin.offset_right, margin.offset_bottom) \
			== Vector4(18, 24, -38, -44), "safe insets добавлены к базовым offsets")
	safe_margin.apply_insets(margin, Vector4(5, 10, 15, 20))
	check(Vector4(margin.offset_left, margin.offset_top, margin.offset_right, margin.offset_bottom) \
			== Vector4(13, 14, -23, -24), "повторное обновление не накапливает отступы")
	margin.free()
