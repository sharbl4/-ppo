extends MenuScreen

## Магазин скинов по каталогу ShopCatalog,
## наверху — кошелёк (WalletChip). Карточка (Card) — превью, название, цена, подсказка
## и кнопка: «Купить» (с подтверждением), «Надеть» или «Надето».
## Не хватает жетонов — кнопка выключена, в подсказке — сколько не хватает. Надетый
## скин — выбранная карточка. Превью героев «дышат».
## Покупка: жетоны улетают из кошелька в карточку, карточка вспыхивает (без вспышки при
## «меньше вспышек») и подпрыгивает, тост «Куплено!». «Надеть» — герой на карточке прыгает.
## «Меньше анимаций» — без полёта, дыхания и прыжков.

# Окно подтверждения покупки (пока открыто)
var _buy_dialog: Dialog
# Карточки по id товара
var _cards: Dictionary[String, Card] = {}

@onready var header: ScreenHeader = %Header
var wallet: WalletChip
@onready var _pages: Control = %Pages
@onready var _effects: Control = %Effects
@onready var _margin: MarginContainer = $Margin
@onready var _layout: VBoxContainer = $Margin/Layout
@onready var _body: Control = $Margin/Layout/Body
@onready var _catalog: VBoxContainer = $Margin/Layout/Body/Catalog
@onready var _section_title: Label = $Margin/Layout/Body/Catalog/SectionTitle
var _social_links: HFlowContainer


func _ready() -> void:
	Sfx.music.zone(self, &"menu")
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	_layout.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_catalog.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	header.back_pressed.connect(go_back)
	wallet = WalletChip.new()
	wallet.name = "Wallet"
	header.slot.add_child(wallet)
	wallet.owner = self
	wallet.unique_name_in_owner = true
	_pages.add_child(_make_skin_page())
	_social_links = add_jvcr_links(_catalog)
	_social_links.minimum_size_changed.connect(_resize_catalog)
	refresh()
	# Для клавиатуры и пульта — фокус на первой доступной кнопке
	if not OS.has_feature("mobile"):
		_focus_first()


func _process(_delta: float) -> void:
	# Превью героев «дышат»: вытягиваются вверх от ног, каждое в своей фазе
	var time: float = Time.get_ticks_msec() / 1000.0
	var phase: float = 0.0
	for id: String in _cards:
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


## В альбомном окне карточки листаются вбок, в портретном переносятся по строкам.
## Край тает, только если в ту сторону есть что листать.
func _make_skin_page() -> EdgeFade:
	var page: EdgeFade = EdgeFade.new()
	page.name = "Skins"
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scroll: ScrollContainer = preload("res://ui/components/drag_scroll.gd").new()
	scroll.name = "Scroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.follow_focus = true
	scroll.get_v_scroll_bar().custom_minimum_size.x = UiTokens.SPACE_2
	page.add_child(scroll)
	var bar: HScrollBar = scroll.get_h_scroll_bar()
	bar.value_changed.connect(_update_fade.bind(page, bar).unbind(1))
	bar.changed.connect(_update_fade.bind(page, bar))
	bar.visibility_changed.connect(_update_fade.bind(page, bar))
	var cards := HFlowContainer.new()
	cards.name = "Cards"
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override(&"h_separation", UiTokens.SPACE_3)
	cards.add_theme_constant_override(&"v_separation", UiTokens.SPACE_3)
	scroll.add_child(cards)
	for item: Dictionary in ShopCatalog.items_of(ShopCatalog.SKIN):
		var card: Card = _make_card(item)
		cards.add_child(card)
		_cards[item["id"]] = card
	resized.connect(_fit_cards.bind(scroll, cards))
	_body.resized.connect(_fit_catalog_height.bind(scroll, cards))
	cards.minimum_size_changed.connect(_fit_catalog_height.bind(scroll, cards))
	_fit_cards.call_deferred(scroll, cards)
	return page


func _fit_cards(scroll: ScrollContainer, cards: HFlowContainer) -> void:
	var portrait := size.y > size.x
	var row_width := 0.0
	if not portrait:
		row_width = UiTokens.SPACE_3 * maxi(cards.get_child_count() - 1, 0)
		for card: Control in cards.get_children():
			row_width += card.get_combined_minimum_size().x
	cards.custom_minimum_size.x = row_width
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if portrait \
			else ScrollContainer.SCROLL_MODE_AUTO
	_fit_catalog_height(scroll, cards)


func _fit_catalog_height(scroll: ScrollContainer, cards: HFlowContainer) -> void:
	var available: float = _body.size.y - _section_title.get_combined_minimum_size().y \
			- 2 * _catalog.get_theme_constant(&"separation") \
			- _social_links.get_combined_minimum_size().y
	var height: float = maxf(UiTokens.SHOP_CARD_HEIGHT, cards.get_combined_minimum_size().y)
	if scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		height += scroll.get_h_scroll_bar().get_combined_minimum_size().y
	_pages.custom_minimum_size.y = clampf(height, 0.0, maxf(available, 0.0))


