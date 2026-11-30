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
		for cue: String in ["chalk", "tangent", "left", "right", "tin", "reader"]:
			error = CHAPTER.clip(StringName(cue)).save_to_wav(DESTINATION.path_join(cue + ".wav"))
			if error != OK:
				break
	if error == OK:
		for duration: float in [0.7, 0.9]:
			var name := "creak-%d.wav" % roundi(duration * 1000)
			error = WHITE_NIGHTS.clip(&"creak", duration).save_to_wav(DESTINATION.path_join(name))
			if error != OK:
				break
	quit(error)
