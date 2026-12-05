class_name SettingsSheet
extends Sheet

## Настройки — шторка сверху (Sheet): вкладки (SegmentedTabs) «Звук», «Экран», «Кнопки»,
## «Игра», «Доступность», «Данные». Открывается поверх главного меню и паузы:
## SettingsSheet.show_over(экран). Закрыть — как любую шторку (крестик, Escape,
## «назад» телефона, затемнение, смахнуть вверх).
## Строка — подпись и ползунок (GameSlider) или тумблер (Toggle); всё применяется сразу
## (Settings.set_value). Ползунки сохраняются после короткой паузы или при отпускании,
## остальные настройки — сразу. Закрытие шторки также записывает ожидающие изменения.

## Строки настроек: ключ из Settings.SPECS -> ползунок (GameSlider) или тумблер (Toggle)
var controls: Dictionary[String, Control] = {}
## Вкладки
var tabs: SegmentedTabs
# Что-то меняли, а на диск ещё не записали
var changed: bool = false

var _pages: Control
# Строка «жетонов столько-то, пройдено столько-то» на вкладке «Данные»
var _progress_label: Label
var _graphics_status: Label
var _slider_save_timer: Timer


## Открыть настройки поверх host (экран меню или пауза)
static func show_over(host: Node) -> SettingsSheet:
	var sheet: SettingsSheet = SettingsSheet.new()
	sheet.open(host)
	return sheet


func _init() -> void:
	super()
	name = "SettingsSheet"
	title = "Настройки"
	preferred_width = 616.0
	max_share = UiTokens.SETTINGS_SHEET_HEIGHT
	fixed_height = true
	# Вкладки — над прокруткой: длинная страница листается, а они остаются на месте
	tabs = (load("res://ui/components/segmented_tabs.tscn") as PackedScene).instantiate()
	tabs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tab_scroll: ScrollContainer = preload("res://ui/components/drag_scroll.gd").new()
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.follow_focus = true
	tab_scroll.get_h_scroll_bar().custom_minimum_size.y = UiTokens.SPACE_2
	top_bar.add_child(tab_scroll)
	tab_scroll.add_child(tabs)
	_pages = Control.new()
	_pages.name = "Pages"
	body.add_child(_pages)
	tabs.pages = _pages
	_slider_save_timer = Timer.new()
	_slider_save_timer.one_shot = true
	_slider_save_timer.ignore_time_scale = true
	_slider_save_timer.wait_time = 0.25
	_slider_save_timer.timeout.connect(_save_if_changed)
	add_child(_slider_save_timer)
	_build_tabs()
	closed.connect(_save_if_changed)



func _ready() -> void:
	_pages.resized.connect(_resize_pages)
	_resize_pages()
	Settings.graphics_changed.connect(_sync_graphics)
	_sync_graphics()


