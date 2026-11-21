extends SceneTree

## Тест звуков: у каждого звука есть файл, лимит одинаковых звуков, разброс высоты,
## звуки интерфейса звучат и на паузе (а игровые — нет), у каждой кнопки в проекте свой
## звук (нет простых Button без компонента), шины Music и SFX,
## громкость пишется в save.json и читается (старый и испорченный файл — по умолчанию),
## игровые события зовут свои звуки, музыка уровня играет и стоит на паузе. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_sfx.gd [-- 1.6]
## Число после «--» — скорость игры (game_speed), по умолчанию — как в GameState.
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md), только сцены и get().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const SOUNDS: Array[StringName] = [&"jump", &"land", &"step", &"token", &"bonus_bird",
		&"bonus_coffee", &"stomp", &"scooter_break", &"hurt", &"fall", &"checkpoint",
		&"finish", &"click", &"stepanych", &"tally", &"new_record"]
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var world: Node2D
var game_state: Node
var sfx: Node
# Какие звуки запускались (сигнал Sfx.played)
var heard: Array[StringName] = []
var save_store: Node
var settings: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	save_file = user_dir.path("save.json")
	game_state = root.get_node("GameState")
	save_store = root.get_node("SaveStore")
	settings = root.get_node("Settings")
	sfx = root.get_node("Sfx")
	save_store.save_path = save_file
	DirAccess.remove_absolute(save_file)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		game_state.game_speed = float(args[0])
	Engine.time_scale = game_state.game_speed
	print("Скорость игры ", game_state.game_speed)
	game_state.reset_game()
	sfx.played.connect(func(id: StringName) -> void: heard.append(id))
	world = Node2D.new()
	root.add_child(world)
	add_static(Vector2(0, 336), Vector2(8000, 32))

	test_files()
	test_buses()
	await test_limit_and_pitch()
	await test_pause_and_buttons()
	await test_option_button()
	test_every_button_has_sound()
	test_volume_save()
	await test_game_events()
	await test_level_music()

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


## Сколько физических кадров идёт sec игровых секунд при текущей скорости
func frames_for(sec: float) -> int:
	return roundi(sec * Engine.physics_ticks_per_second / Engine.time_scale)


func add_static(center: Vector2, size: Vector2) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = center
	world.add_child(body)


func add_scene(path: String, pos: Vector2, props: Dictionary = {}) -> Node2D:
	var node: Node2D = load(path).instantiate()
	for key: String in props:
		node.set(key, props[key])
	node.position = pos
	world.add_child(node)
	return node


func add_player(pos: Vector2) -> CharacterBody2D:
	return add_scene("res://characters/player/player.tscn", pos, {"fall_limit_y": 100000.0})


func stop_all() -> void:
	for player: AudioStreamPlayer in sfx.players:
		player.stop()
	sfx.ui_player.stop()


func test_files() -> void:
	print("Файлы звуков")
	var missing: Array[StringName] = []
	var bad_length: Array[String] = []
	for id: StringName in SOUNDS:
		var stream: AudioStream = sfx.get_stream(id)
		if stream == null:
			missing.append(id)
		elif stream.get_length() < 0.03 or stream.get_length() > 0.65:
			bad_length.append("%s %.2f с" % [id, stream.get_length()])
	check(missing.is_empty(), "у всех %d звуков есть файл %s" % [SOUNDS.size(), missing])
	check(bad_length.is_empty(), "длина 0.03–0.65 с %s" % [bad_length])
	heard.clear()
	sfx.play(&"no_such_sound")
	check(heard.is_empty(), "неизвестный звук — без падения и без звука")


func test_buses() -> void:
	print("Шины")
	var music: int = AudioServer.get_bus_index(&"Music")
	var effects: int = AudioServer.get_bus_index(&"SFX")
	check(music > 0 and effects > 0, "есть Music и SFX")
	check(AudioServer.get_bus_send(music) == &"Master" and AudioServer.get_bus_send(effects) == &"Master",
			"обе идут в Master")
	var all_sfx: bool = sfx.ui_player.bus == &"SFX"
	for player: AudioStreamPlayer in sfx.players:
		all_sfx = all_sfx and player.bus == &"SFX"
	check(all_sfx, "звуки играют на шине SFX")


