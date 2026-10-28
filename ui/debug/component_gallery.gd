extends MenuScreen

## Витрина компонентов (только отладочная сборка: клавиша G в главном меню).
## Все компоненты во всех состояниях: обычный, наведение, нажатие, выключен, фокус.
## «Наведение» и «фокус» здесь показаны подменой стиля — чтобы видеть все сразу,
## а живые кнопки можно потрогать. Внизу — кнопки, открывающие диалог, шторку и тост
## по-настоящему. Наверху — переключатель «меньше анимаций».

const VARIANTS: Array[String] = ["Основная", "Вторичная", "Прозрачная", "Опасная"]
const STATES: Array[String] = ["Обычная", "Наведение", "Нажата", "Выключена", "Фокус"]

@onready var header: ScreenHeader = $Margin/VBox/ScreenHeader
@onready var list: VBoxContainer = $Margin/VBox/Scroll/List
@onready var background: ColorRect = $Background


func _ready() -> void:
	background.color = UiTokens.SURFACE_ALT
	header.back_pressed.connect(go_back)
	_add_motion_switch()
	_add_buttons()
	_add_sizes()
	_add_round()
	_add_inputs()
	_add_tabs()
	_add_surfaces()
	_add_rings()
	_add_overlays()


func _add_motion_switch() -> void:
	var label: Label = Label.new()
	label.text = "Меньше анимаций"
	label.theme_type_variation = &"LabelCaption"
	header.slot.add_child(label)
	var toggle: Toggle = Toggle.new()
	toggle.name = "ReduceMotion"
	toggle.button_pressed = Settings.reduce_motion
	toggle.toggled.connect(func(on: bool) -> void: Settings.set_value("reduce_motion", on))
	header.slot.add_child(toggle)


func _section(title: String) -> VBoxContainer:
	var label: Label = Label.new()
	label.text = title
	label.theme_type_variation = &"LabelSubtitle"
	list.add_child(label)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	list.add_child(box)
	return box


func _row(parent: Container) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	parent.add_child(row)
	return row


