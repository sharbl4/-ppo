extends CanvasLayer

## HUD уровня в дизайн-системе: белые пилюли поверх уровня.
## Слева сверху — сердечки (потерянное «лопается»: раздувается и гаснет, вернувшееся —
## пружиной), счёт (звезда) и жетоны за уровень; числа прокручиваются (CounterChip).
## Под ними — бонусы: кольцо с иконкой (сколько осталось) и обратный отсчёт; в последние
## BONUS_WARNING_SECONDS отсчёт красный, кольцо красное и пульсирует.
## Сверху по центру — таймер уровня (прячется настройкой), справа — кнопка паузы:
## видно PAUSE_BUTTON_SIZE, касание ловится в PAUSE_BUTTON_HIT, при нажатии сжимается;
## её звук — ui_open шторки паузы (metadata/sound в сцене, своего нет, чтобы не двоился).
## «Меньше анимаций» — без прокрутки, пружин и пульса.

# Сердечки по порядку: первое, второе, третье
var _hearts: Array[TextureRect] = []
# Сколько сердечек было (чтобы понять, какое лопнуло)
var _shown_lives: int = -1
# Полная длительность бонуса, игровых секунд: для доли кольца
var _bonus_durations: Dictionary[StringName, float] = {}
var _pause_tween: Tween
# Появление HUD при старте уровня
var _appear_tween: Tween
# Анимации сердечек: сердечко -> его твин
var _heart_tweens: Dictionary[TextureRect, Tween] = {}
# Отладочные надписи: правый край и верх из сцены (к ним прибавляется вырез)
var _debug_speed_base: Vector2 = Vector2.ZERO
var _fps_counter_base: Vector2 = Vector2.ZERO

@onready var _margin: MarginContainer = $Margin
@onready var _hearts_row: HBoxContainer = %HeartsRow
@onready var _score: CounterChip = %Score
# Жетоны за уровень
@onready var _tokens: CounterChip = %Tokens
# Таймер прохождения уровня, сверху по центру
@onready var _level_time: PanelContainer = $LevelTime
@onready var _level_time_label: Label = %TimeText
@onready var _pause_button: Button = $PauseButton
@onready var _pause_icon: Panel = $PauseButton/Icon
# Отладочная скорость игры и FPS (видны только в отладочной сборке)
@onready var _debug_speed: Label = $DebugSpeed
@onready var _fps_counter: Label = $FpsCounter
# Строки бонусов (кольцо + обратный отсчёт): имя бонуса -> строка.
# Новый бонус: добавь строку в сцену и запись сюда
@onready var _bonus_rows: Dictionary[StringName, Control] = {
	&"glide": $Margin/VBox/GlideBonus,
	&"coffee": $Margin/VBox/CoffeeBonus,
}


func _ready() -> void:
	_build()
	SafeArea.watch(self, _apply_safe_area)
	GameState.lives_changed.connect(_on_lives_changed)
	GameState.score_changed.connect(_score.set_count.bind(true))
	GameState.tokens_changed.connect(_tokens.set_count.bind(true))
	GameState.bonus_started.connect(_on_bonus_started)
	GameState.bonus_ended.connect(_on_bonus_ended)
	_pause_button.pressed.connect(GameState.pause_game)
	_pause_button.button_down.connect(_press_pause_icon.bind(true))
	_pause_button.button_up.connect(_press_pause_icon.bind(false))
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	# Сразу показываем текущие значения
	_on_lives_changed(GameState.lives)
	_score.set_count(GameState.score, false)
	_tokens.set_count(GameState.level_tokens, false)
	for id: StringName in _bonus_rows:
		_bonus_rows[id].visible = GameState.has_bonus(id)
		_bonus_durations[id] = GameState.get_bonus_time(id)
	# Появление: до первого кадра HUD прозрачный, чтобы не мигнуть на месте
	_margin.modulate.a = 0.0
	_level_time.modulate.a = 0.0
	_pause_button.modulate.a = 0.0
	_appear.call_deferred()