func _resize_catalog() -> void:
	var scroll: ScrollContainer = _pages.get_node("Skins/Scroll")
	_fit_catalog_height(scroll, scroll.get_node("Cards"))


func _update_fade(page: EdgeFade, bar: HScrollBar) -> void:
	page.fade_left = bar.visible and bar.value > 0.0
	page.fade_right = bar.visible and bar.value + bar.page < bar.max_value - 1.0


## Карточка товара: превью, название, цена, подсказка и кнопка (состояние — _update_card)
func _make_card(item: Dictionary) -> Card:
	var card: Card = Card.new()
	card.name = item["id"].to_pascal_case()
	card.custom_minimum_size = Vector2(UiTokens.SHOP_CARD_WIDTH, UiTokens.SHOP_CARD_HEIGHT)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 2)
	card.add_child(lines)
	var title := _label(item["name"], &"LabelHeading")
	title.add_theme_font_size_override(&"font_size", UiTokens.SHOP_CARD_TITLE_SIZE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(title)
	var details := HBoxContainer.new()
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	lines.add_child(details)

	# Превью — не в контейнере: его масштаб и сдвиг (дыхание, прыжок) никто не сбрасывает
	var display_size := Vector2.ONE * UiTokens.SHOP_PREVIEW
	var region: Rect2 = item["region"]
	if region.size.x > region.size.y:
		display_size.x *= region.size.aspect()
	var stand: Control = Control.new()
	stand.custom_minimum_size = display_size
	stand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_child(stand)
	var preview: TextureRect = TextureRect.new()
	preview.name = "Preview"
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.texture = ShopCatalog.preview_texture(item)
	preview.size = display_size
	# Дышит и приземляется от ног
	preview.pivot_offset = Vector2(display_size.x / 2.0, display_size.y)
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stand.add_child(preview)

	var pricing := VBoxContainer.new()
	pricing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pricing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pricing.add_theme_constant_override(&"separation", 0)
	details.add_child(pricing)
	pricing.add_child(_price_line(item))
	var hint: Label = _label("", &"LabelHeading")
	hint.name = "Hint"
	hint.add_theme_font_size_override(&"font_size", UiTokens.FONT_SMALL)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pricing.add_child(hint)
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	var price: Label = _label(str(item["price"]) if item["price"] > 0 else "Бесплатно", &"LabelHeading")
	price.add_theme_font_size_override(&"font_size", UiTokens.FONT_SMALL)
	price.name = "Price"
	line.add_child(price)
	return line


## Кнопка, подсказка и выделение карточки по состоянию товара
func _update_card(card: Card, item: Dictionary) -> void:
	var id: String = item["id"]
	var button: GameButton = card.find_child("Button", true, false)
	var hint := card.find_child("Hint", true, false) as Label
	hint.text = _hint_text(item)
	hint.visible = not hint.text.is_empty()
	card.selected = Progress.equipped_skin == id
	button.variant = GameButton.Variant.GHOST
	button.disabled = true
	if not Progress.is_owned(id):
		button.text = "Купить"
		button.variant = GameButton.Variant.PRIMARY
		button.disabled = not Progress.can_buy(id)
	elif Progress.equipped_skin == id:
		button.text = "Надето"
	else:
		button.text = "Надеть"
		button.variant = GameButton.Variant.SECONDARY
		button.disabled = false


## Подсказка под ценой: сколько жетонов не хватает. Иначе пусто
func _hint_text(item: Dictionary) -> String:
	if Progress.is_owned(item["id"]):
		return ""
	var missing: int = item["price"] - Progress.wallet_tokens
	if missing > 0:
		return "Не хватает: %d" % missing
	return ""


## Фокус на первую доступную кнопку. Все выключены — на «Назад»
func _focus_first() -> void:
	for card: Node in _pages.get_node("Skins/Scroll/Cards").get_children():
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
		_focus_first()


## Кнопка на карточке: не куплен — купить, куплен скин — надеть
func _on_item_pressed(id: String) -> void:
	if not Progress.is_owned(id):
		_ask_buy(id)
	else:
		_equip(id)


func _ask_buy(id: String) -> void:
	if is_instance_valid(_buy_dialog) or not Progress.can_buy(id):
		return
	var item: Dictionary = ShopCatalog.find(id)
	_buy_dialog = confirm("Купить «%s»?" % item["name"],
			"Спишется %d жетонов, останется %d." % [item["price"], Progress.wallet_tokens - item["price"]],
			"Купить", _on_buy_confirmed.bind(id))


func _on_buy_confirmed(id: String) -> void:
	if not Progress.can_buy(id):
		refresh()
		return
	if not Progress.buy(id):
		Toast.show_message(self, "Не удалось сохранить покупку")
		return
	Sfx.play(UiTokens.SOUND_PURCHASE)
	refresh()
	_focus_item(id)
	Toast.show_message(self, "Куплено!", &"check")
	_fly_coins(id)


func _equip(id: String) -> void:
	if Progress.equipped_skin == id:
		return
	if not Progress.equip_skin(id):
		Toast.show_message(self, "Не удалось сохранить выбор скина")
		return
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
