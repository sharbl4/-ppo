extends SceneTree

## Тест таймера прохождения и рекордов. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_records.gd [-- 1.4]
## Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const LEVEL: String = "res://levels/sandbox/level_sandbox.tscn"
const FAKE_LEVEL: String = "res://levels/fake_level.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var game_state: Node
var game_speed: float
var save_store: Node
var progress: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	save_file = user_dir.path("save.json")
	game_state = root.get_node("GameState")
	# Тест про таймер и рекорды, не про анимацию: «Заново» без шторки (её проверяет test_router)
	root.get_node("UiRouter").instant = true
	save_store = root.get_node("SaveStore")
	progress = root.get_node("Progress")
	save_store.save_path = save_file
	DirAccess.remove_absolute(save_file)
	# Скорость игры из командной строки (-- 1.4), иначе по умолчанию из GameState
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		game_state.game_speed = float(args[0])
	game_speed = game_state.game_speed
	print("Скорость игры ", game_speed)
	game_state.reset_game()

	await test_timer()
	await test_records()
	test_old_save()

	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


## Таймер на настоящем уровне: идёт в настоящих секундах, стоит на паузе,
## не сбрасывается при потере жизни, «Заново» начинает с нуля
func test_timer() -> void:
	print("Таймер")
	change_scene_to_file(LEVEL)
	# Уровень меняется в конце кадра, иногда на кадр позже — ждём запуска таймера
	for i in 30:
		await physics_frame
		if game_state.timer_running:
			break
	await frames(1)
	check(game_state.timer_running, "уровень запустил таймер")

	# 60 физических кадров — это секунда настоящего времени при любой скорости игры
	var start: float = game_state.level_time
	await frames(60)
	var passed: float = game_state.level_time - start
	check(absf(passed - 1.0) < 0.001,
			"за 60 кадров прошло %.3f с (ждём 1.000) при скорости %.1f" % [passed, game_speed])

	paused = true
	start = game_state.level_time
	await frames(30)
	check(game_state.level_time == start, "на паузе стоит: %.3f -> %.3f" % [start, game_state.level_time])
	paused = false

	start = game_state.level_time
	game_state.lose_life()
	await frames(30)
	check(game_state.level_time > start, "после потери жизни идёт дальше: %.3f -> %.3f"
			% [start, game_state.level_time])

	# Остальные жизни — проигрыш, игра на паузе
	game_state.lose_life()
	game_state.lose_life()
	start = game_state.level_time
	await frames(30)
	check(paused and game_state.level_time == start, "на экране проигрыша стоит: %.3f" % game_state.level_time)

	game_state.restart_level()
	await frames(3)
	check(not paused and game_state.timer_running and game_state.level_time < 0.1,
			"«Заново» — с нуля: %.3f" % game_state.level_time)

	unload_current_scene()
	await frames(2)
	check(not game_state.timer_running, "ушли с уровня — таймер стоит")


## Финиш с заданным временем и очками за уровень
func finish(time: float, level_score: int) -> void:
	game_state.level_start_score = game_state.score
	game_state.add_score(level_score)
	game_state.level_time = time
	game_state.finish_level(FAKE_LEVEL)


