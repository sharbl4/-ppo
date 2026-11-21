extends SceneTree

## Физическое прохождение пяти переходов без бонусов, проверка чекпоинтов и ям.
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
const COURSE_PATH: String = "res://levels/story/chkalovsk_course.gd"
const CHAPTER: String = "res://levels/story/chapter_01.tscn"
const DRIVER: GDScript = preload("res://tests/support/chkalovsk_course_driver.gd")
var failures: int = 0
var level: Node
var hero: CharacterBody2D


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var user_dir: RefCounted = USER_DIR_SCRIPT.new(self)
	root.get_node("UiRouter").instant = true
	root.get_node("GameState").change_level(CHAPTER)
	for frame: int in 300:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path == CHAPTER:
			break
	level = current_scene
	hero = level.get_node("Player")
	var course_type: GDScript = load(COURSE_PATH)
	for index: int in course_type.TITLES.size():
		paused = false
		root.get_node("GameState").reset_lives()
		level._start_course(index)
		await settle_place(level.Place.PASSAGE)
		check(level.place == level.Place.PASSAGE, "переход открыт: " + course_type.TITLES[index])
		check(await DRIVER.cross(self, level), "маршрут пройден обычными прыжками: " + course_type.TITLES[index])
		var course: Node = level._course
		check(course.checkpoint_active, "достигнут промежуточный чекпоинт")
		var game: Node = root.get_node("GameState")
		game.reset_lives()
		var pit: Vector2 = course_type.GAPS[index][0]
		hero.position = Vector2(pit.x + 12, course_type.FLOOR + course_type.FALL_DEPTH + 8)
		for frame: int in 5:
			await physics_frame
		check(game.lives == 2 and absf(hero.position.x - game.checkpoint.x) < 5,
			"яма снимает сердце и возвращает к флагу")
		game.reset_lives()
		check(await DRIVER.cross(self, level), "после падения маршрут остаётся проходимым")
		level.interact()
		for frame: int in 300:
			await physics_frame
			if not level._transition and level.place != level.Place.PASSAGE:
				break
		check(level.place != level.Place.PASSAGE, "выход возвращает в сюжетный маршрут")
		for frame: int in 300:
			await physics_frame
			if not level._busy:
				break
			if is_instance_valid(level._dialogue):
				level._dialogue.advance()
	Input.action_release("move_right")
	Input.action_release("jump")
	if current_scene != null:
		current_scene.free()
	user_dir.cleanup()
	print("Итого провалов: ", failures)
	quit(int(failures > 0))


func settle_place(place: int) -> void:
	for frame: int in 300:
		await physics_frame
		if level.place == place and not level._transition:
			return




func check(ok: bool, label: String) -> void:
	print("ок: " if ok else "ПРОВАЛ: ", label)
	failures += int(not ok)
