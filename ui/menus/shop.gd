extends MenuScreen

## Магазин: вкладки «Скины», «Локации», «Уровни» (SegmentedTabs) по каталогу ShopCatalog,
## наверху — кошелёк (WalletChip). Карточка (Card) — превью, название, цена, подсказка
## и кнопка: «Купить» (с подтверждением), «Надеть», «Надето», «Открыто» или «Скоро».
## Не хватает жетонов — кнопка выключена, в подсказке — сколько не хватает. Надетый
## скин — выбранная карточка. Превью героев «дышат».
## Покупка: жетоны улетают из кошелька в карточку, карточка вспыхивает (без вспышки при
## «меньше вспышек») и подпрыгивает, тост «Куплено!». «Надеть» — герой на карточке прыгает.
## «Меньше анимаций» — без полёта, дыхания и прыжков.

## Вкладки: вид товара и заголовок (у бонусных уровней пока «скоро»)
const TABS: Array[Dictionary] = [
	{"type": ShopCatalog.SKIN, "title": "Скины"},
	{"type": ShopCatalog.LOCATION, "title": "Локации"},
	{"type": ShopCatalog.BONUS_LEVEL, "title": "Уровни · скоро"},
]

# Окно подтверждения покупки (пока открыто)
var _buy_dialog: Dialog
# Карточки по id товара
var _cards: Dictionary[String, Card] = {}

@onready var header: ScreenHeader = %Header
@onready var wallet: WalletChip = %Wallet
@onready var tabs: SegmentedTabs = %Tabs
@onready var _pages: Control = %Pages
@onready var _effects: Control = %Effects
@onready var _margin: MarginContainer = $Margin
@onready var _layout: VBoxContainer = $Margin/Layout


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	_layout.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	header.back_pressed.connect(go_back)
	var titles: PackedStringArray = []
	for tab: Dictionary in TABS:
		_pages.add_child(_make_page(tab["type"]))
		titles.append(tab["title"])
	# Страницы — до вкладок: вкладки сразу показывают первую
	tabs.tabs = titles
	tabs.tab_changed.connect(_focus_first)
	refresh()
	# Для клавиатуры и пульта — фокус на первой доступной кнопке
	_focus_first(0)


func _process(_delta: float) -> void:
	# Превью героев «дышат»: вытягиваются вверх от ног, каждое в своей фазе
	var time: float = Time.get_ticks_msec() / 1000.0
	var phase: float = 0.0
	for id: String in _cards:
		if ShopCatalog.find(id)["type"] != ShopCatalog.SKIN:
			continue
		var preview: Control = preview_of(id)
		phase += 1.0
		if UiMotion.reduced():
			preview.scale = Vector2.ONE
			continue
		var breath: float = (sin(TAU * time / UiTokens.BREATHE_PERIOD + phase) + 1.0) / 2.0
		var grow: float = UiTokens.HERO_BREATHE * breath
		preview.scale = Vector2(1.0 - grow / 2.0, 1.0 + grow)


## Обновить карточки по покупкам и надетому скину (кошелёк следит за собой сам)
func refresh() -> void:
	for id: String in _cards:
		_update_card(_cards[id], ShopCatalog.find(id))


## Карточка товара id (для эффектов и тестов)
func card_of(id: String) -> Card:
	return _cards[id]


## Превью на карточке товара id: оно дышит и прыгает
func preview_of(id: String) -> Control:
	return _cards[id].find_child("Preview", true, false)


## Страница вкладки: карточки в ряд, листаются вбок. Край тает, только если в ту сторону
## есть что листать
func _make_page(type: String) -> EdgeFade:
	var page: EdgeFade = EdgeFade.new()
	page.name = type.to_pascal_case()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var bar: HScrollBar = scroll.get_h_scroll_bar()
	bar.value_changed.connect(_update_fade.bind(page, bar).unbind(1))
	bar.changed.connect(_update_fade.bind(page, bar))
	var cards: HBoxContainer = HBoxContainer.new()
	cards.name = "Cards"
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cards.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	scroll.add_child(cards)
	for item: Dictionary in ShopCatalog.items_of(type):
		var card: Card = _make_card(item)
		cards.add_child(card)
		_cards[item["id"]] = card
	return page


func _update_fade(page: EdgeFade, bar: HScrollBar) -> void:
	page.fade_left = bar.value > 0.0
	page.fade_right = bar.value + bar.page < bar.max_value - 1.0