## Рекорд пишется, только если лучше; время и счёт — по отдельности.
## С отладочной скоростью не пишется
func test_records() -> void:
	print("Рекорды")
	game_state.game_speed = game_state.DEFAULT_GAME_SPEED
	game_state.run_speed_multiplier = 1.0
	progress.records = {}
	game_state.reset_game()
	# Бонус за жизни: на финише все 3 жизни
	var life_bonus: int = game_state.MAX_LIVES * game_state.LIFE_BONUS

	game_state.start_timer()
	await frames(1)
	finish(50.0, 30)
	var record: Dictionary = progress.get_record(FAKE_LEVEL)
	check(game_state.last_new_time_record and game_state.last_new_score_record,
			"первый финиш — оба рекорда новые")
	check(is_equal_approx(record.get("time", 0.0), 50.0) and record.get("score", 0) == 30 + life_bonus,
			"рекорд записан: %s" % record)

	game_state.start_timer()
	finish(60.0, 10)
	record = progress.get_record(FAKE_LEVEL)
	check(not game_state.last_new_time_record and not game_state.last_new_score_record,
			"хуже — рекордов нет")
	check(is_equal_approx(record.get("time", 0.0), 50.0) and record.get("score", 0) == 30 + life_bonus,
			"рекорд не изменился: %s" % record)

	game_state.start_timer()
	finish(40.0, 0)
	record = progress.get_record(FAKE_LEVEL)
	check(game_state.last_new_time_record and not game_state.last_new_score_record,
			"быстрее, но меньше очков — только рекорд времени")
	check(is_equal_approx(record.get("time", 0.0), 40.0) and record.get("score", 0) == 30 + life_bonus,
			"время 40, счёт прежний: %s" % record)

	# Отладочная скорость за попытку — рекорд не пишется
	for key: String in ["game_speed", "run_speed_multiplier"]:
		var normal: float = game_state.get(key)
		game_state.start_timer()
		game_state.set(key, normal + 0.2)
		await frames(1)
		game_state.set(key, normal)
		finish(5.0, 500)
		record = progress.get_record(FAKE_LEVEL)
		check(game_state.last_debug_tuned and not game_state.last_new_time_record
				and not game_state.last_new_score_record and is_equal_approx(record.get("time", 0.0), 40.0),
				"%s меняли за попытку — рекорд не засчитан: %s" % [key, record])

	# Без отладки снова пишется
	game_state.start_timer()
	await frames(1)
	finish(30.0, 0)
	check(not game_state.last_debug_tuned and game_state.last_new_time_record,
			"без отладки рекорд снова пишется")

	# Рекорды на диске: читаются обратно
	var saved: Dictionary = progress.records.duplicate(true)
	progress.records = {}
	save_store.reload()
	check(progress.records == saved, "рекорды прочитаны с диска: %s" % progress.records)

	# Финиш засчитывается и сохраняется, даже когда отладка отключает рекорды.
	progress.reset()
	game_state.start_timer()
	game_state.run_speed_multiplier = 1.2
	await frames(2)
	game_state.run_speed_multiplier = 1.0
	finish(20.0, 0)
	check(progress.get_record(FAKE_LEVEL).is_empty(), "с отладкой рекорд не создан")
	save_store.reload()
	check(progress.is_level_completed(FAKE_LEVEL), "финиш без рекорда сохранён")


## Старое сохранение без рекордов и испорченные рекорды читаются без ошибок
func test_old_save() -> void:
	print("Старое сохранение")
	write_save({"wallet_tokens": 7})
	save_store.reload()
	check(progress.wallet_tokens == 7, "кошелёк прочитан: %d" % progress.wallet_tokens)
	check(progress.records.is_empty() and progress.get_record(FAKE_LEVEL).is_empty(),
			"рекордов нет: %s" % progress.records)

	# Рекорд сохраняется рядом с кошельком, кошелёк не теряется
	game_state.start_timer()
	finish(12.5, 3)
	var data: Dictionary = read_save()
	check(data.get("wallet_tokens") == 7.0 and data.get("records", {}).has(FAKE_LEVEL),
			"в файле и кошелёк, и рекорд: %s" % data)

	write_save({"wallet_tokens": 2, "records": {"a": {"time": "быстро", "score": -1}, "b": 5}})
	save_store.reload()
	check(progress.records.is_empty(), "испорченные рекорды пропущены: %s" % progress.records)

	write_save({"wallet_tokens": 2, "records": [1, 2]})
	save_store.reload()
	check(progress.records.is_empty(), "records не словарь — рекордов нет")


func write_save(data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(save_file, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func read_save() -> Dictionary:
	var file: FileAccess = FileAccess.open(save_file, FileAccess.READ)
	return JSON.parse_string(file.get_as_text())
