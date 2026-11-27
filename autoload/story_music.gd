extends Node

const DIRECTORY := "res://songs_final/songs_final/"
const FADE_TIME := 0.8
const REPEAT_FADE := 0.48
const DUCK_DB := -8.0
enum Mode { LOOP, ONCE, SPEAKER, REPEAT }

# File, playback mode, nominal level, and optional playback start in seconds.
# The offsets skip leading encoder silence in the prepared cuts.
const TRACKS := {
	&"menu": ["01_menu.mp3", Mode.LOOP, -12.0],
	&"chkalovsk": ["02_chkalovsk.mp3", Mode.LOOP, -15.0],
	&"chase": ["03_chase.mp3", Mode.LOOP, -12.0],
	&"coffee": ["04_coffee.mp3", Mode.SPEAKER, -13.0],
	&"bus73": ["05_bus73.mp3", Mode.SPEAKER, -13.0],
	&"neftyaniki": ["06_neftyaniki.mp3", Mode.LOOP, -15.0],
	&"double": ["07_double.mp3", Mode.LOOP, -14.0],
	&"university": ["08_university.mp3", Mode.SPEAKER, -14.0],
	&"lyubochka": ["10_lyubochka_loop.mp3", Mode.LOOP, -16.0],
	&"lyubochka_cue": ["10_lyubochka_cue.mp3", Mode.ONCE, -11.0],
	&"shop": ["11_shop.mp3", Mode.SPEAKER, -15.0],
	&"station": ["12_station_loop.mp3", Mode.LOOP, -16.0],
	&"station_cue": ["12_station_cue.mp3", Mode.ONCE, -10.0],
	&"bridge": ["13_bridge.mp3", Mode.ONCE, -13.0],
	&"kirovsk": ["14_kirovsk.mp3", Mode.LOOP, -15.0],
	&"tire_shop": ["15_tire_shop.mp3", Mode.SPEAKER, -13.0],
	&"arena_entry": ["16_arena_entry.mp3", Mode.SPEAKER, -12.0],
	&"arena_warmup": ["17_arena_warmup.mp3", Mode.SPEAKER, -14.0],
	&"goal": ["18_goal.mp3", Mode.ONCE, -10.0, 0.035],
	&"flight": ["19_flight.mp3", Mode.ONCE, -13.0],
	&"metro_platform": ["20_metro_platform.mp3", Mode.LOOP, -15.0],
	&"final_bus": ["21_final_bus.mp3", Mode.REPEAT, -14.0, 0.18],
	&"finale": ["22_finale.mp3", Mode.REPEAT, -13.0],
	&"letov": ["23_letov_cassette.mp3", Mode.SPEAKER, -12.0],
}


class Channel:
	var id: StringName
	# Both Godot audio players expose the same stream, gain and playback methods.
	var player: Variant
	var gain := 0.0
	var target := 1.0
	var fade := FADE_TIME
	var background := true


var _owner: Node
var _owner_path := ""
var _channels: Array[Channel] = []
var _bed: Channel
var _fading_bed: Channel
var _chase: Channel
var _cue: Channel
var _speakers: Dictionary[StringName, Channel] = {}
var _duck_reasons: Dictionary = {}
var _bed_duck_reasons: Dictionary = {}
var _duck_db := 0.0
var _foreground_db := 0.0
var _bed_duck_db := 0.0
var _prepared: AudioStreamMP3
var _prepare_id: StringName
var _pending: Dictionary[StringName, String] = {}
var _missing: Dictionary[StringName, bool] = {}
var _listener: AudioListener2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _exit_tree() -> void:
	for channel: Channel in _channels:
		channel.player.stop()
		channel.player.stream = null
	_channels.clear()
	_forget_prepared()


func zone(owner: Node, id: StringName, hero: Node2D = null, at: Vector2 = Vector2.ZERO,
		radius: float = 0.0, fade: float = FADE_TIME) -> void:
	_claim(owner, id)
	if _bed != null and _bed.id == id:
		if hero != null:
			_position(_bed, hero, at, radius)
		return
	_retire_bed(fade)
	_bed = _start(id, hero != null)
	if _bed != null:
		_bed.fade = fade
		if hero != null:
			_position(_bed, hero, at, radius)


func speaker(id: StringName, hero: Node2D, at: Vector2, radius: float) -> void:
	if not _speakers.has(id):
		var channel := _start(id, true)
		if channel == null:
			return
		_speakers[id] = channel
	_position(_speakers[id], hero, at, radius)


func has_speaker(id: StringName) -> bool:
	return _speakers.has(id)


func remove_speaker(id: StringName, immediate: bool = false) -> void:
	var channel: Channel = _speakers.get(id)
	if channel == null:
		return
	_speakers.erase(id)
	if immediate:
		_discard(channel)
	else:
		_retire(channel)


