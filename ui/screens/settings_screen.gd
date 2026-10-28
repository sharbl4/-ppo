extends MenuScreen

## Настройки: вкладки «Звук», «Экран», «Управление», «Игра», «Доступность», «Данные».
## Открываются из главного меню (как сцена) и из паузы (поверх неё, overlay).
## Всё применяется сразу (Settings.set_value), на диск пишется, когда ползунок
## отпустили, флажок переключили или экран закрыли.
## Строки собираются в коде: новая настройка — строка в _build_tabs().

const GREY: Color = Color(0.7, 0.74, 0.82)

## Строки настроек: ключ из Settings.SPECS -> ползунок (HSlider) или флажок (CheckButton)
var controls: Dictionary = {}
# Что-то меняли, а на диск ещё не записали
var changed: bool = false

# Строка «жетонов столько-то, пройдено столько-то» на вкладке «Данные»
var _progress_label: Label

@onready var tabs: TabContainer = $Margin/VBox/Tabs


func _ready() -> void:
	_build_tabs()


func _exit_tree() -> void:
	_save_if_changed()
	super()


func _build_tabs() -> void:
	var sound: VBoxContainer = _add_tab("Звук")
	_add_slider(sound, "master", "Общая громкость")
	_add_slider(sound, "music", "Музыка")
	_add_slider(sound, "sfx", "Звуки")
	_add_toggle(sound, "mute", "Без звука")

	var screen: VBoxContainer = _add_tab("Экран")
	_add_slider(screen, "brightness", "Яркость")
	_add_slider(screen, "contrast", "Контраст")
	if Settings.can_fullscreen():
		_add_toggle(screen, "fullscreen", "Полный экран")

	var controls_tab: VBoxContainer = _add_tab("Управление")
	_add_slider(controls_tab, "touch_scale", "Размер кнопок")
	_add_slider(controls_tab, "touch_opacity", "Непрозрачность")
	_add_toggle(controls_tab, "left_handed", "Для левши (прыжок слева)")
	if Settings.can_vibrate():
		_add_toggle(controls_tab, "vibration", "Вибрация при уроне")

	var game: VBoxContainer = _add_tab("Игра")
	_add_toggle(game, "show_timer", "Показывать таймер")
	_add_toggle(game, "show_hints", "Показывать подсказки")
	_add_note(game, "Подсказка видна, пока ни разу не сделаешь то, чему она учит.")

	var access: VBoxContainer = _add_tab("Доступность")
	_add_toggle(access, "reduce_flashes", "Меньше вспышек")
	_add_note(access, "Турист снимает без вспышки, ничего не мигает: неуязвимый герой полупрозрачный, крылья к концу бонуса плавно тускнеют.")

	var data: VBoxContainer = _add_tab("Данные")
	_progress_label = _add_note(data, "")
	var reset_button: Button = Button.new()
	reset_button.name = "ResetButton"
	reset_button.text = "Сбросить прогресс"
	reset_button.custom_minimum_size = Vector2(220, 40)
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset_button.pressed.connect(_on_reset_pressed)
	data.add_child(reset_button)
	_add_note(data, "Сотрёт рекорды, жетоны, покупки и пройденные подсказки. Настройки останутся.")
	var hints_button: Button = Button.new()
	hints_button.name = "HintsAgainButton"
	hints_button.text = "Показать подсказки заново"
	hints_button.custom_minimum_size = Vector2(220, 40)
	hints_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hints_button.pressed.connect(_on_hints_again_pressed)
	data.add_child(hints_button)
	_add_note(data, "Подсказки снова появятся, даже если ты уже всё умеешь. Остальное не сотрётся.")
	_update_progress_label()


## Вкладка: прокрутка со столбиком строк. Имя узла — название вкладки
func _add_tab(title: String) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	scroll.add_child(rows)
	return rows


## Ползунок в процентах: подпись, ползунок, значение
func _add_slider(rows: VBoxContainer, key: String, text: String) -> void:
	var info: Array = Settings.SPECS[key]
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	rows.add_child(row)
	var label: Label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.name = key
	slider.min_value = info[2] * 100.0
	slider.max_value = info[3] * 100.0
	slider.step = 5.0
	slider.value = Settings.get_value(key) * 100.0
	slider.custom_minimum_size = Vector2(0, 36)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label: Label = Label.new()
	value_label.custom_minimum_size = Vector2(52, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.text = "%d%%" % roundi(slider.value)
	row.add_child(value_label)
	slider.value_changed.connect(_on_slider_changed.bind(key, value_label))
	slider.drag_ended.connect(_on_slider_released)
	controls[key] = slider


## Флажок вкл/выкл
func _add_toggle(rows: VBoxContainer, key: String, text: String) -> void:
	var toggle: CheckButton = CheckButton.new()
	toggle.name = key
	toggle.text = text
	toggle.button_pressed = Settings.get_value(key)
	toggle.custom_minimum_size = Vector2(0, 40)
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toggle.toggled.connect(_on_toggled.bind(key))
	rows.add_child(toggle)
	controls[key] = toggle


## Пояснение мелким серым шрифтом
func _add_note(rows: VBoxContainer, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", GREY)
	rows.add_child(label)
	return label


func _on_slider_changed(value: float, key: String, value_label: Label) -> void:
	Settings.set_value(key, value / 100.0)
	value_label.text = "%d%%" % roundi(value)
	changed = true
	# Громкость звуков слышно сразу — пробный щелчок
	if key == "master" or key == "sfx":
		Sfx.play(&"click")


## Отпустили ползунок — записываем
func _on_slider_released(_value_changed: bool) -> void:
	_save_if_changed()


func _on_toggled(on: bool, key: String) -> void:
	Settings.set_value(key, on)
	changed = true
	_save_if_changed()


func _save_if_changed() -> void:
	if changed:
		changed = false
		SaveStore.save()


## Сброс прогресса — только после подтверждения
func _on_reset_pressed() -> void:
	var dialog: ConfirmationDialog = confirm("Сбросить прогресс?",
			"Рекорды, жетоны, покупки и пройденные подсказки сотрутся.
Настройки останутся.", "Сбросить", _on_reset_confirmed)
	dialog.name = "ResetDialog"


func _on_reset_confirmed() -> void:
	Progress.reset()
	_update_progress_label()
	_progress_label.text += "\nПрогресс сброшен."


## «Показать подсказки заново» — тоже после подтверждения
func _on_hints_again_pressed() -> void:
	var dialog: ConfirmationDialog = confirm("Показать подсказки заново?",
			"Подсказки снова появятся на уровнях.
Рекорды, жетоны и покупки останутся.", "Показать", _on_hints_again_confirmed)
	dialog.name = "HintsAgainDialog"


func _on_hints_again_confirmed() -> void:
	Progress.reset_hints()
	_update_progress_label()
	_progress_label.text += "
Подсказки покажутся заново."


func _update_progress_label() -> void:
	var done: int = 0
	for i in Levels.LIST.size():
		if Levels.is_completed(i):
			done += 1
	_progress_label.text = "Жетонов в кошельке: %d. Пройдено уровней: %d из %d." \
			% [Progress.wallet_tokens, done, Levels.LIST.size()]
