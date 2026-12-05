extends MenuScreen

## Главное меню в духе Geometry Dash: на живом фоне логотип, большая круглая «Играть»
## (дышит — мягко пульсирует), под ней кнопки с иконками и подписями: «Магазин»,
## «Мои уровни», «Настройки», «Авторы». Справа сверху — кошелёк, слева — «Выход»
## (на Android и iOS его нет). При открытии всё появляется лесенкой (UiMotion.pop_in).
## Escape спрашивает «Выйти из игры?» (фокус на «Отмена»),
## кнопка «назад» на телефоне закрывает игру сразу, как принято на телефоне.
## В отладочной сборке клавиша G открывает витрину компонентов (ui/debug).

const LEVEL_SELECT: String = "res://ui/menus/level_select.tscn"
const SHOP: String = "res://ui/menus/shop.tscn"
const MY_LEVELS: String = "res://ui/menus/my_levels.tscn"
const CREDITS: String = "res://ui/menus/credits.tscn"
const COPYRIGHT: String = "res://ui/menus/copyright.tscn"
const GALLERY: String = "res://ui/debug/component_gallery.tscn"
const GALLERY_ACTION: StringName = &"debug_component_gallery"
const GALLERY_KEY: Key = KEY_G
const NAV_ICON_SIZE := 20

# Открытое окно «Выйти из игры?» (или null)
var _quit_dialog: Dialog = null
var _pulse_tween: Tween
var _row_pulse_tween: Tween

@onready var _play_button: RoundButton = %PlayButton
@onready var _play_pulse: Control = %PlayPulse
@onready var _shop_button: GameButton = %ShopButton
@onready var _my_levels_button: GameButton = %MyLevelsButton
@onready var settings_button: GameButton = %SettingsButton
@onready var _credits_button: GameButton = %CreditsButton
@onready var _exit_button: IconButton = %ExitButton
@onready var _logo: TextureRect = %Logo
@onready var _round_row: HFlowContainer = %RoundRow
@onready var _margin: MarginContainer = $Margin


func _ready() -> void:
	Sfx.music.zone(self, &"menu")
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	_round_row.add_theme_constant_override(&"h_separation", UiTokens.SPACE_3)
	_round_row.add_theme_constant_override(&"v_separation", UiTokens.SPACE_2)
	var button_width := 0.0
	for button: GameButton in _round_row.get_children():
		button.add_theme_constant_override(&"icon_max_width", NAV_ICON_SIZE)
		button.add_theme_font_size_override(&"font_size", UiTokens.FONT_BODY_SIZE)
		button_width = maxf(button_width, button.get_combined_minimum_size().x)
	for button: GameButton in _round_row.get_children():
		button.custom_minimum_size = Vector2(button_width, UiTokens.TOUCH_MIN)
	resized.connect(_fit_orientation)
	_fit_orientation()
	for content: Control in [_play_pulse, _round_row]:
		content.minimum_size_changed.connect(_sync_button_slot.bind(content))
		content.get_parent_control().get_parent_control().resized.connect(_sync_button_slot.bind(content))
		_sync_button_slot(content)
	_play_button.pressed.connect(GameState.go_to_scene.bind(LEVEL_SELECT))
	_shop_button.pressed.connect(GameState.go_to_scene.bind(SHOP))
	_my_levels_button.pressed.connect(GameState.go_to_scene.bind(MY_LEVELS))
	# Настройки — шторка сверху поверх меню, а не отдельный экран
	settings_button.pressed.connect(SettingsSheet.show_over.bind(self))
	_credits_button.pressed.connect(GameState.go_to_scene.bind(CREDITS))
	%CopyrightButton.pressed.connect(GameState.go_to_scene.bind(COPYRIGHT))
	_exit_button.pressed.connect(go_back)
	# На Авроре можно закрыть игровой процесс из меню.
	_exit_button.visible = not OS.has_feature("mobile") or OS.has_feature("aurora")
	if UiRouter.consume_splash_intro():
		_logo.modulate.a = 0.0
		_play_pulse.hide()
		_round_row.hide()
	else:
		_play_button.grab_focus()
		_appear.call_deferred()
	if OS.is_debug_build() and not InputMap.has_action(GALLERY_ACTION):
		# Действие создаём здесь, а не в project.godot, чтобы его не было в релизе
		InputMap.add_action(GALLERY_ACTION)
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = GALLERY_KEY
		InputMap.action_add_event(GALLERY_ACTION, key)


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed(GALLERY_ACTION):
		get_viewport().set_input_as_handled()
		GameState.go_to_scene(GALLERY)
		return
	super(event)


## «Назад» телефона и кнопка «Выход» — выход из игры
func go_back() -> void:
	SaveStore.save()
	get_tree().quit()


## Escape — сначала спросить
func cancel_pressed() -> void:
	if is_instance_valid(_quit_dialog) and _quit_dialog.is_open:
		return
	_quit_dialog = confirm("Выйти из игры?", "", "Выйти", go_back)
	_quit_dialog.name = "QuitDialog"