func _build_tabs() -> void:
	var titles: PackedStringArray = []
	var sound: VBoxContainer = _add_page("Звук", titles)
	_add_slider(sound, "master", "Общая громкость")
	_add_slider(sound, "music", "Музыка")
	_add_slider(sound, "sfx", "Звуки")
	_add_toggle(sound, "mute", "Без звука")

	var screen: VBoxContainer = _add_page("Экран", titles)
	_add_choice(screen, "graphics_preset", "Графический пресет", Settings.GRAPHICS_NAMES,
			Settings.set_graphics_preset)
	_graphics_status = _add_note(screen, "")
	_add_choice(screen, "world_resolution", "Разрешение мира", ["50%", "67%", "100%"],
			Settings.set_world_resolution)
	_add_choice(screen, "background_animations", "Анимации фона", ["Выкл.", "Вкл."],
			func(index: int) -> void: Settings.set_background_animations(index == 1))
	_add_choice(screen, "decorative_effects", "Декоративные эффекты",
			["Минимум", "Умеренно", "Полные"], Settings.set_decorative_effects)
	_add_slider(screen, "brightness", "Яркость")
	_add_slider(screen, "contrast", "Контраст")
	if Settings.can_fullscreen():
		_add_toggle(screen, "fullscreen", "Полный экран")

	var buttons: VBoxContainer = _add_page("Кнопки", titles)
	_add_toggle(buttons, "separate_jump_button", "Отдельная кнопка прыжка")
	_add_note(buttons, "Чтобы прыгнуть стиком, потяни его вверх.")
	_add_slider(buttons, "touch_scale", "Размер управления")
	_add_slider(buttons, "touch_opacity", "Непрозрачность")
	_add_toggle(buttons, "left_handed", "Для левши (кнопки слева)")
	if Settings.can_vibrate():
		_add_toggle(buttons, "vibration", "Вибрация при уроне")

	var game: VBoxContainer = _add_page("Игра", titles)
	_add_toggle(game, "show_timer", "Показывать таймер")
	_add_toggle(game, "show_hints", "Показывать подсказки")
	_add_note(game, "Подсказка видна, пока ни разу не сделаешь то, чему она учит.")
	_add_toggle(game, "battery_saver", "Экономия батареи")
	_add_note(game, "Картинка обновляется реже — до 30 кадров в секунду, заряд расходуется меньше.")
	_add_toggle(game, "keep_screen_on", "Не выключать экран во время игры")

	var access: VBoxContainer = _add_page("Доступность", titles)
	_add_toggle(access, "reduce_motion", "Меньше анимаций")
	_add_note(access, "Без пружин, сдвигов и движения фона: экраны и окна плавно проявляются.")
	_add_toggle(access, "reduce_flashes", "Меньше вспышек")
	_add_note(access, "Турист снимает без вспышки, ничего не мигает: неуязвимый герой"
			+ " полупрозрачный, крылья к концу бонуса плавно тускнеют.")

	var data: VBoxContainer = _add_page("Данные", titles)
	# Здесь кнопки и пояснения, а не строки с зоной касания, — нужен промежуток
	data.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	_progress_label = _add_note(data, "")
	_add_button(data, "ResetButton", "Сбросить прогресс", GameButton.Variant.DANGER,
			_on_reset_pressed)
	_add_note(data, "Сотрёт рекорды, жетоны, покупки и пройденные подсказки. Настройки останутся.")
	_add_button(data, "HintsAgainButton", "Показать подсказки заново", GameButton.Variant.SECONDARY,
			_on_hints_again_pressed)
	_add_note(data, "Подсказки снова появятся, даже если ты уже всё умеешь. Остальное не сотрётся.")
	_update_progress_label()

	tabs.tabs = titles
	tabs.tab_changed.connect(_on_tab_changed)
	_fit_pages()


## Страница вкладки: столбик строк. Имя узла — название вкладки
func _add_page(page_title: String, titles: PackedStringArray) -> VBoxContainer:
	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = page_title
	# Без промежутков: строка и так высотой с зону касания (TOUCH_MIN)
	rows.add_theme_constant_override(&"separation", 0)
	rows.minimum_size_changed.connect(_fit_pages, CONNECT_DEFERRED)
	_pages.add_child(rows)
	titles.append(page_title)
	return rows


func _resize_pages() -> void:
	for page: Control in _pages.get_children():
		page.size = _pages.size


func _on_tab_changed(_index: int) -> void:
	_fit_pages()
	_scroll.scroll_vertical = 0


## Высота страниц — по открытой (длинная — листается). По скрытым не считаем: у их
## подписей с переносом нет ширины, и высота раздулась бы на весь столбик слов
func _fit_pages() -> void:
	var page: Control = _pages.get_child(tabs.current) as Control
	_pages.custom_minimum_size.y = page.get_combined_minimum_size().y if page != null else 0.0


