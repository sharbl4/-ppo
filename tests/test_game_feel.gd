extends SceneTree

## Тест отклика игры (game feel):
## - микро-пауза при топоте по врагу: короткая, отпускает сама, с «Меньше анимаций»
##   не включается;
## - всплывающие очки: появляются с нужным текстом, поднимаются и исчезают,
##   с «Меньше анимаций» стоят на месте.
## Запуск: <godot> --headless --path . -s tests/test_game_feel.gd

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
const POPUP: String = "res://objects/effects/score_popup.tscn"
const HUD: String = "res://ui/hud/hud.tscn"
const MAIN_MENU: String = "res://ui/menus/main_menu.tscn"

var failed: int = 0
var settings: Node
var game_state: Node
var user_dir: RefCounted
var world: Node2D
# Скрипт грузим в run(): он зависит от автозагрузок (Settings, UiMotion),
# а preload в тесте компилируется раньше, чем они появляются
var hit_stop: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	settings = root.get_node("Settings")
	game_state = root.get_node("GameState")
	hit_stop = load("res://core/hit_stop.gd")
	world = Node2D.new()
	root.add_child(world)
	await test_hit_stop()
	await test_popup()
	await test_hud_appear()
	await test_heart_pop()
	await test_menu_pulse()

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
	hit_stop.reset()
	check(not hit_stop.active(), "без топота паузы нет")
	hit_stop.start(0.05)
	check(hit_stop.active(), "после топота пауза идёт")
	for i in 4:
		await physics_frame
	check(not hit_stop.active(), "пауза короткая и отпускает сама")

	settings.set_value("reduce_motion", true)
	hit_stop.reset()
	hit_stop.start(0.05)
	check(not hit_stop.active(), "с «Меньше анимаций» паузы нет")
	settings.set_value("reduce_motion", false)


func test_popup() -> void:
	print("Всплывающие очки")
	settings.set_value("reduce_motion", false)
	var popup: Node2D = load(POPUP).instantiate()
	popup.set("text", "+3")
	world.add_child(popup)
	popup.global_position = Vector2(100.0, 100.0)
	await physics_frame
	check(popup.get_node("Label").text == "+3", "текст очков — «+3»")
	var start_y: float = popup.global_position.y
	for i in 20:
		await physics_frame
	check(popup.global_position.y < start_y - 8.0,
			"очки всплывают вверх (%.0f px)" % (start_y - popup.global_position.y))

	settings.set_value("reduce_motion", true)
	var still: Node2D = load(POPUP).instantiate()
	still.set("text", "+1")
	world.add_child(still)
	still.global_position = Vector2(200.0, 100.0)
	await physics_frame
	var still_y: float = still.global_position.y
	for i in 20:
		await physics_frame
	check(absf(still.global_position.y - still_y) < 0.5,
			"с «Меньше анимаций» очки не двигаются")
	settings.set_value("reduce_motion", false)

	for i in 90:
		await physics_frame
	check(not is_instance_valid(popup), "очки за врага исчезают сами")
	check(not is_instance_valid(still), "очки за жетон исчезают сами")


func test_hud_appear() -> void:
	print("HUD: плавное появление")
	settings.set_value("reduce_motion", false)
	var hud: CanvasLayer = load(HUD).instantiate()
	root.add_child(hud)
	var margin: Control = hud.get_node("Margin")
	await process_frame
	await process_frame
	check(margin.position.y < -2.0, "HUD стартует чуть выше места (%.1f px)" % margin.position.y)
	check(margin.modulate.a < 1.0, "HUD стартует прозрачным")
	for i in 30:
		await process_frame
	check(margin.modulate.a > 0.99, "HUD проявился")
	check(absf(margin.position.y) < 0.5, "HUD встал на место")
	hud.free()
	await process_frame

	settings.set_value("reduce_motion", true)
	var reduced: CanvasLayer = load(HUD).instantiate()
	root.add_child(reduced)
	var reduced_margin: Control = reduced.get_node("Margin")
	await process_frame
	await process_frame
	check(absf(reduced_margin.position.y) < 0.5,
			"с «Меньше анимаций» HUD не сдвигается (%.1f px)" % reduced_margin.position.y)
	for i in 10:
		await process_frame
	check(reduced_margin.modulate.a > 0.99, "с «Меньше анимаций» HUD быстро проявляется")
	reduced.free()
	settings.set_value("reduce_motion", false)
	await process_frame


func test_heart_pop() -> void:
	print("Сердечко лопается при потере жизни")
	settings.set_value("reduce_motion", false)
	game_state.reset_lives()
	var hud: CanvasLayer = load(HUD).instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	var heart: Control = hud.get_node("%HeartsRow").get_child(2)
	check(heart.scale.distance_to(Vector2.ONE) < 0.01, "до удара сердечко обычное")
	game_state.lose_life()
	await process_frame
	await process_frame
	check(heart.scale.x > 1.05, "сердечко раздувается (%.2f)" % heart.scale.x)
	for i in 20:
		await process_frame
	check(heart.scale.distance_to(Vector2.ONE) < 0.05, "сердечко возвращается к размеру")
	check(heart.modulate.a > 0.99, "сердечко снова видно, но серое")
	game_state.reset_lives()
	hud.free()
	await process_frame


func test_menu_pulse() -> void:
	print("Главное меню: лёгкая пульсация кнопок")
	settings.set_value("reduce_motion", false)
	var menu: Control = load(MAIN_MENU).instantiate()
	root.add_child(menu)
	var row: Control = menu.get_node("%RoundRow")
	for i in 60:
		await process_frame
	var min_scale: float = 2.0
	var max_scale: float = 0.0
	for i in 90:
		await process_frame
		min_scale = minf(min_scale, row.scale.x)
		max_scale = maxf(max_scale, row.scale.x)
	check(max_scale - min_scale > 0.003,
			"ряд кнопок плавно пульсирует (%.4f)" % (max_scale - min_scale))
	check(max_scale < 1.03, "пульсация едва заметная (%.3f)" % max_scale)
	menu.free()
	await process_frame

	settings.set_value("reduce_motion", true)
	var still: Control = load(MAIN_MENU).instantiate()
	root.add_child(still)
	var still_row: Control = still.get_node("%RoundRow")
	for i in 60:
		await process_frame
	min_scale = 2.0
	max_scale = 0.0
	for i in 60:
		await process_frame
		min_scale = minf(min_scale, still_row.scale.x)
		max_scale = maxf(max_scale, still_row.scale.x)
	check(max_scale - min_scale < 0.001, "с «Меньше анимаций» ряд стоит")
	still.free()
	settings.set_value("reduce_motion", false)
	await process_frame
