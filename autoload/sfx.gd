extends Node

## Звуковые эффекты: Sfx.play(&"jump") и т.п. по имени.
## Звук — файл assets/sounds/sfx/<имя>.wav (или .ogg): настоящий звук подставляется
## заменой файла, код не меняется. Список звуков — в assets/sounds/README.md.
## Пул плееров на шине SFX; одинаковых звуков одновременно не больше MAX_SAME.
## Игровые звуки на паузе замирают вместе с игрой, клик кнопок UI звучит всегда.
## Клик подключается сам ко всем кнопкам (BaseButton), которые появляются в игре.

## Звук запущен (для тестов)
signal played(id: StringName)

const SFX_DIR: String = "res://assets/sounds/sfx/"
## Сколько звуков может звучать одновременно
const POOL_SIZE: int = 8
## Сколько одинаковых звуков может звучать одновременно
const MAX_SAME: int = 2
## Разброс высоты у частых звуков: 0.05 — ±5%
const PITCH_SPREAD: float = 0.05
## Частые звуки — чуть разные по высоте, чтобы повтор не резал слух
const VARIED: Array[StringName] = [&"jump", &"step", &"token", &"land", &"stomp"]
## Звуки интерфейса — играют и на паузе (имена — в UiTokens.SOUND_*)
const UI_SOUNDS: Array[StringName] = [&"click", &"ui_focus", &"ui_press", &"ui_back", &"ui_open",
		&"ui_close", &"ui_toggle", &"ui_tick", &"ui_success", &"ui_error", &"ui_purchase"]

var players: Array[AudioStreamPlayer] = []
# Какой звук у какого плеера: плеер -> имя
var player_ids: Dictionary = {}
# Плеер для звуков интерфейса: работает и на паузе
var ui_player: AudioStreamPlayer

# Загруженные звуки: имя -> AudioStream (null — файла нет, предупредили один раз)
var _streams: Dictionary = {}


func _ready() -> void:
	for i in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		players.append(player)
	ui_player = AudioStreamPlayer.new()
	ui_player.bus = &"SFX"
	ui_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_player)
	get_tree().node_added.connect(_on_node_added)


## Выход из игры: останавливаем звуки и отпускаем загруженные файлы
func _exit_tree() -> void:
	for player: AudioStreamPlayer in players:
		player.stop()
		player.stream = null
	ui_player.stop()
	ui_player.stream = null
	_streams.clear()


## Сыграть звук по имени
func play(id: StringName) -> void:
	var stream: AudioStream = get_stream(id)
	if stream == null:
		return
	if id in UI_SOUNDS:
		ui_player.stream = stream
		ui_player.play()
		played.emit(id)
		return

	var player: AudioStreamPlayer = _pick_player(id)
	player.stream = stream
	player.pitch_scale = 1.0
	if id in VARIED:
		player.pitch_scale = randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	player_ids[player] = id
	player.play()
	played.emit(id)


## Сколько сейчас звучит звуков с этим именем
func count_playing(id: StringName) -> int:
	var count: int = 0
	for player: AudioStreamPlayer in players:
		if player.playing and player_ids.get(player) == id:
			count += 1
	if ui_player.playing and id in UI_SOUNDS:
		count += 1
	return count


## Звук по имени: .wav, иначе .ogg. Нет файла — предупреждение один раз
func get_stream(id: StringName) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var stream: AudioStream = null
	for extension: String in ["wav", "ogg"]:
		var path: String = SFX_DIR + id + "." + extension
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	if stream == null:
		push_warning("Нет звука «%s» в %s" % [id, SFX_DIR])
	_streams[id] = stream
	return stream


## Какой плеер взять: одинаковых уже MAX_SAME — самый давний из них,
## иначе свободный, а если свободных нет — самый давний вообще
func _pick_player(id: StringName) -> AudioStreamPlayer:
	var same: Array[AudioStreamPlayer] = []
	var free: AudioStreamPlayer = null
	for player: AudioStreamPlayer in players:
		if player.playing:
			if player_ids.get(player) == id:
				same.append(player)
		elif free == null:
			free = player
	if same.size() >= MAX_SAME:
		return _oldest(same)
	if free != null:
		return free
	return _oldest(players)


## Плеер, который играет дольше всех
func _oldest(list: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	var result: AudioStreamPlayer = list[0]
	for player: AudioStreamPlayer in list:
		if player.get_playback_position() > result.get_playback_position():
			result = player
	return result


## Любая кнопка интерфейса щёлкает при нажатии (кроме компонентов со своим звуком)
func _on_node_added(node: Node) -> void:
	if node.is_in_group(UiTokens.OWN_SOUND_GROUP):
		return
	if node is BaseButton and not node.pressed.is_connected(_on_button_pressed):
		node.pressed.connect(_on_button_pressed)


func _on_button_pressed() -> void:
	play(&"click")