func test_limit_and_pitch() -> void:
	print("Лимит и разброс высоты")
	stop_all()
	for i in 5:
		sfx.play(&"fall")
	await process_frame
	check(sfx.count_playing(&"fall") == 2, "из 5 одинаковых звучат 2 (%d)" % sfx.count_playing(&"fall"))
	sfx.play(&"hurt")
	sfx.play(&"checkpoint")
	await process_frame
	check(sfx.count_playing(&"hurt") == 1 and sfx.count_playing(&"checkpoint") == 1,
			"разные звуки играют вместе")
	stop_all()
	var low: float = 9.0
	var high: float = 0.0
	for i in 40:
		sfx.play(&"jump")
		for player: AudioStreamPlayer in sfx.players:
			if player.playing and sfx.player_ids.get(player) == &"jump":
				low = minf(low, player.pitch_scale)
				high = maxf(high, player.pitch_scale)
		stop_all()
	check(low >= 0.95 and high <= 1.05 and high - low > 0.02,
			"прыжок с разбросом ±5%% (%.3f..%.3f)" % [low, high])
	sfx.play(&"fall")
	var plain: bool = true
	for player: AudioStreamPlayer in sfx.players:
		if player.playing and sfx.player_ids.get(player) == &"fall":
			plain = plain and player.pitch_scale == 1.0
	check(plain, "редкий звук — без разброса")
	stop_all()


func test_pause_and_buttons() -> void:
	print("Пауза и кнопки")
	check(sfx.ui_player.process_mode == Node.PROCESS_MODE_ALWAYS, "плеер интерфейса работает и на паузе")
	paused = true
	var game_sounds_stop: bool = true
	for player: AudioStreamPlayer in sfx.players:
		game_sounds_stop = game_sounds_stop and not player.can_process()
	check(game_sounds_stop, "игровые звуки на паузе замирают")
	heard.clear()
	var button: Button = load("res://ui/components/game_button.tscn").instantiate()
	root.add_child(button)
	button.pressed.emit()
	await process_frame
	check(heard == [&"ui_press"] and sfx.ui_player.playing, "кнопка звучит сама, и на паузе тоже (%s)" % [heard])
	button.queue_free()
	paused = false
	stop_all()
	await process_frame


func test_option_button() -> void:
	var option: OptionButton = load("res://ui/components/sound_option_button.gd").new()
	option.process_mode = Node.PROCESS_MODE_ALWAYS
	option.add_item("Центральный")
	option.add_item("Советский")
	root.add_child(option)
	await process_frame
	paused = true
	stop_all()
	heard.clear()
	option.pressed.emit()
	check(heard == [&"ui_press"], "список локаций звучит при открытии на паузе")
	stop_all()
	heard.clear()
	option.item_selected.emit(1)
	check(heard == [&"ui_press"], "выбор локации звучит на паузе")
	option.queue_free()
	paused = false
	stop_all()
	await process_frame


## Общего щелчка нет, поэтому каждая кнопка в сценах — компонент со своим звуком
## (у узла есть script = GameButton/IconButton/RoundButton…) или явно говорит,
## откуда её звук (metadata/sound). В коде — никаких Button.new() и родни
func test_every_button_has_sound() -> void:
	print("У каждой кнопки свой звук")
	var types: PackedStringArray = ["Button", "CheckBox", "CheckButton", "TextureButton",
			"OptionButton", "LinkButton", "MenuButton"]
	var silent: PackedStringArray = []
	var regex: RegEx = RegEx.create_from_string("(?<![A-Za-z_])(%s)\\.new\\(\\)" % "|".join(types))
	for path: String in project_files("res://"):
		var text: String = FileAccess.get_file_as_string(path)
		if path.ends_with(".tscn"):
			for block: String in text.split("\n[node "):
				var head: String = block.get_slice("\n", 0)
				for type: String in types:
					var has_sound: bool = "\nscript = " in block or "\nmetadata/sound = " in block
					if ('type="%s"' % type) in head and not has_sound:
						silent.append("%s: %s" % [path, head.get_slice("\"", 1)])
		elif regex.search(text) != null:
			silent.append(path)
	check(silent.is_empty(), "простых кнопок без звука нет %s" % [silent])


