extends SceneTree

const CHAPTER = preload("res://levels/story/chapter_audio.gd")
const WHITE_NIGHTS = preload("res://levels/story/white_nights_audio.gd")
const DESTINATION := "res://assets/sounds/sfx/performance"

func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var path := ProjectSettings.globalize_path(DESTINATION)
	var error := DirAccess.make_dir_recursive_absolute(path)
	if error == OK:
		for cue: String in ["bell", "brake", "chalk", "doors", "fan", "hum", "keys",
				"left", "magpie", "murmur", "pigeon", "porch", "reader", "right", "tangent", "tin",
				"water", "whistle"]:
			error = CHAPTER.clip(StringName(cue)).save_to_wav(DESTINATION.path_join(cue + ".wav"))
			if error != OK:
				break
	if error == OK:
		for spec: Array in [[&"creak", 0.7], [&"creak", 0.9], [&"creak", 0.58], [&"bell", 1.2],
				[&"slam", 0.58], [&"stage", 0.58], [&"ice", 0.58], [&"ice", 0.7], [&"bark", 0.8],
				[&"guitars", 5.0], [&"ride", 5.0], [&"traffic", 5.0], [&"traffic", 4.0]]:
			var kind: StringName = spec[0]
			var duration: float = spec[1]
			var name := "%s-%d.wav" % [kind, roundi(duration * 1000)]
			error = WHITE_NIGHTS.clip(kind, duration).save_to_wav(DESTINATION.path_join(name))
			if error != OK:
				break
	quit(error)
