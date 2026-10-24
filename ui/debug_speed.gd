extends Label

# Отладка темпа: клавиши [ и ] меняют скорость игры (game_speed) прямо в игре,
# а в углу экрана мелко видно текущее значение. Только в отладочной сборке —
# в релизе метка сразу удаляется, и клавиши ничего не делают.
# Действия для клавиш создаём здесь, а не в project.godot, чтобы их не было в релизе.
# Клавиши — физические: в русской раскладке это «х» и «ъ».

const STEP: float = 0.1
const MIN_SPEED: float = 1.0
const MAX_SPEED: float = 1.6


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	add_key_action(&"debug_speed_down", KEY_BRACKETLEFT)
	add_key_action(&"debug_speed_up", KEY_BRACKETRIGHT)
	show_speed()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_speed_up"):
		change_speed(STEP)
	elif event.is_action_pressed("debug_speed_down"):
		change_speed(-STEP)


## Новая скорость сразу действует и сохраняется в GameState до конца сеанса
func change_speed(step: float) -> void:
	GameState.game_speed = clampf(snappedf(GameState.game_speed + step, STEP), MIN_SPEED, MAX_SPEED)
	Engine.time_scale = GameState.game_speed
	show_speed()


func show_speed() -> void:
	text = "скорость ×%.1f  [ ]" % GameState.game_speed


## Действие с одной клавишей (если его ещё нет)
func add_key_action(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)