func reset_speaker(id: StringName) -> void:
	if _speakers.has(id):
		_speakers[id].player.seek(0.0)


func duck(reason: Variant, amount_db: float, bed_only: bool = false) -> void:
	var reasons := _bed_duck_reasons if bed_only else _duck_reasons
	if is_zero_approx(amount_db):
		reasons.erase(reason)
	else:
		reasons[reason] = amount_db


func prepare(id: StringName) -> void:
	if id == _prepare_id or id == &"" or _missing.has(id) or _active_stream(id) != null:
		return
	_prepare_id = id
	_prepared = null
	if id not in _pending:
		var path := _track_path(id)
		if ResourceLoader.exists(path, "AudioStreamMP3"):
			if ResourceLoader.load_threaded_request(path, "AudioStreamMP3") == OK:
				_pending[id] = path


func _collect_prepared() -> void:
	for id: StringName in _pending.keys():
		var path := _pending[id]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.erase(id)
		var stream: AudioStreamMP3
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			stream = ResourceLoader.load_threaded_get(path) as AudioStreamMP3
		elif status == ResourceLoader.THREAD_LOAD_FAILED:
			ResourceLoader.load_threaded_get(path)
		if id == _prepare_id and is_instance_valid(_owner):
			_prepared = stream


func _forget_prepared() -> void:
	_prepare_id = &""
	_prepared = null


func _active_stream(id: StringName) -> AudioStreamMP3:
	for channel: Channel in _channels:
		if channel.id == id:
			return channel.player.stream as AudioStreamMP3
	return null


func cue(id: StringName) -> void:
	if _cue != null and is_instance_valid(_cue.player):
		# Reuse the one player. A second confirmed goal replaces the first riff.
		var stream := _load_track(id)
		if stream != null:
			_cue.id = id
			_cue.player.stream = stream
			_cue.player.play(_playback_start(id))
			return
		_stop_cue()
		return
	_cue = _start(id, false, false, 1.0)


func cancel_cue() -> void:
	_retire(_cue, 0.25)
	_cue = null


func chase(active: bool) -> void:
	if active and _chase == null:
		for channel: Channel in _channels.duplicate():
			if channel.id == &"chase":
				_discard(channel)
		_chase = _start(&"chase", false, false, 1.0)
	elif not active and _chase != null:
		_retire(_chase, 0.30)
		_chase = null


func _claim(owner: Node, next_track: StringName) -> void:
	if _owner == owner:
		return
	_forget_prepared()
	# Adjacent chapters can share a bed. Reopening the same scene is a restart.
	if _owner_path == owner.scene_file_path or not _owner_path.is_empty() and owner.scene_file_path.is_empty():
		_clear()
	elif not _owner_path.is_empty():
		var entering_arena := next_track == &"arena_warmup" and _bed != null and _bed.id == next_track
		for channel: Channel in _channels.duplicate():
			if channel != _bed and not (entering_arena and channel.id == &"arena_entry"):
				_discard(channel)
		_speakers.clear()
		_cue = null
		_chase = null
		_duck_reasons.clear()
		_bed_duck_reasons.clear()
	_owner = owner
	_owner_path = owner.scene_file_path
	owner.tree_exiting.connect(_release_owner.bind(owner), CONNECT_ONE_SHOT)


func _release_owner(owner: Node) -> void:
	if _owner != owner:
		return
	_owner = null
	_stop_cue()
	if _chase != null:
		_discard(_chase)
		_chase = null
	for channel: Channel in _speakers.values():
		_discard(channel)
	_speakers.clear()
	_duck_reasons.clear()
	_bed_duck_reasons.clear()
	_forget_prepared()
	_listener = null


func _clear() -> void:
	_forget_prepared()
	for channel: Channel in _channels.duplicate():
		_discard(channel)
	_bed = null
	_chase = null
	_cue = null
	_speakers.clear()
	_duck_reasons.clear()
	_bed_duck_reasons.clear()
	_duck_db = 0.0
	_foreground_db = 0.0
	_bed_duck_db = 0.0


func _stop_cue() -> void:
	if _cue != null:
		_discard(_cue)
		_cue = null


func _track_path(id: StringName) -> String:
	var path: String = DIRECTORY + TRACKS[id][0]
	if id == &"finale" and not ResourceLoader.exists(path):
		if ResourceLoader.exists(DIRECTORY + "22_fianle.mp3"):
			return DIRECTORY + "22_fianle.mp3"
	return path


func _load_track(id: StringName) -> AudioStreamMP3:
	if not TRACKS.has(id) or _missing.has(id):
		return null
	var stream := _active_stream(id)
	if id == _prepare_id:
		_collect_prepared()
		if stream == null:
			stream = _prepared
		_forget_prepared()
	var path := _track_path(id)
	# A cold cue starts immediately, including when the preparation window was skipped.
	if stream == null and ResourceLoader.exists(path, "AudioStreamMP3"):
		stream = load(path) as AudioStreamMP3
	if stream == null or stream.get_length() <= 0:
		_missing[id] = true
		push_warning("Музыка: не удалось загрузить %s" % path)
		return null
	stream.loop = TRACKS[id][1] in [Mode.LOOP, Mode.SPEAKER]
	return stream