func _caption(parent: Container, text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = &"LabelCaption"
	parent.add_child(label)


## Варианты × состояния
func _add_buttons() -> void:
	var box: VBoxContainer = _section("Кнопки GameButton")
	for variant: int in VARIANTS.size():
		var row: HBoxContainer = _row(box)
		for state: int in STATES.size():
			var button: GameButton = GameButton.new()
			button.text = STATES[state]
			button.variant = variant as GameButton.Variant
			row.add_child(button)
			_fake_state(button, state)
		_caption(row, VARIANTS[variant])


## Состояние для показа: наведение и фокус — подменой стиля, нажатие — залипшей кнопкой
func _fake_state(button: GameButton, state: int) -> void:
	match state:
		1:
			button.add_theme_stylebox_override(&"normal", button.get_theme_stylebox(&"hover"))
			button.scale = Vector2.ONE * UiTokens.HOVER_SCALE
		2:
			button.toggle_mode = true
			button.button_pressed = true
		3:
			button.disabled = true
		4:
			var frame: Panel = Panel.new()
			frame.add_theme_stylebox_override(&"panel", button.get_theme_stylebox(&"focus"))
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.set_anchors_preset(Control.PRESET_FULL_RECT)
			button.add_child(frame)


func _add_sizes() -> void:
	var box: VBoxContainer = _section("Размеры и иконки")
	var row: HBoxContainer = _row(box)
	for preset: int in [GameButton.Size.SMALL, GameButton.Size.NORMAL, GameButton.Size.LARGE]:
		var button: GameButton = GameButton.new()
		button.text = ["Маленькая", "Обычная", "Большая"][preset]
		button.size_preset = preset as GameButton.Size
		row.add_child(button)
	var with_icon: GameButton = GameButton.new()
	with_icon.text = "Магазин"
	with_icon.icon_name = &"shopping-bag"
	with_icon.variant = GameButton.Variant.SECONDARY
	row.add_child(with_icon)
	var back: GameButton = GameButton.new()
	back.text = "Назад"
	back.icon_name = &"chevron-left"
	back.variant = GameButton.Variant.GHOST
	back.sound = UiTokens.SOUND_BACK
	row.add_child(back)


func _add_round() -> void:
	var box: VBoxContainer = _section("Круглые RoundButton и IconButton")
	var row: HBoxContainer = _row(box)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var play: RoundButton = RoundButton.new()
	play.icon_name = &"play"
	row.add_child(play)
	for icon: Array in [[&"shopping-bag", "Магазин"], [&"pencil-ruler", "Мои уровни"],
			[&"settings", "Настройки"], [&"users", "Авторы"]]:
		var column: VBoxContainer = VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		var small_round: RoundButton = RoundButton.new()
		small_round.diameter = RoundButton.Diameter.SMALL
		small_round.variant = GameButton.Variant.SECONDARY
		small_round.icon_name = icon[0]
		small_round.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(small_round)
		_caption(column, icon[1])
		row.add_child(column)
	for icon: StringName in [&"pause", &"x", &"volume-2", &"info"]:
		var small: IconButton = IconButton.new()
		small.icon_name = icon
		small.tooltip_text = String(icon)
		row.add_child(small)
	var disabled: RoundButton = RoundButton.new()
	disabled.diameter = RoundButton.Diameter.SMALL
	disabled.icon_name = &"lock"
	disabled.disabled = true
	row.add_child(disabled)


func _add_inputs() -> void:
	var box: VBoxContainer = _section("Тумблер Toggle и ползунок GameSlider")
	var row: HBoxContainer = _row(box)
	for state: int in 3:
		var toggle: Toggle = Toggle.new()
		toggle.button_pressed = state == 1
		toggle.disabled = state == 2
		row.add_child(toggle)
		_caption(row, ["выкл", "вкл", "выключен"][state])
	var slider: GameSlider = GameSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 0.6
	slider.custom_minimum_size.x = UiTokens.ROUND_LARGE * 2
	row.add_child(slider)


func _add_tabs() -> void:
	var box: VBoxContainer = _section("Вкладки SegmentedTabs")
	var pages: Control = Control.new()
	pages.custom_minimum_size.y = UiTokens.BUTTON_HEIGHT_LARGE
	var tabs: SegmentedTabs = SegmentedTabs.new()
	tabs.pages = pages
	for text: String in ["Звук: громкость и музыка", "Экран: яркость и контраст", "Управление: кнопки"]:
		var page: Label = Label.new()
		page.text = text
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		pages.add_child(page)
	tabs.tabs = PackedStringArray(["Звук", "Экран", "Управление"])
	box.add_child(tabs)
	box.add_child(pages)


func _add_surfaces() -> void:
	var box: VBoxContainer = _section("Card, Badge, WalletChip")
	var row: HBoxContainer = _row(box)
	for state: int in 3:
		var card: Card = Card.new()
		card.selected = state == 1
		card.interactive = state == 2
		card.custom_minimum_size = Vector2(UiTokens.ROUND_LARGE * 1.5, UiTokens.ROUND_LARGE)
		var label: Label = Label.new()
		label.text = ["Обычная", "Выбранная", "Нажми меня"][state]
		label.theme_type_variation = &"LabelBold"
		card.add_child(label)
		if state == 2:
			card.pressed.connect(func() -> void: Toast.show_message(self, "Карточка нажата", &"check"))
		row.add_child(card)
	var badges: HBoxContainer = _row(box)
	for tone: Array in [[Badge.Tone.PRIMARY, "Надето", &"check"], [Badge.Tone.GOLD, "Рекорд", &"trophy"],
			[Badge.Tone.DANGER, "−1", &"heart"], [Badge.Tone.WARNING, "Скоро", &"timer"],
			[Badge.Tone.NEUTRAL, "Закрыто", &"lock"]]:
		var badge: Badge = Badge.new()
		badge.tone = tone[0]
		badge.text = tone[1]
		badge.icon_name = tone[2]
		badges.add_child(badge)
	# Кошелёк витрины не трогает настоящий: число ставим сами
	var wallet: WalletChip = WalletChip.new()
	wallet.name = "Wallet"
	wallet.follow_wallet = false
	badges.add_child(wallet)
	wallet.set_count(Progress.wallet_tokens, false)
	for change: int in [5, -5]:
		var button: GameButton = GameButton.new()
		button.text = "%+d" % change
		button.variant = GameButton.Variant.SECONDARY
		button.size_preset = GameButton.Size.SMALL
		button.pressed.connect(func() -> void: wallet.set_count(maxi(wallet.target + change, 0), true))
		badges.add_child(button)


func _add_rings() -> void:
	var box: VBoxContainer = _section("Кольцо ProgressRing")
	var row: HBoxContainer = _row(box)
	var rings: Array[ProgressRing] = []
	for ring_set: Array in [[0.25, ProgressRing.Tone.PRIMARY, &"", false],
			[0.6, ProgressRing.Tone.GOLD, &"coins", false], [1.0, ProgressRing.Tone.WARNING, &"coffee", false],
			[0.4, ProgressRing.Tone.DANGER, &"coffee", true]]:
		var ring: ProgressRing = ProgressRing.new()
		ring.value = ring_set[0]
		ring.tone = ring_set[1]
		ring.icon_name = ring_set[2]
		ring.small = ring_set[3]
		ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ring)
		rings.append(ring)
	var shuffle: GameButton = GameButton.new()
	shuffle.text = "Случайно"
	shuffle.variant = GameButton.Variant.SECONDARY
	shuffle.pressed.connect(func() -> void:
		for ring: ProgressRing in rings:
			ring.animate_to(randf()))
	row.add_child(shuffle)