## Карточка товара: превью, название, цена, подсказка и кнопка (состояние — _update_card)
func _make_card(item: Dictionary) -> Card:
	var card: Card = Card.new()
	card.name = item["id"].to_pascal_case()
	card.custom_minimum_size = Vector2(UiTokens.SHOP_CARD_WIDTH, UiTokens.SHOP_CARD_HEIGHT)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	card.add_child(lines)

	# Превью — не в контейнере: его масштаб и сдвиг (дыхание, прыжок) никто не сбрасывает
	var stand: Control = Control.new()
	stand.custom_minimum_size = Vector2.ONE * UiTokens.SHOP_PREVIEW
	stand.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lines.add_child(stand)
	var preview: TextureRect = TextureRect.new()
	preview.name = "Preview"
	preview.texture = ShopCatalog.preview_texture(item)
	preview.size = Vector2.ONE * UiTokens.SHOP_PREVIEW
	# Дышит и приземляется от ног
	preview.pivot_offset = Vector2(UiTokens.SHOP_PREVIEW / 2.0, UiTokens.SHOP_PREVIEW)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stand.add_child(preview)

	lines.add_child(_label(item["name"], &"LabelHeading"))
	lines.add_child(_price_line(item))
	var hint: Label = _label("", &"LabelCaption")
	hint.name = "Hint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(hint)
	# Распорка: кнопка — внизу карточки
	var gap: Control = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(gap)
	var button: GameButton = GameButton.new()
	button.name = "Button"
	button.size_preset = GameButton.Size.SMALL
	button.pressed.connect(_on_item_pressed.bind(item["id"]))
	lines.add_child(button)
	return card


func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## Цена: монета и число, у бесплатного — «Бесплатно»
func _price_line(item: Dictionary) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	if item["price"] > 0:
		var coin: TextureRect = TextureRect.new()
		coin.texture = load(UiTokens.ICON_DIR + "coins.svg")
		coin.custom_minimum_size = Vector2.ONE * UiTokens.FONT_BODY_SIZE
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		coin.modulate = UiTokens.GOLD_DARK
		line.add_child(coin)
	var price: Label = _label(str(item["price"]) if item["price"] > 0 else "Бесплатно", &"LabelBold")
	price.name = "Price"
	line.add_child(price)
	return line


## Кнопка, подсказка и выделение карточки по состоянию товара
func _update_card(card: Card, item: Dictionary) -> void:
	var id: String = item["id"]
	var button: GameButton = card.find_child("Button", true, false)
	(card.find_child("Hint", true, false) as Label).text = _hint_text(item)
	card.selected = item["type"] == ShopCatalog.SKIN and Progress.equipped_skin == id
	button.variant = GameButton.Variant.GHOST
	button.disabled = true
	if item.get("soon", false):
		button.text = "Скоро"
	elif not Progress.is_owned(id):
		button.text = "Купить"
		button.variant = GameButton.Variant.PRIMARY
		button.disabled = not Progress.can_buy(id)
	elif item["type"] != ShopCatalog.SKIN:
		button.text = "Открыто"
	elif Progress.equipped_skin == id:
		button.text = "Надето"
	else:
		button.text = "Надеть"
		button.variant = GameButton.Variant.SECONDARY
		button.disabled = false


## Подсказка под ценой: пометка товара, «скоро» или сколько не хватает. Иначе пусто
func _hint_text(item: Dictionary) -> String:
	if item.has("note"):
		return item["note"]
	if item.get("soon", false):
		return "Скоро в игре"
	if Progress.is_owned(item["id"]):
		return ""
	var missing: int = item["price"] - Progress.wallet_tokens
	if missing > 0:
		return "Не хватает: %d" % missing
	return ""


## Фокус на первую доступную кнопку вкладки tab. Все выключены — на «Назад»
func _focus_first(tab: int) -> void:
	for card: Node in _pages.get_child(tab).get_node("Scroll/Cards").get_children():
		var button: Button = card.find_child("Button", true, false)
		if not button.disabled:
			button.grab_focus()
			return
	header.back_button.grab_focus()


## Вернуть фокус на кнопку товара id (после покупки она стала другой) или на первую
func _focus_item(id: String) -> void:
	var button: Button = _cards[id].find_child("Button", true, false)
	if not button.disabled:
		button.grab_focus()
	else:
		_focus_first(tabs.current)


