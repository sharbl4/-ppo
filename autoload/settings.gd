extends Node
## Настройки игры: громкость, экран, управление, флажки. Хранятся в save.json
## в разделе "settings" (через SaveStore), применяются сразу.
##
## Как пользоваться: Settings.set_value("music", 0.5) — поменять и применить;
## Settings.get_value("music") или поле (Settings.music_volume) — прочитать.
## На диск пишет SaveStore.save(). Экраны подстраиваются по сигналу changed.
## Новая настройка — строка в SPECS и переменная ниже; читается, пишется и проверяется она сама.

## Изменилась настройка (или сброшены подсказки) — экраны подстраиваются
signal changed
signal graphics_changed

## Громкость музыки и звуков по умолчанию (0..1)
const DEFAULT_MUSIC_VOLUME: float = 0.8
const DEFAULT_SFX_VOLUME: float = 1.0
## Настройки в save.json → "settings": ключ -> [переменная, по умолчанию, минимум, максимум].
## У флажков (вкл/выкл) минимума и максимума нет
const SPECS: Dictionary = {
	"master": ["master_volume", 1.0, 0.0, 1.0],
	"music": ["music_volume", DEFAULT_MUSIC_VOLUME, 0.0, 1.0],
	"sfx": ["sfx_volume", DEFAULT_SFX_VOLUME, 0.0, 1.0],
	"mute": ["muted", false],
	"brightness": ["brightness", 1.0, 0.8, 1.2],
	"contrast": ["contrast", 1.0, 0.8, 1.2],
	"fullscreen": ["fullscreen", false],
	"touch_scale": ["touch_scale", 1.0, 0.8, 1.4],
	"touch_opacity": ["touch_opacity", 1.0, 0.3, 1.0],
	"left_handed": ["left_handed", false],
	"separate_jump_button": ["separate_jump_button", true],
	"vibration": ["vibration", true],
	"show_timer": ["show_timer", true],
	"reduce_flashes": ["reduce_flashes", false],
	"reduce_motion": ["reduce_motion", false],
	"show_hints": ["show_hints", true],
	"battery_saver": ["battery_saver", false],
	"keep_screen_on": ["keep_screen_on", true],
}
## Раздел в save.json
const SAVE_KEY: String = "settings"
## Громкость, которую считаем тишиной (для перевода в децибелы)
const MIN_VOLUME: float = 0.0001
## Слой яркости и контраста поверх всего экрана
const SCREEN_FILTER: PackedScene = preload("res://ui/components/screen_filter.tscn")
## Ограничение отрисовки при энергосбережении. Частота физики не меняется.
const BATTERY_SAVER_MAX_FPS: int = 30
enum GraphicsPreset { AUTO, PERFORMANCE, BALANCED, QUALITY, CUSTOM }
const GRAPHICS_NAMES: PackedStringArray = ["Авто", "Производительность", "Баланс", "Качество", "Пользовательский"]
const WORLD_PROFILES: PackedStringArray = ["720", "960", "native"]

var graphics_preset: int = GraphicsPreset.AUTO
var world_resolution: int = 1
var background_animations: bool = true
var decorative_effects: int = 1

# Громкость 0..1: общая, музыка, звуки; «без звука» глушит всё
var master_volume: float = 1.0
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var muted: bool = false
# Яркость и контраст картинки, 1.0 — как есть
var brightness: float = 1.0
var contrast: float = 1.0
# Полный экран (только на ПК)
var fullscreen: bool = false
# Сенсорные кнопки: размер (1.0 — обычный), непрозрачность, кнопки зеркально для левши
var touch_scale: float = 1.0
var touch_opacity: float = 1.0
var left_handed: bool = false
var separate_jump_button: bool = true
# Вибрация при потере жизни (если телефон умеет)
var vibration: bool = true
# Таймер прохождения в HUD
var show_timer: bool = true
# «Меньше вспышек»: без вспышки туриста, без мигания героя и крыльев
var reduce_flashes: bool = false
# «Меньше анимаций»: переходы — мгновенно или простым проявлением, без пружин,
# параллакса, конфетти и движения фона (см. UiMotion)
var reduce_motion: bool = false
# Обучающие подсказки (зоны hint_zone): показывать, пока действие не выполнено
var show_hints: bool = true
## Ограничивать частоту отрисовки для экономии заряда
var battery_saver: bool = false
## Не давать экрану гаснуть только во время активной игры
var keep_screen_on: bool = true
## Слой яркости и контраста (создаётся в _ready)
var screen_filter: CanvasLayer
var _normal_max_fps: int = 0
var _game_active: bool = false
var _app_active: bool = true
var _keep_on_overridden: bool = false
var _previous_keep_on: bool = false


