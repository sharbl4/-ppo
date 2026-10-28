extends MenuScreen

## Магазин: вкладки «Скины», «Локации», «Уровни» по каталогу ShopCatalog.
## Карточка — превью, название, цена и кнопка: «Купить» (с подтверждением),
## «Надеть» или «Надето». Не хватает жетонов — кнопка серая, под ценой подсказка.
## Товары «скоро» видны с ценой, купить их нельзя. Наверху — жетоны в кошельке.

## Вкладки: вид товара и заголовок (у бонусных уровней пока «скоро»)
const TABS: Array[Dictionary] = [
	{"type": ShopCatalog.SKIN, "title": "Скины"},
	{"type": ShopCatalog.LOCATION, "title": "Локации"},
	{"type": ShopCatalog.BONUS_LEVEL, "title": "Уровни · скоро"},
]
const CARD_SIZE: Vector2 = Vector2(132, 196)
const PREVIEW_SIZE: Vector2 = Vector2(64, 64)
const BUTTON_HEIGHT: float = 40.0
const GREY: Color = Color(0.7, 0.74, 0.82)
const ACCENT: Color = Color(0.91, 0.46, 0.17)

# Окно подтверждения покупки (пока открыто)
var _buy_dialog: ConfirmationDialog

@onready var wallet_label: Label = $Margin/VBox/Header/Wallet
@onready var tabs: TabContainer = $Margin/VBox/Tabs


func _ready() -> void:
	for tab: Dictionary in TABS:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = tab["type"].to_pascal_case()
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var cards: HBoxContainer = HBoxContainer.new()
		cards.name = "Cards"
		cards.add_theme_constant_override("separation", 10)
		scroll.add_child(cards)
		tabs.add_child(scroll)
		tabs.set_tab_title(tabs.get_tab_count() - 1, tab["title"])
	refresh()
	# Для клавиатуры и пульта — фокус на первой доступной кнопке
	_focus_first(0)


## Перестроить карточки и кошелёк (после покупки или смены скина)
func refresh() -> void:
	wallet_label.text = "Жетоны: %d" % Progress.wallet_tokens
	for i: int in TABS.size():
		var cards: HBoxContainer = tabs.get_child(i).get_node("Cards")
		for old: Node in cards.get_children():
			cards.remove_child(old)
			old.queue_free()
		for item: Dictionary in ShopCatalog.items_of(TABS[i]["type"]):
			cards.add_child(_make_card(item))


## Карточка товара: превью, название, цена, подсказка и кнопка
func _make_card(item: Dictionary) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.name = item["id"].to_pascal_case()
	card.custom_minimum_size = CARD_SIZE
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	card.add_child(lines)

	var preview: TextureRect = TextureRect.new()
	preview.texture = ShopCatalog.preview_texture(item)
	preview.custom_minimum_size = PREVIEW_SIZE
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lines.add_child(preview)
	_add_line(lines, item["name"], 16, Color.WHITE)
	_add_line(lines, _price_text(item), 12, GREY)
	var hint: String = _hint_text(item)
	_add_line(lines, hint, 12, ACCENT).name = "Hint"

	# Распорка: кнопка — внизу карточки
	var gap: Control = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(gap)
	var button: Button = Button.new()
	button.name = "Button"
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_setup_button(button, item)
	lines.add_child(button)
	return card


## Надпись и действие кнопки по состоянию товара
func _setup_button(button: Button, item: Dictionary) -> void:
	var id: String = item["id"]
	if item.get("soon", false):
		button.text = "Скоро"
		button.disabled = true
	elif not Progress.is_owned(id):
		button.text = "Купить"
		button.disabled = not Progress.can_buy(id)
		button.pressed.connect(_on_buy_pressed.bind(id))
	elif item["type"] != ShopCatalog.SKIN:
		button.text = "Открыто"
		button.disabled = true
	elif Progress.equipped_skin == id:
		button.text = "Надето"
		button.disabled = true
	else:
		button.text = "Надеть"
		button.pressed.connect(_on_equip_pressed.bind(id))


func _price_text(item: Dictionary) -> String:
	if item["price"] == 0:
		return "Бесплатно"
	return "Цена: %d жетонов" % item["price"]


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


func _add_line(lines: VBoxContainer, text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	lines.add_child(label)
	return label


## Фокус на первую доступную кнопку вкладки tab. Все серые — на «Назад»
func _focus_first(tab: int) -> void:
	for card: Node in tabs.get_child(tab).get_node("Cards").get_children():
		var button: Button = card.find_child("Button", true, false)
		if not button.disabled:
			button.grab_focus()
			return
	$Margin/VBox/Header/BackButton.grab_focus()


## Вернуть фокус на кнопку товара id после перестройки карточек
func _focus_item(id: String) -> void:
	var cards: Node = tabs.get_current_tab_control().get_node("Cards")
	var card: Node = cards.get_node_or_null(id.to_pascal_case())
	var button: Button = card.find_child("Button", true, false) if card != null else null
	if button != null and not button.disabled:
		button.grab_focus()
	else:
		_focus_first(tabs.current_tab)


func _on_buy_pressed(id: String) -> void:
	var item: Dictionary = ShopCatalog.find(id)
	_buy_dialog = confirm("Купить «%s»?" % item["name"],
			"Спишется %d жетонов, останется %d." % [item["price"], Progress.wallet_tokens - item["price"]],
			"Купить", _on_buy_confirmed.bind(id))


func _on_buy_confirmed(id: String) -> void:
	if Progress.buy(id):
		Sfx.play(&"token")
	refresh()
	_focus_item(id)


func _on_equip_pressed(id: String) -> void:
	Progress.equip_skin(id)
	refresh()
	_focus_item(id)