## Окна поверх экрана: кнопки открывают их по-настоящему
func _add_overlays() -> void:
	var box: VBoxContainer = _section("Окна Dialog, Sheet, Toast")
	var row: HBoxContainer = _row(box)
	var dialog: GameButton = _overlay_button(row, "OpenDialog", "Диалог")
	dialog.pressed.connect(func() -> void:
		confirm("Купить «Снегирь»?", "Спишется 15 жетонов, останется 5.", "Купить",
				Toast.show_message.bind(self, "Куплено", &"check")))
	var danger: GameButton = _overlay_button(row, "OpenDangerDialog", "Опасный диалог")
	danger.variant = GameButton.Variant.DANGER
	danger.pressed.connect(func() -> void:
		confirm("Сбросить прогресс?", "Рекорды, жетоны и покупки сотрутся.", "Сбросить",
				Toast.show_message.bind(self, "Сброшено понарошку", &"trash-2"), true))
	var sheets: HBoxContainer = _row(box)
	var top_sheet: GameButton = _overlay_button(sheets, "OpenSheetTop", "Шторка сверху")
	top_sheet.pressed.connect(_open_settings_sheet)
	var bottom_sheet: GameButton = _overlay_button(sheets, "OpenSheetBottom", "Шторка снизу")
	bottom_sheet.pressed.connect(_open_small_sheet)
	var toast: GameButton = _overlay_button(sheets, "ShowToast", "Тост")
	toast.pressed.connect(func() -> void: Toast.show_message(self, "Настройки сохранены", &"check"))


func _overlay_button(row: HBoxContainer, button_name: String, label: String) -> GameButton:
	var button: GameButton = GameButton.new()
	button.name = button_name
	button.text = label
	button.variant = GameButton.Variant.SECONDARY
	row.add_child(button)
	return button


## Шторка сверху — как будут выглядеть настройки и пауза
func _open_settings_sheet() -> void:
	var sheet: Sheet = Sheet.new()
	sheet.edge = Sheet.Edge.TOP
	sheet.title = "Настройки"
	for setting: String in ["Музыка", "Звуки", "Вибрация", "Меньше анимаций"]:
		var line: HBoxContainer = HBoxContainer.new()
		var label: Label = Label.new()
		label.text = setting
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		line.add_child(Toggle.new())
		sheet.body.add_child(line)
	var slider: GameSlider = GameSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 0.8
	sheet.body.add_child(slider)
	sheet.open(self)


## Шторка снизу — мелкая панель выбора
func _open_small_sheet() -> void:
	var sheet: Sheet = Sheet.new()
	sheet.edge = Sheet.Edge.BOTTOM
	sheet.title = "Поделиться рекордом"
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	for choice: String in ["Скопировать", "Картинкой"]:
		var button: GameButton = GameButton.new()
		button.text = choice
		button.variant = GameButton.Variant.SECONDARY
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(sheet.close.bind(false))
		row.add_child(button)
	sheet.body.add_child(row)
	sheet.open(self)