func _ready() -> void:
	_normal_max_fps = Engine.max_fps
	screen_filter = SCREEN_FILTER.instantiate()
	add_child(screen_filter)
	SaveStore.loaded.connect(_on_save_loaded)
	SaveStore.saving.connect(_on_save_saving)
	_on_save_loaded()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
				NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			_app_active = false
			_apply_keep_screen_on()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN, \
				NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_app_active = true
			_apply_keep_screen_on()


func _exit_tree() -> void:
	_game_active = false
	_app_active = false
	_apply_keep_screen_on()


## Поменять настройку (ключ — как в SPECS) и сразу применить. На диск не пишет — для этого SaveStore.save()
func set_value(key: String, value: Variant) -> void:
	set(SPECS[key][0], _checked(key, value))
	_apply()


## Текущее значение настройки по ключу из SPECS
func get_value(key: String) -> Variant:
	return get(SPECS[key][0])


func automatic_graphics_preset() -> int:
	if OS.has_feature("aurora") or OS.has_feature("aurora_armv7"):
		return GraphicsPreset.PERFORMANCE
	return GraphicsPreset.BALANCED if OS.has_feature("android") else GraphicsPreset.QUALITY


func set_graphics_preset(preset: int) -> void:
	graphics_preset = clampi(preset, GraphicsPreset.AUTO, GraphicsPreset.CUSTOM)
	_apply_preset()
	graphics_changed.emit()


func set_world_resolution(resolution: int) -> void:
	world_resolution = clampi(resolution, 0, 2)
	set_graphics_preset(GraphicsPreset.CUSTOM)


func set_background_animations(enabled: bool) -> void:
	background_animations = enabled
	set_graphics_preset(GraphicsPreset.CUSTOM)


func set_decorative_effects(quality: int) -> void:
	decorative_effects = clampi(quality, 0, 2)
	set_graphics_preset(GraphicsPreset.CUSTOM)


func _apply_preset() -> void:
	var preset: int = automatic_graphics_preset() if graphics_preset == GraphicsPreset.AUTO else graphics_preset
	if preset == GraphicsPreset.CUSTOM:
		return
	world_resolution = preset - GraphicsPreset.PERFORMANCE
	background_animations = preset != GraphicsPreset.PERFORMANCE
	decorative_effects = world_resolution


## Громкость музыки 0..1 (для ползунков и тестов)
func set_music_volume(value: float) -> void:
	set_value("music", value)


## Громкость звуков 0..1
func set_sfx_volume(value: float) -> void:
	set_value("sfx", value)


## Полный экран бывает только на ПК (на телефоне игра и так на весь экран)
func can_fullscreen() -> bool:
	return not OS.has_feature("mobile") and DisplayServer.get_name() != "headless"


## Вибрация: Godot умеет её на Android, iOS и в браузере.
## Про порт для Авроры не знаем — там пункт пока скрыт
func can_vibrate() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web")


## Сообщить, идёт ли сейчас активная игра на уровне (не пауза и не проигрыш)
func set_game_active(active: bool) -> void:
	_game_active = active
	_apply_keep_screen_on()


## Нужно ли удерживать экран включённым в текущем состоянии
func should_keep_screen_on() -> bool:
	return keep_screen_on and _game_active and _app_active