## Строка: подпись слева, элемент справа
func _add_row(rows: VBoxContainer, text: String, control: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	rows.add_child(row)
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = &"LabelBold"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_stretch_ratio = 0.8
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	row.add_child(control)
	return row


## Ползунок в процентах: справа — значение (и в пузыре над бегунком, пока тянут)
func _add_slider(rows: VBoxContainer, key: String, text: String) -> void:
	var info: Array = Settings.SPECS[key]
	var slider: GameSlider = GameSlider.new()
	slider.name = key
	slider.min_value = info[2]
	slider.max_value = info[3]
	slider.step = 0.05
	slider.value = Settings.get_value(key)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label: Label = Label.new()
	value_label.theme_type_variation = &"LabelBold"
	value_label.custom_minimum_size.x = UiTokens.SETTINGS_VALUE_WIDTH
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.text = slider.value_text()
	slider.value_changed.connect(_on_slider_changed.bind(key, slider, value_label))
	slider.drag_ended.connect(_on_slider_released)
	_add_row(rows, text, slider).add_child(value_label)
	controls[key] = slider


## Тумблер вкл/выкл
func _add_toggle(rows: VBoxContainer, key: String, text: String) -> void:
	var toggle: Toggle = Toggle.new()
	toggle.name = key
	toggle.button_pressed = Settings.get_value(key)
	toggle.toggled.connect(_on_toggled.bind(key))
	_add_row(rows, text, toggle)
	controls[key] = toggle


func _add_choice(rows: VBoxContainer, key: String, text: String, values: PackedStringArray,
		apply_choice: Callable) -> void:
	var choice: OptionButton = preload("res://ui/components/sound_option_button.gd").new()
	choice.name = key
	choice.custom_minimum_size.y = UiTokens.TOUCH_MIN
	for value: String in values:
		choice.add_item(value)
	choice.item_selected.connect(func(index: int) -> void:
		apply_choice.call(index)
		changed = true
		_save_if_changed()
	)
	_add_row(rows, text, choice)
	controls[key] = choice


func _sync_graphics() -> void:
	(controls["graphics_preset"] as OptionButton).select(Settings.graphics_preset)
	(controls["world_resolution"] as OptionButton).select(Settings.world_resolution)
	(controls["background_animations"] as OptionButton).select(int(Settings.background_animations))
	(controls["decorative_effects"] as OptionButton).select(Settings.decorative_effects)
	var performance := get_node("/root/AuroraPerformance")
	_graphics_status.visible = performance.has_world_override or Settings.graphics_preset == Settings.GraphicsPreset.AUTO
	if performance.has_world_override:
		_graphics_status.text = "Диагностика · разрешение мира %s" % performance.world_profile
	else:
		_graphics_status.text = "Применяется «%s»" % Settings.GRAPHICS_NAMES[Settings.automatic_graphics_preset()]


func _add_button(rows: VBoxContainer, node_name: String, text: String, variant: GameButton.Variant,
		on_pressed: Callable) -> void:
	var button: GameButton = GameButton.new()
	button.name = node_name
	button.text = text
	button.variant = variant
	button.size_preset = GameButton.Size.SMALL
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(on_pressed)
	# Кнопки увеличиваются при наведении. В ScrollContainer край страницы обрезается,
	# поэтому даём масштабированию свободное место со всех сторон.
	var frame: MarginContainer = MarginContainer.new()
	frame.name = node_name + "Frame"
	frame.add_theme_constant_override(&"margin_left", UiTokens.SPACE_2)
	frame.add_theme_constant_override(&"margin_top", UiTokens.SPACE_1)
	frame.add_theme_constant_override(&"margin_right", UiTokens.SPACE_2)
	frame.add_theme_constant_override(&"margin_bottom", UiTokens.SPACE_1)
	frame.add_child(button)
	rows.add_child(frame)


## Пояснение мелким шрифтом
func _add_note(rows: VBoxContainer, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = &"LabelCaption"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(label)
	return label


func _on_slider_changed(value: float, key: String, slider: GameSlider, value_label: Label) -> void:
	Settings.set_value(key, value)
	value_label.text = slider.value_text()
	changed = true
	_slider_save_timer.start()


## Отпустили ползунок — записываем
func _on_slider_released(_value_changed: bool) -> void:
	_save_if_changed()


func _on_toggled(on: bool, key: String) -> void:
	Settings.set_value(key, on)
	changed = true
	_save_if_changed()


func _save_if_changed() -> void:
	_slider_save_timer.stop()
	if changed:
		changed = not SaveStore.save()
		if changed:
			Toast.show_message(get_parent(), "Не удалось сохранить настройки")


## Сброс прогресса — только после подтверждения
func _on_reset_pressed() -> void:
	var dialog: Dialog = Dialog.ask(get_parent(), "Сбросить прогресс?",
			"Рекорды, жетоны, покупки и пройденные подсказки сотрутся.\nНастройки останутся.",
			"Сбросить", _on_reset_confirmed, true)
	dialog.name = "ResetDialog"


func _on_reset_confirmed() -> void:
	Progress.reset()
	_update_progress_label()
	_progress_label.text += "\nПрогресс сброшен."


## «Показать подсказки заново» — тоже после подтверждения
func _on_hints_again_pressed() -> void:
	var dialog: Dialog = Dialog.ask(get_parent(), "Показать подсказки заново?",
			"Подсказки снова появятся на уровнях.\nРекорды, жетоны и покупки останутся.",
			"Показать", _on_hints_again_confirmed)
	dialog.name = "HintsAgainDialog"


func _on_hints_again_confirmed() -> void:
	Progress.reset_hints()
	_update_progress_label()
	_progress_label.text += "\nПодсказки покажутся заново."


func _update_progress_label() -> void:
	var done: int = 0
	for i in Levels.LIST.size():
		if Levels.is_completed(i):
			done += 1
	_progress_label.text = "Жетонов в кошельке: %d. Пройдено уровней: %d из %d." % [
		Progress.wallet_tokens, done, Levels.LIST.size()]
