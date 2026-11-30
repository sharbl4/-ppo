extends CanvasLayer

## HUD уровня в дизайн-системе: белые пилюли поверх уровня.
## Слева сверху — сердечки (потерянное «лопается»: раздувается и гаснет, вернувшееся —
## пружиной), счёт (звезда) и общий запас жетонов; числа прокручиваются (CounterChip).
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
var animate_entrance: bool = true
var _appear_tween: Tween
# Анимации сердечек: сердечко -> его твин
var _heart_tweens: Dictionary[TextureRect, Tween] = {}
# Отладочные надписи: правый край и верх из сцены (к ним прибавляется вырез)
var _debug_speed_base: Vector2 = Vector2.ZERO
var _fps_counter_base: Vector2 = Vector2.ZERO
var _progress_player: Node2D
var _progress_start_x: float
var _progress_finish_x: float
var _boss_panel: CenterContainer
var _boss_row: HBoxContainer
var _boss_name: Label
var _boss_hearts: Array[TextureRect] = []
var _boss_meter: ProgressBar
var _timer_allowed: bool = true
var _story_hint: Node2D
var _hint_timer: Timer
var _hint_actor: Node2D
var _hint_probe: Callable
var _hint_target := Vector2.INF
var _hint_best := INF
var _hint_idle := 0.0
var _hint_bounds: Rect2

const HINT_INTERVAL := 0.4
const HINT_DELAY := 4.0

@onready var _margin: MarginContainer = $Margin
@onready var _hearts_row: HBoxContainer = %HeartsRow
@onready var _score: CounterChip = %Score
# Кошелёк и жетоны, собранные за текущую попытку
@onready var _tokens: CounterChip = %Tokens
# Таймер прохождения уровня, сверху по центру
@onready var _level_time: PanelContainer = $LevelTime
@onready var _level_time_label: Label = %TimeText
@onready var _level_progress: CenterContainer = $LevelProgress
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _progress_percent: Label = %ProgressPercent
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
	_build_boss_panel()
	SafeArea.watch(self, _apply_safe_area)
	GameState.lives_changed.connect(_on_lives_changed)
	GameState.score_changed.connect(_score.set_count.bind(true))
	GameState.tokens_changed.connect(_on_token_total_changed)
	Progress.wallet_changed.connect(_on_token_total_changed)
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
	_tokens.set_count(Progress.wallet_tokens + GameState.level_tokens, false)
	for id: StringName in _bonus_rows:
		_bonus_rows[id].visible = GameState.has_bonus(id)
		_bonus_durations[id] = GameState.get_bonus_time(id)
	# Появление: до первого кадра HUD прозрачный, чтобы не мигнуть на месте
	_margin.modulate.a = 0.0
	_level_time.modulate.a = 0.0
	_pause_button.modulate.a = 0.0
	_appear.call_deferred()


func bind_story_hint(actor: Node2D, probe: Callable) -> void:
	_hint_actor = actor
	_hint_probe = probe
	_story_hint = Node2D.new()
	_story_hint.name = "StoryHintArrow"
	_story_hint.hide()
	add_child(_story_hint)
	_story_hint.draw.connect(_draw_story_hint)
	_hint_timer = Timer.new()
	_hint_timer.wait_time = HINT_INTERVAL
	_hint_timer.ignore_time_scale = true
	add_child(_hint_timer)
	_hint_timer.timeout.connect(_sample_story_hint)
	_hint_timer.start()
	SafeArea.watch(self, _fit_story_hint)
	GameState.game_paused.connect(reset_story_hint)


func reset_story_hint(after_retry: bool = false) -> void:
	if _story_hint == null:
		return
	_hint_target = Vector2.INF
	_hint_best = INF
	_hint_idle = HINT_DELAY if after_retry else 0.0
	_show_story_hint(false)