## Лесенка появления (после раскладки — центры пружин уже на месте), потом «дыхание»
func _appear() -> void:
	var tween: Tween = create_tween().set_parallel(true)
	UiMotion.pop_in_each(tween, [_logo, _play_pulse] + _round_row.get_children(), UiTokens.STAGGER)
	tween.chain().tween_callback(_breathe)


## VBox раскладывает слоты, а содержимое внутри них может двигаться независимо.
func _fit_orientation() -> void:
	var portrait := size.y > size.x
	$Margin/Layout/PortraitTopGap.visible = portrait
	$Margin/Layout/PortraitBottomGap.visible = portrait
	for gap: Control in [$Margin/Layout/TopGap, $Margin/Layout/BottomGap]:
		gap.size_flags_vertical = Control.SIZE_FILL if portrait else Control.SIZE_EXPAND_FILL
		gap.custom_minimum_size.y = UiTokens.SPACE_4 if portrait else 0.0
	_sync_button_slot(_round_row)


func _sync_button_slot(content: Control) -> void:
	var fit: Control = content.get_parent_control()
	var slot: Control = fit.get_parent_control()
	var minimum: Vector2 = content.get_combined_minimum_size()
	var pulse: float = UiTokens.PULSE_SCALE if content == _play_pulse else UiTokens.ROW_PULSE_SCALE
	var requested_width := slot.size.x
	if content == _round_row:
		var item_width: float = _shop_button.get_combined_minimum_size().x
		var separation: float = UiTokens.SPACE_3
		var columns := clampi(floori((slot.size.x + separation) / (item_width + separation)), 1, 5)
		columns = mini(columns, 3) if size.y > size.x or columns < 5 else columns
		var rows := ceili(float(_round_row.get_child_count()) / columns)
		minimum = Vector2(item_width * columns + separation * (columns - 1),
				UiTokens.TOUCH_MIN * rows + UiTokens.SPACE_2 * (rows - 1))
		requested_width = minimum.x
	var width: float = maxf(requested_width, minimum.x * pulse)
	var factor: float = minf(1.0, slot.size.x / maxf(minimum.x * pulse, 1.0))
	slot.custom_minimum_size.y = minimum.y
	fit.size = Vector2(width, minimum.y)
	fit.scale = Vector2.ONE * factor
	fit.position = Vector2((slot.size.x - width * factor) / 2.0, (slot.size.y - minimum.y * factor) / 2.0)
	UiMotion.center_pivot(content)


## Вызывается роутером после того, как заголовок заставки приехал на место логотипа.
func begin_splash_menu_entrance() -> void:
	if UiMotion.reduced():
		finish_splash_menu_entrance()
		return
	# Обе группы стартуют за краем окна. Одинаковый сдвиг сохраняет расстояние между ними.
	var shift: float = get_viewport_rect().end.y - _play_pulse.get_global_rect().position.y
	var tween: Tween = create_tween().set_parallel(true)
	_slide_buttons(tween, _play_pulse, shift, 0.0)
	_slide_buttons(tween, _round_row, shift, UiTokens.STAGGER)
	tween.chain().tween_callback(finish_splash_menu_entrance)


func _slide_buttons(tween: Tween, content: Control, shift: float, delay: float) -> void:
	content.position.y = shift / maxf(content.get_parent_control().scale.y, 0.001)
	content.show()
	UiMotion.ease_property(tween, content, ^"position:y", 0.0, UiTokens.DURATION_TRANSITION,
			UiTokens.EASE_APPEAR).set_delay(delay)


## Открыть меню без движения или завершить выезд кнопок.
func finish_splash_menu_entrance() -> void:
	_logo.modulate.a = 1.0
	_play_pulse.show()
	_round_row.show()
	_play_button.grab_focus()
	_breathe()


## «Играть» мягко пульсирует: тянет нажать. «Меньше анимаций» — стоит
func _breathe() -> void:
	if UiMotion.reduced():
		return
	UiMotion.center_pivot(_play_pulse)
	var half: float = UiTokens.BREATHE_PERIOD / 2.0
	_pulse_tween = UiMotion.restart(self, _pulse_tween).set_loops()
	UiMotion.ease_property(_pulse_tween, _play_pulse, ^"scale", Vector2.ONE * UiTokens.PULSE_SCALE, half,
			UiTokens.EASE_CHANGE)
	UiMotion.ease_property(_pulse_tween, _play_pulse, ^"scale", Vector2.ONE, half, UiTokens.EASE_CHANGE)
	_breathe_row()


## Ряд кнопок дышит ещё медленнее и едва заметно,
## чтобы меню не выглядело статичным. «Меньше анимаций» — стоит
func _breathe_row() -> void:
	UiMotion.center_pivot(_round_row)
	var half: float = UiTokens.ROW_BREATHE_PERIOD / 2.0
	_row_pulse_tween = UiMotion.restart(self, _row_pulse_tween).set_loops()
	UiMotion.ease_property(_row_pulse_tween, _round_row, ^"scale",
			Vector2.ONE * UiTokens.ROW_PULSE_SCALE, half, UiTokens.EASE_CHANGE)
	UiMotion.ease_property(_row_pulse_tween, _round_row, ^"scale", Vector2.ONE, half,
			UiTokens.EASE_CHANGE)
