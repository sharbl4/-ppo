extends Label

## Отладка темпа: клавиши [ и ] меняют скорость игры (game_speed), а ; и ' —
## скорость бега героя (run_speed_multiplier) прямо в игре. В углу экрана мелко
## видны текущие значения. Только в отладочной сборке — в релизе метка сразу
## удаляется, и клавиши ничего не делают.
## Действия для клавиш создаём здесь, а не в project.godot, чтобы их не было в релизе.
## Клавиши — физические: в русской раскладке это «х», «ъ», «ж» и «э».

const STEP: float = 0.1
const MIN_SPEED: float = 1.0
const MAX_SPEED: float = 1.6
const MIN_RUN: float = 1.0
const MAX_RUN: float = 1.8


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	_add_key_action(&"debug_speed_down", KEY_BRACKETLEFT)
	_add_key_action(&"debug_speed_up", KEY_BRACKETRIGHT)
	_add_key_action(&"debug_run_down", KEY_SEMICOLON)
	_add_key_action(&"debug_run_up", KEY_APOSTROPHE)
	_show_speed()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_speed_up"):
		_change_speed(STEP)
	elif event.is_action_pressed("debug_speed_down"):
		_change_speed(-STEP)
	elif event.is_action_pressed("debug_run_up"):
		_change_run(STEP)
	elif event.is_action_pressed("debug_run_down"):
		_change_run(-STEP)


## Новая скорость сразу действует и держится до выхода в меню (GameState.go_to_scene)
func _change_speed(step: float) -> void:
	GameState.game_speed = clampf(snappedf(GameState.game_speed + step, STEP), MIN_SPEED, MAX_SPEED)
	Engine.time_scale = GameState.game_speed
	_show_speed()


## Множитель бега: герой берёт его каждый кадр, так что действует сразу
func _change_run(step: float) -> void:
	GameState.run_speed_multiplier = clampf(
			snappedf(GameState.run_speed_multiplier + step, STEP), MIN_RUN, MAX_RUN)
	_show_speed()


func _show_speed() -> void:
	text = "скорость ×%.1f  [ ]\nбег ×%.1f  ; '" \
			% [GameState.game_speed, GameState.run_speed_multiplier]


## Действие с одной клавишей (если его ещё нет)
func _add_key_action(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)