func _sample_story_hint() -> void:
	var target: Vector2 = _hint_probe.call()
	if not target.is_finite():
		_show_story_hint(false)
		_hint_target = target
		_hint_best = INF
		return
	var distance := absf(_hint_actor.global_position.x - target.x)
	if target != _hint_target:
		if _hint_target.is_finite():
			_hint_idle = 0.0
		_hint_target = target
		_hint_best = distance
		_show_story_hint(false)
	elif distance < _hint_best - 14.0:
		_hint_best = distance
		_hint_idle = 0.0
		_show_story_hint(false)
	else:
		_hint_idle += HINT_INTERVAL
	if _hint_idle >= HINT_DELAY:
		_show_story_hint(true)


func _show_story_hint(value: bool) -> void:
	if value == _story_hint.visible:
		return
	_story_hint.visible = value
	if value:
		_position_story_hint()
		RenderingServer.frame_pre_draw.connect(_position_story_hint)
	else:
		RenderingServer.frame_pre_draw.disconnect(_position_story_hint)


func _fit_story_hint() -> void:
	var inset := SafeArea.viewport_insets(get_viewport())
	var viewport_size := get_viewport().get_visible_rect().size
	var low := Vector2(inset.x + 24, inset.y + 88)
	var high := (viewport_size - Vector2(inset.z + 24, inset.w + 126)).max(low)
	_hint_bounds = Rect2(low, high - low)


func _position_story_hint() -> void:
	var point := _hint_actor.get_canvas_transform() * _hint_target
	var center := (point - Vector2(0, 14)).clamp(_hint_bounds.position, _hint_bounds.end)
	_story_hint.position = center
	_story_hint.rotation = (point - center).angle() - PI * 0.5


func _draw_story_hint() -> void:
	_story_hint.draw_colored_polygon(PackedVector2Array([Vector2(-11, -7), Vector2(11, -7),
		Vector2(0, 10)]), UiTokens.INK)
	_story_hint.draw_colored_polygon(PackedVector2Array([Vector2(-7, -4), Vector2(7, -4),
		Vector2(0, 6)]), UiTokens.GOLD)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_position_story_hint):
		RenderingServer.frame_pre_draw.disconnect(_position_story_hint)


func _on_token_total_changed(_count: int) -> void:
	# На финише жетоны переезжают в кошелёк за один кадр.
	_update_token_total.call_deferred()


func _update_token_total() -> void:
	var total: int = Progress.wallet_tokens + GameState.level_tokens
	if total != _tokens.target:
		_tokens.set_count(total, true)


func _build_boss_panel() -> void:
	_boss_panel = CenterContainer.new()
	_boss_panel.name = "BossPanel"
	_boss_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.theme = _level_progress.theme
	add_child(_boss_panel)
	var chip: PanelContainer = PanelContainer.new()
	chip.theme_type_variation = &"PanelChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(chip)
	_boss_row = HBoxContainer.new()
	_boss_row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_boss_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(_boss_row)
	_boss_name = Label.new()
	_boss_name.theme_type_variation = &"LabelBold"
	_boss_row.add_child(_boss_name)
	_boss_panel.hide()


## Имя и жизни видны только во время боя.
func set_boss_health(title: String, remaining: int, maximum: int) -> void:
	_boss_panel.visible = remaining > 0
	if _boss_meter != null:
		_boss_meter.hide()
	if remaining <= 0:
		$HintPanel.set_extra_top(0.0)
		return
	_boss_name.text = title
	while _boss_hearts.size() < maximum:
		var heart: TextureRect = TextureRect.new()
		heart.texture = preload("res://assets/ui/icons/heart.svg")
		heart.custom_minimum_size = Vector2.ONE * UiTokens.HUD_HEART_SIZE
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_boss_row.add_child(heart)
		_boss_hearts.append(heart)
	for i: int in _boss_hearts.size():
		_boss_hearts[i].visible = i < maximum
		_boss_hearts[i].modulate = UiTokens.DANGER if i < remaining else UiTokens.DISABLED_TEXT
	$HintPanel.set_extra_top(_boss_panel.get_combined_minimum_size().y + UiTokens.SPACE_1)