## Кнопка на карточке: не куплен — купить, куплен скин — надеть
func _on_item_pressed(id: String) -> void:
	if not Progress.is_owned(id):
		_ask_buy(id)
	elif ShopCatalog.find(id)["type"] == ShopCatalog.SKIN:
		_equip(id)


func _ask_buy(id: String) -> void:
	var item: Dictionary = ShopCatalog.find(id)
	_buy_dialog = confirm("Купить «%s»?" % item["name"],
			"Спишется %d жетонов, останется %d." % [item["price"], Progress.wallet_tokens - item["price"]],
			"Купить", _on_buy_confirmed.bind(id))


func _on_buy_confirmed(id: String) -> void:
	if not Progress.buy(id):
		return
	Sfx.play(UiTokens.SOUND_PURCHASE)
	refresh()
	_focus_item(id)
	Toast.show_message(self, "Куплено!", &"check")
	_fly_coins(id)


func _equip(id: String) -> void:
	Progress.equip_skin(id)
	refresh()
	_focus_item(id)
	_jump(preview_of(id))


## Жетоны улетают из кошелька в превью карточки id, по прилёту карточка вспыхивает
## и подпрыгивает. «Меньше анимаций» — без полёта, только вспышка
func _fly_coins(id: String) -> void:
	var card: Card = _cards[id]
	if UiMotion.reduced():
		_flash(card)
		return
	var to_local: Transform2D = _effects.get_global_transform().affine_inverse()
	var half: Vector2 = Vector2.ONE * UiTokens.COIN_FLY_SIZE / 2.0
	var from: Vector2 = to_local * wallet.get_global_rect().get_center() - half
	var to: Vector2 = to_local * preview_of(id).get_global_rect().get_center() - half
	var last_arrival: float = 0.0
	for i: int in UiTokens.COIN_FLY_COUNT:
		var coin: TextureRect = TextureRect.new()
		coin.texture = load(UiTokens.ICON_DIR + "coins.svg")
		coin.size = Vector2.ONE * UiTokens.COIN_FLY_SIZE
		coin.pivot_offset = half
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		coin.modulate = UiTokens.GOLD_DARK
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.position = from
		_effects.add_child(coin)
		# Твин на самой монете: экран закроют посреди полёта — уйдёт вместе с ней
		var delay: float = i * UiTokens.STAGGER * 2.0
		var tween: Tween = coin.create_tween().set_parallel(true)
		UiMotion.ease_property(tween, coin, ^"position", to, UiTokens.COIN_FLY_TIME,
				UiTokens.EASE_CHANGE).set_delay(delay)
		UiMotion.ease_property(tween, coin, ^"scale", Vector2.ONE * UiTokens.PRESS_SCALE,
				UiTokens.COIN_FLY_TIME, UiTokens.EASE_LEAVE).set_delay(delay)
		tween.chain().tween_callback(coin.queue_free)
		last_arrival = delay + UiTokens.COIN_FLY_TIME
	get_tree().create_timer(last_arrival).timeout.connect(_flash.bind(card))


## Купленная карточка вспыхивает (без вспышки при «меньше вспышек») и подпрыгивает пружиной
func _flash(card: Card) -> void:
	var flash: bool = not Settings.reduce_flashes
	var bump: bool = not UiMotion.reduced()
	if not is_instance_valid(card) or not flash and not bump:
		return
	var tween: Tween = card.create_tween().set_parallel(true)
	if flash:
		var bright: float = UiTokens.FLASH_BRIGHTNESS
		card.modulate = Color(bright, bright, bright)
		UiMotion.ease_property(tween, card, ^"modulate", Color.WHITE,
				UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
	if bump:
		card.scale = Vector2.ONE * UiTokens.HOVER_SCALE
		UiMotion.spring_property(tween, card, ^"scale", card.rest_scale())


## Герой на карточке подпрыгивает (надели): вверх и обратно с приземлением
func _jump(preview: Control) -> void:
	if UiMotion.reduced():
		return
	var tween: Tween = preview.create_tween()
	UiMotion.ease_property(tween, preview, ^"position:y", -UiTokens.HERO_JUMP,
			UiTokens.DURATION_NORMAL, UiTokens.EASE_APPEAR)
	UiMotion.ease_property(tween, preview, ^"position:y", 0.0,
			UiTokens.DURATION_NORMAL, UiTokens.EASE_LEAVE)
