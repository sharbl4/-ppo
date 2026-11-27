extends SceneTree

const USER_DIR_SCRIPT = preload("res://tests/support/test_user_dir.gd")

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var user_dir := USER_DIR_SCRIPT.new(self)
	var probe: GDScript = load("res://core/frame_probe.gd")
	var frames := PackedFloat64Array()
	for ms: int in range(100, 0, -1):
		frames.append(float(ms))
	var result: Dictionary = probe.summarize(frames, 5.05)
	var passed: bool = result["p95_ms"] == 95.0 and result["p99_ms"] == 99.0 \
			and result["max_ms"] == 100.0 and result["over_50ms_percent"] == 50.0 \
			and is_equal_approx(result["mean_fps"], 100.0 / 5.05) and frames[0] == 100.0
	print(result)
	user_dir.cleanup()
	quit(0 if passed else 1)