## Размеры и сердечки — из токенов (один раз; отступы от выреза — _apply_safe_area)
func _build() -> void:
	(_margin.get_node("VBox") as VBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	(_margin.get_node("VBox/TopRow") as HBoxContainer).add_theme_constant_override(&"separation",
			UiTokens.SPACE_1)
	_hearts_row.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	for i: int in GameState.MAX_LIVES:
		var heart: TextureRect = TextureRect.new()
		heart.texture = load(UiTokens.ICON_DIR + "heart.svg")
		heart.custom_minimum_size = Vector2.ONE * UiTokens.HUD_HEART_SIZE
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		heart.pivot_offset = heart.custom_minimum_size / 2.0
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hearts_row.add_child(heart)
		_hearts.append(heart)
	for row: Control in _bonus_rows.values():
		(row.get_node("Row") as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_1)
		var ring: Control = row.get_node("Row/Ring")
		ring.resized.connect(UiMotion.center_pivot.bind(ring))
	var timer_icon: TextureRect = $LevelTime/Row/Icon
	timer_icon.texture = load(UiTokens.ICON_DIR + "timer.svg")
	timer_icon.custom_minimum_size = Vector2.ONE * UiTokens.HUD_ICON_SIZE
	timer_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	timer_icon.modulate = UiTokens.TEXT_MUTED
	(_level_time.get_node("Row") as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	# Кнопка паузы: зона касания в углу, круг — по центру зоны
	var hit: float = UiTokens.PAUSE_BUTTON_HIT
	_pause_button.custom_minimum_size = Vector2.ONE * hit
	var inset: float = (hit - UiTokens.PAUSE_BUTTON_SIZE) / 2.0
	_pause_icon.position = Vector2.ONE * inset
	_pause_icon.size = Vector2.ONE * UiTokens.PAUSE_BUTTON_SIZE
	_pause_icon.pivot_offset = _pause_icon.size / 2.0
	var glyph: TextureRect = _pause_icon.get_node("Glyph")
	var glyph_inset: float = (UiTokens.PAUSE_BUTTON_SIZE - UiTokens.HUD_ICON_SIZE) / 2.0
	glyph.offset_left = glyph_inset
	glyph.offset_top = glyph_inset
	glyph.offset_right = -glyph_inset
	glyph.offset_bottom = -glyph_inset
	glyph.modulate = UiTokens.INK
	glyph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_debug_speed_base = Vector2(_debug_speed.offset_right, _debug_speed.offset_top)
	_fps_counter_base = Vector2(_fps_counter.offset_right, _fps_counter.offset_top)


## Плавное появление при старте уровня: группа слева (сердечки, счёт, жетоны, бонусы)
## чуть опускается на место и проявляется, таймер и пауза — только проявляются.
## С «Меньше анимаций» сдвига нет, остаётся быстрое проявление
func _appear() -> void:
	var base_y: float = _margin.position.y
	_appear_tween = UiMotion.restart(self, _appear_tween)
	_appear_tween.set_parallel(true)
	if not UiMotion.reduced():
		_margin.position.y = base_y - UiTokens.HUD_APPEAR_SHIFT
		UiMotion.ease_property(_appear_tween, _margin, ^"position:y", base_y,
				UiMotion.motion_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
	UiMotion.ease_property(_appear_tween, _margin, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
	UiMotion.ease_property(_appear_tween, _level_time, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
	UiMotion.ease_property(_appear_tween, _pause_button, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)


## Отступы от края экрана и выреза: слева и сверху — пилюли, сверху — таймер,
## справа сверху — пауза и отладочная скорость. Повторяется при повороте и смене окна
func _apply_safe_area() -> void:
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	_margin.add_theme_constant_override(&"margin_left", roundi(UiTokens.HUD_MARGIN + insets.x))
	_margin.add_theme_constant_override(&"margin_top", roundi(UiTokens.HUD_MARGIN + insets.y))
	_level_time.offset_top = UiTokens.HUD_MARGIN + insets.y
	var hit: float = UiTokens.PAUSE_BUTTON_HIT
	_pause_button.offset_left = -hit - insets.z
	_pause_button.offset_right = -insets.z
	_pause_button.offset_top = insets.y
	_pause_button.offset_bottom = hit + insets.y
	_debug_speed.offset_right = _debug_speed_base.x - insets.z
	_debug_speed.offset_top = _debug_speed_base.y + insets.y
	_fps_counter.offset_right = _fps_counter_base.x - insets.z
	_fps_counter.offset_top = _fps_counter_base.y + insets.y


## Обновляем таймер уровня и, пока бонусы идут, их отсчёт.
## Бонус считается в игровых секундах, а показываем настоящие:
## при ускоренной игре (time_scale > 1) их меньше
func _process(_delta: float) -> void:
	_level_time_label.text = GameState.format_time(GameState.level_time)
	for id: StringName in _bonus_rows:
		var row: Control = _bonus_rows[id]
		if row.visible:
			_update_bonus(id, row)


func _update_bonus(id: StringName, row: Control) -> void:
	var time_label: Label = row.get_node("Row/TimeLabel")
	var ring: ProgressRing = row.get_node("Row/Ring")
	var left: float = GameState.get_bonus_time(id)
	var seconds: float = left / Engine.time_scale
	var warning: bool = seconds < UiTokens.BONUS_WARNING_SECONDS
	time_label.text = "%.1f" % seconds
	time_label.add_theme_color_override(&"font_color", UiTokens.DANGER if warning else UiTokens.INK)
	ring.value = left / _bonus_durations[id] if _bonus_durations.get(id, 0.0) > 0.0 else 0.0
	ring.tone = ProgressRing.Tone.DANGER if warning else ProgressRing.Tone.PRIMARY
	var pulse: float = 0.0
	if warning and not UiMotion.reduced():
		var phase: float = Time.get_ticks_msec() / 1000.0 * UiTokens.BONUS_PULSE_RATE * TAU
		pulse = UiTokens.BONUS_PULSE_SCALE * (0.5 + 0.5 * sin(phase))
	ring.scale = Vector2.ONE * (1.0 + pulse)


## Таймер прохождения можно спрятать в настройках (сам он идёт дальше)
func _on_settings_changed() -> void:
	_level_time.visible = Settings.show_timer


func _on_lives_changed(lives: int) -> void:
	var animate: bool = _shown_lives >= 0 and not UiMotion.reduced()
	for i: int in _hearts.size():
		var heart: TextureRect = _hearts[i]
		var full: bool = i < lives
		var was_full: bool = i < _shown_lives
		var color: Color = UiTokens.DANGER if full else UiTokens.DISABLED
		if not animate or full == was_full:
			heart.modulate = color
			heart.scale = Vector2.ONE
			continue
		var tween: Tween = UiMotion.restart(heart, _heart_tweens.get(heart))
		_heart_tweens[heart] = tween
		if full:
			# Вернулось — пружиной из маленького
			heart.modulate = color
			heart.scale = Vector2.ONE * UiTokens.PRESS_SCALE * UiTokens.PRESS_SCALE
			UiMotion.spring_property(tween, heart, ^"scale", Vector2.ONE)
		else:
			# Лопнуло — раздувается и гаснет, потом серое на месте
			tween.set_parallel(true)
			UiMotion.ease_property(tween, heart, ^"scale", Vector2.ONE * UiTokens.HEART_POP_SCALE,
					UiTokens.DURATION_FAST, UiTokens.EASE_APPEAR)
			UiMotion.ease_property(tween, heart, ^"modulate:a", 0.0,
					UiTokens.DURATION_NORMAL, UiTokens.EASE_LEAVE)
			tween.chain().tween_callback(func() -> void:
				heart.modulate = color
				heart.scale = Vector2.ONE)
	_shown_lives = lives


## Круг паузы сжимается при нажатии и пружинит обратно
func _press_pause_icon(down: bool) -> void:
	_pause_tween = UiMotion.restart(self, _pause_tween)
	var target: Vector2 = Vector2.ONE * (UiTokens.PRESS_SCALE if down else 1.0)
	if down:
		UiMotion.ease_property(_pause_tween, _pause_icon, ^"scale", target,
				UiTokens.DURATION_FAST, UiTokens.EASE_APPEAR)
	else:
		UiMotion.spring_property(_pause_tween, _pause_icon, ^"scale", target)


func _on_bonus_started(id: StringName, duration: float) -> void:
	if _bonus_rows.has(id):
		_bonus_durations[id] = maxf(duration, GameState.get_bonus_time(id))
		_bonus_rows[id].visible = true


func _on_bonus_ended(id: StringName) -> void:
	if _bonus_rows.has(id):
		_bonus_rows[id].visible = false