## Применить все настройки: громкость, полный экран, яркость; экраны узнают по сигналу changed
func _apply() -> void:
	_apply_volumes()
	_apply_fullscreen()
	_apply_battery_saver()
	_apply_keep_screen_on()
	screen_filter.set_levels(brightness, contrast)
	changed.emit()


func _apply_battery_saver() -> void:
	Engine.max_fps = BATTERY_SAVER_MAX_FPS if battery_saver else _normal_max_fps
	if AuroraPerformance.fps_override >= 0:
		Engine.max_fps = AuroraPerformance.fps_override


func _apply_keep_screen_on() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if should_keep_screen_on():
		if not _keep_on_overridden:
			_previous_keep_on = DisplayServer.screen_is_kept_on()
			_keep_on_overridden = true
		DisplayServer.screen_set_keep_on(true)
	elif _keep_on_overridden:
		DisplayServer.screen_set_keep_on(_previous_keep_on)
		_keep_on_overridden = false


## Читаем раздел настроек. Чего нет или что испорчено — по умолчанию
func _on_save_loaded() -> void:
	var saved: Dictionary = SaveStore.get_dictionary(SAVE_KEY)
	for key: String in SPECS:
		set(SPECS[key][0], _checked(key, saved.get(key)))
	var animations: Variant = saved.get("background_animations")
	var resolution := _graphics_index(saved.get("world_resolution"), -1, 2)
	var effects := _graphics_index(saved.get("decorative_effects"), -1, 2)
	var legacy := resolution >= 0 or effects >= 0 or animations is bool
	var fallback := GraphicsPreset.CUSTOM if legacy else GraphicsPreset.AUTO
	graphics_preset = _graphics_index(saved.get("graphics_preset"), fallback, GraphicsPreset.CUSTOM)
	var defaults: int = graphics_preset
	if defaults in [GraphicsPreset.AUTO, GraphicsPreset.CUSTOM]:
		defaults = automatic_graphics_preset()
	world_resolution = resolution if resolution >= 0 else defaults - GraphicsPreset.PERFORMANCE
	decorative_effects = effects if effects >= 0 else defaults - GraphicsPreset.PERFORMANCE
	background_animations = animations if animations is bool else defaults != GraphicsPreset.PERFORMANCE
	graphics_changed.emit()
	_apply()


## Пишем настройки поверх старого раздела: незнакомые ключи не теряем
func _on_save_saving() -> void:
	var saved: Dictionary = SaveStore.get_dictionary(SAVE_KEY)
	for key: String in SPECS:
		saved[key] = get_value(key)
	saved["graphics_preset"] = graphics_preset
	saved["world_resolution"] = world_resolution
	saved["background_animations"] = background_animations
	saved["decorative_effects"] = decorative_effects
	SaveStore.data[SAVE_KEY] = saved


func _graphics_index(value: Variant, fallback: int, maximum: int) -> int:
	if (value is int or value is float) and value >= 0 and value <= maximum and value == int(value):
		return int(value)
	return fallback


## Значение настройки: подходящего типа и в своих пределах, иначе — по умолчанию
func _checked(key: String, value: Variant) -> Variant:
	var spec: Array = SPECS[key]
	var default_value: Variant = spec[1]
	if default_value is bool:
		return value if value is bool else default_value
	if value is int:
		value = float(value)
	if value is float and not is_nan(value):
		return clampf(value, spec[2], spec[3])
	return default_value


## Громкость на шины Master, Music и SFX (0 — шина выключена)
func _apply_volumes() -> void:
	_set_bus_volume(&"Master", 0.0 if muted else master_volume)
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)


func _set_bus_volume(bus: StringName, value: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, value <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, MIN_VOLUME)))


## Окно на весь экран или обратно. Трогаем, только если режим другой
func _apply_fullscreen() -> void:
	if not can_fullscreen():
		return
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var is_full: bool = mode == DisplayServer.WINDOW_MODE_FULLSCREEN \
			or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen != is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen \
				else DisplayServer.WINDOW_MODE_WINDOWED)