func _playback_start(id: StringName) -> float:
	var data: Array = TRACKS[id]
	return data[3] if data.size() > 3 else 0.0


func _start(id: StringName, spatial: bool, background: bool = true, gain: float = 0.0) -> Channel:
	var stream := _load_track(id)
	if stream == null:
		return null
	var channel := Channel.new()
	channel.id = id
	channel.player = AudioStreamPlayer2D.new() if spatial else AudioStreamPlayer.new()
	channel.player.bus = &"Music"
	channel.player.stream = stream
	channel.gain = gain
	channel.background = background
	_apply_level(channel)
	add_child(channel.player)
	channel.player.play(_playback_start(id))
	_channels.append(channel)
	return channel


func _position(channel: Channel, hero: Node2D, at: Vector2, radius: float) -> void:
	if not is_instance_valid(_listener):
		_listener = AudioListener2D.new()
		hero.add_child(_listener)
		_listener.make_current()
	channel.player.global_position = at
	channel.player.max_distance = radius
	channel.player.panning_strength = 0.45


func _retire(channel: Channel, fade: float = FADE_TIME) -> void:
	if channel != null:
		channel.target = 0.0
		channel.fade = fade


func _retire_bed(fade: float) -> void:
	if _bed == null:
		return
	if _fading_bed != null:
		_discard(_fading_bed)
	_fading_bed = _bed
	_retire(_fading_bed, fade)


func _discard(channel: Channel) -> void:
	if channel == _fading_bed:
		_fading_bed = null
	if channel == _bed:
		_bed = null
	if channel == _chase:
		_chase = null
	if _speakers.get(channel.id) == channel:
		_speakers.erase(channel.id)
	channel.player.stop()
	channel.player.stream = null
	channel.player.queue_free()
	_channels.erase(channel)


func _process(delta: float) -> void:
	if not _pending.is_empty():
		_collect_prepared()
	if _channels.is_empty():
		return
	if _owner == null and get_tree().current_scene != null:
		_clear()
		return
	var seconds := delta / maxf(Engine.time_scale, 0.001)
	var target_db := 0.0
	for amount: float in _duck_reasons.values():
		target_db = minf(target_db, amount)
	_duck_db = move_toward(_duck_db, target_db, (90.0 if target_db < _duck_db else 30.0) * seconds)
	var foreground_db := -64.0 if _chase != null else (-13.0 if _cue != null else 0.0)
	var bed_duck_db := 0.0
	for amount: float in _bed_duck_reasons.values():
		bed_duck_db = minf(bed_duck_db, amount)
	var bed_gain := move_toward(db_to_linear(_bed_duck_db), db_to_linear(bed_duck_db),
			(4.0 if bed_duck_db < _bed_duck_db else 2.5) * seconds)
	_bed_duck_db = linear_to_db(bed_gain)
	_foreground_db = move_toward(_foreground_db, foreground_db,
			(420.0 if foreground_db < _foreground_db else 85.0) * seconds)
	_repeat_if_needed()
	for channel: Channel in _channels.duplicate():
		channel.gain = move_toward(channel.gain, channel.target, seconds / channel.fade)
		if (channel.target == 0.0 and channel.gain == 0.0) or not channel.player.playing:
			if channel == _cue:
				_cue = null
			_discard(channel)
		else:
			_apply_level(channel)


func _repeat_if_needed() -> void:
	if _bed == null or _bed.target == 0.0 or TRACKS[_bed.id][1] != Mode.REPEAT:
		return
	var remaining: float = _bed.player.stream.get_length() - _bed.player.get_playback_position()
	if remaining <= REPEAT_FADE or not _bed.player.playing:
		var next := _start(_bed.id, false)
		if next != null:
			_retire_bed(REPEAT_FADE)
			next.fade = REPEAT_FADE
			_bed = next


func held_stream_count() -> int:
	var streams := {}
	if _prepared != null:
		streams[_prepared.get_instance_id()] = true
	for channel: Channel in _channels:
		if channel.player.stream != null:
			streams[channel.player.stream.get_instance_id()] = true
	return streams.size()


func _apply_level(channel: Channel) -> void:
	var base_db: float = TRACKS[channel.id][2]
	var mix_db := _duck_db
	if channel.background:
		mix_db = minf(_foreground_db, mix_db)
		if channel == _bed:
			mix_db = minf(_bed_duck_db, mix_db)
	channel.player.volume_db = base_db + mix_db + linear_to_db(maxf(channel.gain, 0.0001))