## Все .tscn и .gd проекта, кроме тестов, служебных папок и чужих аддонов
func project_files(dir: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for sub: String in DirAccess.get_directories_at(dir):
		if sub.begins_with(".") or sub in ["tests", "addons"]:
			continue
		result.append_array(project_files(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".tscn") or file.ends_with(".gd"):
			result.append(dir.path_join(file))
	return result


func test_volume_save() -> void:
	print("Громкость и save.json")
	var music: int = AudioServer.get_bus_index(&"Music")
	var effects: int = AudioServer.get_bus_index(&"SFX")
	settings.set_music_volume(0.5)
	settings.set_sfx_volume(0.0)
	check(is_equal_approx(AudioServer.get_bus_volume_db(music), linear_to_db(0.5)) \
			and not AudioServer.is_bus_mute(music), "музыка 50%% — %.1f дБ" % AudioServer.get_bus_volume_db(music))
	check(AudioServer.is_bus_mute(effects), "звуки 0% — шина выключена")
	# Старые поля не теряются: файл прочитан (как при запуске игры), громкость поменяли, записали
	var file: FileAccess = FileAccess.open(save_file, FileAccess.WRITE)
	file.store_string('{"wallet_tokens": 7, "records": {}, "skins": ["cap"]}')
	file.close()
	save_store.reload()
	settings.set_music_volume(0.5)
	settings.set_sfx_volume(0.35)
	save_store.save()
	settings.set_music_volume(1.0)
	settings.set_sfx_volume(1.0)
	save_store.reload()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save_store.save_path))
	check(is_equal_approx(settings.music_volume, 0.5) and is_equal_approx(settings.sfx_volume, 0.35),
			"громкость прочиталась (%.2f, %.2f)" % [settings.music_volume, settings.sfx_volume])
	check(data.get("skins") == ["cap"] and data.has("records"), "старые поля на месте")
	check(not AudioServer.is_bus_mute(effects), "после чтения звуки снова включены")
	# Старый файл без настроек — по умолчанию
	file = FileAccess.open(save_file, FileAccess.WRITE)
	file.store_string('{"wallet_tokens": 7}')
	file.close()
	save_store.reload()
	check(settings.music_volume == settings.DEFAULT_MUSIC_VOLUME \
			and settings.sfx_volume == settings.DEFAULT_SFX_VOLUME, "без settings — по умолчанию")
	# Испорченные значения: не число — по умолчанию, больше 1 — 1
	file = FileAccess.open(save_file, FileAccess.WRITE)
	file.store_string('{"settings": {"music": "громко", "sfx": 5}}')
	file.close()
	save_store.reload()
	check(settings.music_volume == settings.DEFAULT_MUSIC_VOLUME and settings.sfx_volume == 1.0,
			"испорченные значения (%.2f, %.2f)" % [settings.music_volume, settings.sfx_volume])
	file = FileAccess.open(save_file, FileAccess.WRITE)
	file.store_string('{"settings": "abc"}')
	file.close()
	save_store.reload()
	check(settings.music_volume == settings.DEFAULT_MUSIC_VOLUME, "settings не словарь — по умолчанию")


## Звучит ли id после того, как прошло count физических кадров
func heard_within(id: StringName, count: int) -> bool:
	for i in count:
		await physics_frame
		if id in heard:
			return true
	return id in heard


