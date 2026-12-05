extends RefCounted
## The editor tool tools/bake_story_cues.gd renders these sounds into WAV files
## so the game never has to synthesize samples while the player is moving.

const CHAPTER: Dictionary[StringName, AudioStreamWAV] = {
	&"bell": preload("res://assets/sounds/sfx/performance/bell.wav"),
	&"brake": preload("res://assets/sounds/sfx/performance/brake.wav"),
	&"chalk": preload("res://assets/sounds/sfx/performance/chalk.wav"),
	&"doors": preload("res://assets/sounds/sfx/performance/doors.wav"),
	&"fan": preload("res://assets/sounds/sfx/performance/fan.wav"),
	&"hum": preload("res://assets/sounds/sfx/performance/hum.wav"),
	&"keys": preload("res://assets/sounds/sfx/performance/keys.wav"),
	&"left": preload("res://assets/sounds/sfx/performance/left.wav"),
	&"magpie": preload("res://assets/sounds/sfx/performance/magpie.wav"),
	&"murmur": preload("res://assets/sounds/sfx/performance/murmur.wav"),
	&"pigeon": preload("res://assets/sounds/sfx/performance/pigeon.wav"),
	&"porch": preload("res://assets/sounds/sfx/performance/porch.wav"),
	&"reader": preload("res://assets/sounds/sfx/performance/reader.wav"),
	&"right": preload("res://assets/sounds/sfx/performance/right.wav"),
	&"tangent": preload("res://assets/sounds/sfx/performance/tangent.wav"),
	&"tin": preload("res://assets/sounds/sfx/performance/tin.wav"),
	&"water": preload("res://assets/sounds/sfx/performance/water.wav"),
	&"whistle": preload("res://assets/sounds/sfx/performance/whistle.wav"),
}

const WHITE_NIGHTS: Dictionary[StringName, AudioStreamWAV] = {
	&"bark-800": preload("res://assets/sounds/sfx/performance/bark-800.wav"),
	&"bell-1200": preload("res://assets/sounds/sfx/performance/bell-1200.wav"),
	&"creak-580": preload("res://assets/sounds/sfx/performance/creak-580.wav"),
	&"creak-700": preload("res://assets/sounds/sfx/performance/creak-700.wav"),
	&"creak-900": preload("res://assets/sounds/sfx/performance/creak-900.wav"),
	&"guitars-5000": preload("res://assets/sounds/sfx/performance/guitars-5000.wav"),
	&"ice-580": preload("res://assets/sounds/sfx/performance/ice-580.wav"),
	&"ice-700": preload("res://assets/sounds/sfx/performance/ice-700.wav"),
	&"ride-5000": preload("res://assets/sounds/sfx/performance/ride-5000.wav"),
	&"slam-580": preload("res://assets/sounds/sfx/performance/slam-580.wav"),
	&"stage-580": preload("res://assets/sounds/sfx/performance/stage-580.wav"),
	&"traffic-4000": preload("res://assets/sounds/sfx/performance/traffic-4000.wav"),
	&"traffic-5000": preload("res://assets/sounds/sfx/performance/traffic-5000.wav"),
}


static func chapter(kind: StringName) -> AudioStreamWAV:
	var stream: AudioStreamWAV = CHAPTER[kind]
	if kind in [&"fan", &"hum", &"porch"]:
		_enable_loop(stream)
	return stream


static func white_nights(kind: StringName, duration: float, looped: bool = false) -> AudioStreamWAV:
	var key := StringName("%s-%d" % [kind, roundi(duration * 1000)])
	var stream: AudioStreamWAV = WHITE_NIGHTS[key]
	if looped:
		_enable_loop(stream)
	return stream


static func _enable_loop(stream: AudioStreamWAV) -> void:
	if stream.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