## Спокойный сюжетный бой отмечает этапы полосой вместо сердечек.
func set_boss_meter(title: String, remaining: int, maximum: int) -> void:
	_boss_panel.visible = remaining > 0
	if remaining <= 0:
		$HintPanel.set_extra_top(0.0)
		return
	_boss_name.text = title
	for heart: TextureRect in _boss_hearts:
		heart.hide()
	if _boss_meter == null:
		_boss_meter = %ProgressBar.duplicate() as ProgressBar
		_boss_meter.custom_minimum_size.x = 104
		_boss_row.add_child(_boss_meter)
	_boss_meter.max_value = maximum
	_boss_meter.value = remaining
	_boss_meter.show()
	$HintPanel.set_extra_top(_boss_panel.get_combined_minimum_size().y + UiTokens.SPACE_1)


## Привязать полосу к координатам старта и финиша этой попытки.
func track_level_progress(player: Node2D, finish_x: float) -> void:
	_progress_player = player
	_progress_start_x = player.global_position.x
	_progress_finish_x = finish_x
	_level_progress.show()
	_set_level_progress(0.0)


## Только касание финиша даёт 100%, даже если герой раньше пробежал дальше по X.
func complete_level_progress() -> void:
	_progress_player = null
	_set_level_progress(100.0)


func _set_level_progress(percent: float) -> void:
	_progress_bar.value = percent
	var text: String = "%d%%" % floori(percent)
	if _progress_percent.text != text:
		_progress_percent.text = text


## Размеры и сердечки — из токенов (один раз; отступы от выреза — _apply_safe_area)
func _build() -> void:
	_progress_bar.custom_minimum_size = Vector2(UiTokens.HUD_PROGRESS_WIDTH, UiTokens.HUD_PROGRESS_HEIGHT)
	_progress_percent.custom_minimum_size.x = ceilf(_progress_percent.get_theme_font(&"font")
			.get_string_size("100%", HORIZONTAL_ALIGNMENT_LEFT, -1.0,
					_progress_percent.get_theme_font_size(&"font_size")).x)
	($LevelProgress/Chip/Row as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	(_margin.get_node("VBox") as VBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	(_margin.get_node("VBox/TopRow") as HBoxContainer).add_theme_constant_override(&"separation",
			UiTokens.SPACE_1)
	_hearts_row.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	for i: int in GameState.MAX_LIVES:
		_add_life_heart()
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
	if not animate_entrance:
		_margin.modulate.a = 1.0
		_level_time.modulate.a = 1.0
		_pause_button.modulate.a = 1.0
		return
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
	_level_progress.offset_left = insets.x
	_level_progress.offset_right = -insets.z
	_level_progress.position.y = UiTokens.HUD_PROGRESS_TOP + insets.y
	_boss_panel.offset_left = insets.x
	_boss_panel.offset_right = -insets.z
	_boss_panel.position.y = UiTokens.HINT_TOP + insets.y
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
	if is_instance_valid(_progress_player) and not is_equal_approx(_progress_start_x, _progress_finish_x):
		var fraction: float = inverse_lerp(_progress_start_x, _progress_finish_x, _progress_player.global_position.x)
		_set_level_progress(clampf(fraction * 100.0, 0.0, 99.99))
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
	_level_time.visible = Settings.show_timer and _timer_allowed


func set_chase_countdown(active: bool) -> void:
	_margin.visible = not active
	_debug_speed.self_modulate.a = 0.0 if active else 1.0
	_fps_counter.self_modulate.a = _debug_speed.self_modulate.a


func set_timer_allowed(allowed: bool) -> void:
	_timer_allowed = allowed
	_on_settings_changed()


func _add_life_heart() -> void:
	var heart: TextureRect = TextureRect.new()
	heart.texture = preload("res://assets/ui/icons/heart.svg")
	heart.custom_minimum_size = Vector2.ONE * UiTokens.HUD_HEART_SIZE
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	heart.pivot_offset = heart.custom_minimum_size / 2.0
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hearts_row.add_child(heart)
	_hearts.append(heart)


func _on_lives_changed(lives: int) -> void:
	while _hearts.size() < lives:
		_add_life_heart()
	var animate: bool = _shown_lives >= 0 and not UiMotion.reduced()
	for i: int in _hearts.size():
		var heart: TextureRect = _hearts[i]
		var full: bool = i < lives
		heart.visible = full or i < GameState.MAX_LIVES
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