func test_game_events() -> void:
	print("Игровые события")
	game_state.reset_lives()
	stop_all()
	# Прыжок, шаги, жёсткое приземление
	var player: CharacterBody2D = add_player(Vector2(0, 300))
	await frames(5)
	heard.clear()
	Input.action_press("move_right")
	check(await heard_within(&"step", frames_for(0.5)), "бег — шаги")
	Input.action_press("jump")
	check(await heard_within(&"jump", 5), "прыжок")
	check(await heard_within(&"land", frames_for(1.5)), "жёсткое приземление")
	Input.action_release("jump")
	Input.action_release("move_right")
	player.queue_free()
	await frames(1)

	# Жетон, птица, кофе: герой появляется прямо на них
	for item: Array in [["res://objects/pickups/token.tscn", &"token"], ["res://objects/pickups/omsk_bird.tscn", &"bonus_bird"],
			["res://objects/pickups/coffee_cup.tscn", &"bonus_coffee"]]:
		heard.clear()
		var pickup: Node2D = add_scene(item[0], Vector2(400, 300))
		player = add_player(Vector2(400, 300))
		check(await heard_within(item[1], 10), "подбор: %s" % item[1])
		player.queue_free()
		pickup.queue_free()
		game_state.clear_bonuses()
		await frames(1)

	# Кофейня-чекпоинт
	heard.clear()
	var shop: Node2D = add_scene("res://objects/checkpoints/coffee_shop.tscn", Vector2(800, 320))
	player = add_player(Vector2(800, 300))
	check(await heard_within(&"checkpoint", 10), "кофейня загорелась")
	player.queue_free()
	shop.queue_free()
	game_state.clear_checkpoint()
	await frames(1)

	# Топот по голубю и поломка самоката: герой падает сверху.
	# Голубь без патруля: иначе он встаёт в случайную точку патруля, и герой промахнётся
	for item: Array in [["res://characters/enemies/pigeon/pigeon.tscn", &"stomp", {"speed_ratio": 0.0, "patrol_distance": 0.0}],
			["res://characters/enemies/scooter/scooter.tscn", &"scooter_break", {"speed_ratio": 0.0}]]:
		game_state.reset_lives()
		heard.clear()
		var enemy: Node2D = add_scene(item[0], Vector2(1200, 300), item[2])
		await frames(3)
		player = add_player(Vector2(1200, 240))
		check(await heard_within(item[1], frames_for(1.0)), "сверху: %s" % item[1])
		player.queue_free()
		if is_instance_valid(enemy):
			enemy.queue_free()
		await frames(1)

	# Урон сбоку и падение в яму
	game_state.reset_lives()
	heard.clear()
	var pigeon: Node2D = add_scene("res://characters/enemies/pigeon/pigeon.tscn", Vector2(1600, 300),
			{"speed_ratio": 0.0, "patrol_distance": 0.0})
	await frames(3)
	player = add_player(Vector2(1585, 308))
	check(await heard_within(&"hurt", 10), "урон от врага")
	player.queue_free()
	pigeon.queue_free()
	game_state.reset_lives()
	heard.clear()
	player = add_player(Vector2(2000, 300))
	await frames(2)
	player.call("hurt")
	check(&"fall" in heard, "падение в яму")
	player.queue_free()
	game_state.reset_game()
	stop_all()
	await frames(1)


func test_level_music() -> void:
	print("Музыка уровня")
	# Простой тон на секунду по кругу — вместо трека
	var tone: AudioStreamWAV = AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 22050
	var data: PackedByteArray = PackedByteArray()
	data.resize(22050 * 2)
	for i in 22050:
		data.encode_s16(i * 2, int(sin(TAU * 220.0 * i / 22050.0) * 3000.0))
	tone.data = data
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = 22050
	var level: Node = load("res://levels/sandbox/level_sandbox.tscn").instantiate()
	level.set("music", tone)
	root.add_child(level)
	await frames(10)
	var music_player: AudioStreamPlayer = level.get("music_player")
	check(music_player != null and music_player.playing and music_player.bus == &"Music",
			"играет на шине Music")
	# Время воспроизведения в headless мерить нельзя: аудиодрайвер-заглушка микширует
	# редко и неровно. На паузе плеер не обрабатывается, и Godot ставит поток на паузу
	# (playing тогда false), а после паузы он снова играет с того же места
	paused = true
	await frames(5)
	check(not music_player.can_process() and not music_player.playing, "на паузе стоит")
	paused = false
	await frames(5)
	check(music_player.can_process() and music_player.playing, "после паузы снова играет")
	level.queue_free()
	await frames(2)
	var silent: Node = load("res://levels/sandbox/level_sandbox.tscn").instantiate()
	root.add_child(silent)
	await frames(3)
	check(silent.get("music_player") == null, "поле music пустое — тишина")
	silent.queue_free()
	await frames(2)
