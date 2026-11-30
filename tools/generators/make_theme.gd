extends SceneTree

## Генератор темы интерфейса из дизайн-токенов (ui/design/tokens.gd) →
## ui/theme/game_theme.tres. Руками тему не правим: меняешь токен — запускаешь генератор
## и коммитишь тему вместе с токенами.
##   timeout 60 <godot> --headless --path . -s tools/generators/make_theme.gd
##
## Что внутри:
## - шрифты: по умолчанию Nunito (WEIGHT_REGULAR), кнопки и заголовки — Russo One;
## - Button — основная красная кнопка в GD-стиле: толстая обводка, «тень» снизу
##   (нижняя обводка толще на BUTTON_DEPTH), при нажатии лицо опускается на неё;
## - вариации (theme_type_variation): ButtonSecondary, ButtonGhost, ButtonDanger и круглые
##   ButtonRound, ButtonRoundSecondary, ButtonRoundGhost, ButtonRoundDanger;
##   SegmentTrack, SegmentIndicator (вкладки);
##   LabelTitle, LabelSubtitle, LabelHeading, LabelCaption, LabelSmall,
##   LabelDisplay (белый с обводкой), LabelLogo, LabelOnDark, LabelBadge, LabelBadgeOnDark;
##   PanelLight, PanelDeep;
##   PanelCard, PanelCardSelected, PanelChip, PanelDialog, PanelSheet, PanelSheetTop, PanelToast,
##   PanelCurtain, SheetHandle, Badge, BadgeGold, BadgeDanger, BadgeWarning, BadgeNeutral;
## - окна и диалоги, вкладки, тумблеры, ползунки, полосы прокрутки, поле ввода.

const OUT_PATH: String = "res://ui/theme/game_theme.tres"
const THEME_UID: String = "uid://b64ofdvn1c28g"
const T: GDScript = preload("res://ui/design/tokens.gd")
## Бегунок ползунка: доля радиуса под белое лицо, до края обводки и ширина мягкого
## перехода между ними (около пикселя — это сглаживание края круга)
const KNOB_FACE: float = 0.62
const KNOB_EDGE: float = 0.9
const KNOB_SOFT: float = 0.08

var theme: Theme = Theme.new()
var display_font: Font
var body_font: Font
var body_bold_font: Font


func _initialize() -> void:
	display_font = load(T.FONT_DISPLAY)
	body_font = weighted(T.WEIGHT_REGULAR)
	body_bold_font = weighted(T.WEIGHT_BOLD)
	theme.default_font = body_font
	theme.default_font_size = T.FONT_BODY_SIZE

	labels()
	buttons()
	panels()
	windows()
	tabs()
	inputs()
	scrolls()

	var error: Error = ResourceSaver.save(theme, OUT_PATH)
	if error == OK:
		error = add_uids(OUT_PATH)
	print("Тема: ", OUT_PATH, " — ", "готово" if error == OK else "ошибка %d" % error)
	quit(0 if error == OK else 1)


## Сохраняет UID темы и шрифтов в том же формате, что и редактор Godot.
func add_uids(path: String) -> Error:
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	var read_error: Error = FileAccess.get_open_error()
	if read_error != OK:
		return read_error
	if not lines[0].contains(" uid=\""):
		lines[0] = lines[0].trim_suffix("]") + " uid=\"%s\"]" % THEME_UID
	for i: int in lines.size():
		if not lines[i].begins_with("[ext_resource ") or lines[i].contains(" uid=\""):
			continue
		var resource_path: String = lines[i].get_slice(" path=\"", 1).get_slice("\"", 0)
		var id: int = ResourceLoader.get_resource_uid(resource_path)
		if id != ResourceUID.INVALID_ID:
			lines[i] = lines[i].replace(" path=\"", " uid=\"%s\" path=\"" % ResourceUID.id_to_text(id))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("\n".join(lines))
	return file.get_error()


# ---------- Шрифты и стили ----------

## Nunito нужной насыщенности (шрифт переменный: ось wght)
func weighted(weight: int) -> FontVariation:
	var font: FontVariation = FontVariation.new()
	font.base_font = load(T.FONT_BODY)
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	font.variation_opentype = {wght: weight}
	return font


## Плашка: заливка, обводка, скругление, внутренние отступы
func box(fill: Color, border: Color, border_width: int, radius: int, padding_x: int,
		padding_y: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding_x
	style.content_margin_right = padding_x
	style.content_margin_top = padding_y
	style.content_margin_bottom = padding_y
	style.anti_aliasing = true
	return style


## Рамка фокуса: синяя навигационная обводка вокруг элемента
func focus_frame(radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(Color.TRANSPARENT, T.IRTYSH_BLUE, T.FOCUS_WIDTH, radius + T.FOCUS_GAP, 0, 0)
	style.draw_center = false
	style.set_expand_margin_all(T.FOCUS_GAP)
	return style


# ---------- Надписи ----------

func labels() -> void:
	theme.set_color(&"font_color", &"Label", T.INK)
	label_variation(&"LabelTitle", display_font, T.FONT_TITLE, T.INK)
	label_variation(&"LabelSubtitle", display_font, T.FONT_SUBTITLE, T.INK)
	label_variation(&"LabelHeading", display_font, T.FONT_BUTTON, T.INK)
	label_variation(&"LabelCaption", body_font, T.FONT_CAPTION, T.TEXT_MUTED)
	label_variation(&"LabelSmall", body_font, T.FONT_SMALL, T.TEXT_MUTED)
	label_variation(&"LabelBold", body_bold_font, T.FONT_BODY_SIZE, T.INK)
	label_variation(&"LabelOnDark", body_font, T.FONT_BODY_SIZE, T.WHITE)
	label_variation(&"LabelBadge", body_bold_font, T.FONT_SMALL, T.INK)
	label_variation(&"LabelBadgeOnDark", body_bold_font, T.FONT_SMALL, T.WHITE)
	# Крупная GD-надпись: белый текст с толстой обводкой primary_dark и мягкой тенью
	label_variation(&"LabelDisplay", display_font, T.FONT_TITLE, T.WHITE)
	theme.set_color(&"font_outline_color", &"LabelDisplay", T.PRIMARY_DARK)
	theme.set_constant(&"outline_size", &"LabelDisplay", T.TEXT_OUTLINE)
	theme.set_color(&"font_shadow_color", &"LabelDisplay", T.OVERLAY)
	theme.set_constant(&"shadow_offset_x", &"LabelDisplay", 0)
	theme.set_constant(&"shadow_offset_y", &"LabelDisplay", T.TEXT_SHADOW_OFFSET)
	# Логотип — та же GD-надпись, крупнее
	theme.set_type_variation(&"LabelLogo", &"LabelDisplay")
	theme.set_font_size(&"font_size", &"LabelLogo", T.FONT_LOGO)


func label_variation(type: StringName, font: Font, size: int, color: Color) -> void:
	theme.set_type_variation(type, &"Label")
	theme.set_font(&"font", type, font)
	theme.set_font_size(&"font_size", type, size)
	theme.set_color(&"font_color", type, color)


# ---------- Кнопки ----------

func buttons() -> void:
	# Обычные (скругление RADIUS_MEDIUM) и круглые (ButtonRound…) — для RoundButton
	for shape: Array in [[&"Button", T.RADIUS_MEDIUM], [&"ButtonRound", T.RADIUS_ROUND]]:
		var prefix: StringName = shape[0]
		var radius: int = shape[1]
		button_type(prefix, radius, T.PRIMARY, T.PRIMARY_PRESSED, T.PRIMARY_DARK, T.WHITE)
		button_type(prefix + "Secondary", radius, T.SURFACE, T.BLUE_LIGHT, T.IRTYSH_BLUE, T.INK)
		button_type(prefix + "Danger", radius, T.DANGER, T.DANGER_PRESSED, T.DANGER_DARK, T.WHITE)
		ghost_button(prefix + "Ghost", radius)
	segments()


## Кнопка GD-стиля: лицо fill с обводкой edge, снизу «тень» толщиной BUTTON_DEPTH.
## Нажата — лицо опускается на тень (текст тоже), заливка pressed_fill
func button_type(type: StringName, radius: int, fill: Color, pressed_fill: Color, edge: Color,
		text: Color) -> void:
	if type != &"Button":
		theme.set_type_variation(type, &"Button")
	theme.set_stylebox(&"normal", type, raised(fill, edge, radius))
	theme.set_stylebox(&"hover", type, lifted(fill, edge, radius))
	theme.set_stylebox(&"pressed", type, pressed(pressed_fill, edge, radius))
	theme.set_stylebox(&"hover_pressed", type, pressed(pressed_fill, edge, radius))
	theme.set_stylebox(&"disabled", type, raised(T.DISABLED, T.BORDER, radius))
	theme.set_stylebox(&"focus", type, focus_frame(radius))
	button_text(type, text)


func raised(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(fill, edge, T.OUTLINE, radius, T.SPACE_4, T.SPACE_2)
	style.border_width_bottom = T.OUTLINE + T.BUTTON_DEPTH
	return style


## Под курсором: лицо приподнято на HOVER_LIFT, «тень» под ним длиннее
func lifted(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = raised(fill, edge, radius)
	style.expand_margin_top = T.HOVER_LIFT
	style.border_width_bottom += T.HOVER_LIFT
	return style


func pressed(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(fill, edge, T.OUTLINE, radius, T.SPACE_4, T.SPACE_2)
	# Лицо опускается на высоту «тени»: верх ниже, текст ниже, низ на месте
	style.expand_margin_top = -T.BUTTON_DEPTH
	style.content_margin_top = T.SPACE_2 + T.BUTTON_DEPTH
	return style


## Прозрачная кнопка: только текст; под пальцем — полупрозрачная красная подложка
func ghost_button(type: StringName, radius: int) -> void:
	theme.set_type_variation(type, &"Button")
	var empty: StyleBoxFlat = box(Color.TRANSPARENT, Color.TRANSPARENT, 0, radius, T.SPACE_3, T.SPACE_2)
	var light: StyleBoxFlat = box(T.with_alpha(T.PRIMARY, T.GHOST_TINT_ALPHA), Color.TRANSPARENT, 0,
			radius, T.SPACE_3, T.SPACE_2)
	theme.set_stylebox(&"normal", type, empty)
	theme.set_stylebox(&"hover", type, light)
	theme.set_stylebox(&"pressed", type, light)
	theme.set_stylebox(&"hover_pressed", type, light)
	theme.set_stylebox(&"disabled", type, empty)
	theme.set_stylebox(&"focus", type, focus_frame(radius))
	button_text(type, T.INK)


## Вкладки SegmentedTabs: дорожка и светло-синий индикатор навигации
func segments() -> void:
	theme.set_type_variation(&"SegmentTrack", &"PanelContainer")
	theme.set_stylebox(&"panel", &"SegmentTrack",
			box(T.SURFACE_ALT, T.IRTYSH_BLUE, T.OUTLINE, T.RADIUS_MEDIUM + T.SPACE_1, T.SPACE_1, T.SPACE_1))
	theme.set_type_variation(&"SegmentIndicator", &"Panel")
	theme.set_stylebox(&"panel", &"SegmentIndicator", raised(T.BLUE_LIGHT, T.IRTYSH_BLUE, T.RADIUS_MEDIUM))


func button_text(type: StringName, color: Color) -> void:
	theme.set_font(&"font", type, display_font)
	theme.set_font_size(&"font_size", type, T.FONT_BUTTON)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(state, type, color)
	theme.set_color(&"font_disabled_color", type, T.DISABLED_TEXT)
	for state: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color",
			&"icon_hover_pressed_color", &"icon_focus_color"]:
		theme.set_color(state, type, color)
	theme.set_color(&"icon_disabled_color", type, T.DISABLED_TEXT)
	theme.set_constant(&"h_separation", type, T.SPACE_2)
	theme.set_constant(&"icon_max_width", type, T.ICON_SIZE)


# ---------- Панели ----------

func panels() -> void:
	var card: StyleBoxFlat = box(T.SURFACE, T.BORDER, T.OUTLINE, T.RADIUS_LARGE, T.SPACE_4, T.SPACE_3)
	theme.set_stylebox(&"panel", &"PanelContainer", card)
	theme.set_stylebox(&"panel", &"Panel", card)
	theme.set_type_variation(&"PanelLight", &"PanelContainer")
	theme.set_stylebox(&"panel", &"PanelLight",
			box(T.PRIMARY_LIGHT, T.PRIMARY_DARK, T.OUTLINE, T.RADIUS_LARGE, T.SPACE_4, T.SPACE_3))
	theme.set_type_variation(&"PanelDeep", &"PanelContainer")
	theme.set_stylebox(&"panel", &"PanelDeep",
			box(T.DEEP, T.BLUE_DARK, T.OUTLINE, T.RADIUS_LARGE, T.SPACE_4, T.SPACE_3))
	# Карточка (уровень, товар) — как кнопка: обводка и «тень» снизу; выбранная — красная
	panel_variation(&"PanelCard", raised_panel(T.SURFACE, T.BORDER, T.SPACE_3))
	panel_variation(&"PanelCardSelected", raised_panel(T.PRIMARY_LIGHT, T.PRIMARY_DARK, T.SPACE_3))
	# Фишка (кошелёк в шапке): белая пилюля
	panel_variation(&"PanelChip", box(T.SURFACE, T.BORDER, T.OUTLINE, T.RADIUS_ROUND, T.SPACE_3, T.SPACE_1))
	panel_variation(&"PanelDialog", raised_panel(T.SURFACE, T.PRIMARY_DARK, T.SPACE_5))
	# Шторка снизу: скруглён только верх, снизу прилегает к краю экрана
	var sheet: StyleBoxFlat = box(T.SURFACE, T.PRIMARY_DARK, T.OUTLINE, T.RADIUS_LARGE, T.SPACE_5, T.SPACE_3)
	sheet.border_width_bottom = 0
	sheet.corner_radius_bottom_left = 0
	sheet.corner_radius_bottom_right = 0
	panel_variation(&"PanelSheet", sheet)
	# Шторка сверху: наоборот, скруглён низ, а под ним — «тень», как у кнопок
	var sheet_top: StyleBoxFlat = box(T.SURFACE, T.PRIMARY_DARK, T.OUTLINE, T.RADIUS_LARGE, T.SPACE_5, T.SPACE_3)
	sheet_top.border_width_top = 0
	sheet_top.border_width_bottom = T.OUTLINE + T.BUTTON_DEPTH
	sheet_top.corner_radius_top_left = 0
	sheet_top.corner_radius_top_right = 0
	panel_variation(&"PanelSheetTop", sheet_top)
	theme.set_type_variation(&"SheetHandle", &"Panel")
	theme.set_stylebox(&"panel", &"SheetHandle", box(T.BORDER, Color.TRANSPARENT, 0, T.RADIUS_ROUND, 0, 0))
	# Шторка перехода: иртышский синий для навигации между экранами
	var curtain: StyleBoxFlat = box(T.BLUE_DARK, T.IRTYSH_BLUE, 0, 0, T.SPACE_5, T.SPACE_5)
	curtain.border_width_bottom = T.OUTLINE + T.BUTTON_DEPTH
	panel_variation(&"PanelCurtain", curtain)
	panel_variation(&"PanelToast", box(T.DEEP, T.IRTYSH_BLUE, T.OUTLINE, T.RADIUS_ROUND, T.SPACE_4, T.SPACE_2))
	# Значки: красная заливка со светлым текстом; золотая — с графитовым
	badge(&"Badge", T.PRIMARY, T.PRIMARY_DARK)
	badge(&"BadgeGold", T.GOLD, T.GOLD_DARK)
	badge(&"BadgeDanger", T.DANGER, T.DANGER_DARK)
	badge(&"BadgeWarning", T.WARNING, T.GOLD_DARK)
	badge(&"BadgeNeutral", T.SURFACE_ALT, T.BORDER)


func panel_variation(type: StringName, style: StyleBox) -> void:
	theme.set_type_variation(type, &"PanelContainer")
	theme.set_stylebox(&"panel", type, style)


## Панель с «тенью» снизу, как у кнопки (карточки, диалог)
func raised_panel(fill: Color, edge: Color, padding: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(fill, edge, T.OUTLINE, T.RADIUS_LARGE, padding, padding)
	style.border_width_bottom = T.OUTLINE + T.BUTTON_DEPTH
	return style


## Значок: пилюля с тонкой обводкой BADGE_OUTLINE (он мелкий)
func badge(type: StringName, fill: Color, edge: Color) -> void:
	panel_variation(type, box(fill, edge, T.BADGE_OUTLINE, T.RADIUS_ROUND, T.SPACE_2, 0))


# ---------- Окна и диалоги ----------

func windows() -> void:
	var frame: StyleBoxFlat = box(T.SURFACE, T.PRIMARY_DARK, T.OUTLINE, T.RADIUS_LARGE, T.SPACE_4, T.SPACE_4)
	frame.expand_margin_top = T.SPACE_6
	frame.border_width_bottom = T.OUTLINE + T.BUTTON_DEPTH
	theme.set_stylebox(&"embedded_border", &"Window", frame)
	theme.set_stylebox(&"embedded_unfocused_border", &"Window", frame)
	theme.set_color(&"title_color", &"Window", T.INK)
	theme.set_font(&"title_font", &"Window", display_font)
	theme.set_font_size(&"title_font_size", &"Window", T.FONT_BUTTON)
	theme.set_constant(&"title_height", &"Window", T.SPACE_6)
	theme.set_stylebox(&"panel", &"AcceptDialog",
			box(T.SURFACE, Color.TRANSPARENT, 0, T.RADIUS_LARGE, T.SPACE_4, T.SPACE_3))
	theme.set_constant(&"buttons_separation", &"AcceptDialog", T.SPACE_3)


# ---------- Вкладки ----------

func tabs() -> void:
	theme.set_stylebox(&"panel", &"TabContainer",
			box(T.SURFACE, T.BORDER, T.OUTLINE, T.RADIUS_LARGE, T.SPACE_3, T.SPACE_3))
	var off: StyleBoxFlat = box(T.SURFACE_ALT, T.BORDER, T.OUTLINE, T.RADIUS_MEDIUM, T.SPACE_4, T.SPACE_2)
	var on: StyleBoxFlat = box(T.BLUE_DARK, T.IRTYSH_BLUE, T.OUTLINE, T.RADIUS_MEDIUM, T.SPACE_4, T.SPACE_2)
	theme.set_stylebox(&"tab_unselected", &"TabContainer", off)
	theme.set_stylebox(&"tab_hovered", &"TabContainer", off)
	theme.set_stylebox(&"tab_selected", &"TabContainer", on)
	theme.set_stylebox(&"tab_disabled", &"TabContainer", off)
	theme.set_stylebox(&"tab_focus", &"TabContainer", focus_frame(T.RADIUS_MEDIUM))
	theme.set_font(&"font", &"TabContainer", body_bold_font)
	theme.set_font_size(&"font_size", &"TabContainer", T.FONT_BODY_SIZE)
	theme.set_color(&"font_selected_color", &"TabContainer", T.WHITE)
	for state: StringName in [&"font_hovered_color", &"font_unselected_color"]:
		theme.set_color(state, &"TabContainer", T.INK)
	theme.set_color(&"font_disabled_color", &"TabContainer", T.DISABLED_TEXT)
	theme.set_constant(&"side_margin", &"TabContainer", 0)


# ---------- Тумблеры, ползунки, поля ----------

func inputs() -> void:
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		theme.set_stylebox(state, &"CheckButton", empty)
	theme.set_stylebox(&"focus", &"CheckButton", focus_frame(T.RADIUS_SMALL))
	theme.set_font_size(&"font_size", &"CheckButton", T.FONT_BODY_SIZE)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(state, &"CheckButton", T.INK)

	var track: StyleBoxFlat = box(T.SURFACE_ALT, T.BORDER, T.OUTLINE, T.RADIUS_ROUND, 0, T.SPACE_1)
	var fill: StyleBoxFlat = box(T.PRIMARY, T.PRIMARY_DARK, T.OUTLINE, T.RADIUS_ROUND, 0, T.SPACE_1)
	theme.set_stylebox(&"slider", &"HSlider", track)
	theme.set_stylebox(&"grabber_area", &"HSlider", fill)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", fill)
	theme.set_stylebox(&"focus", &"HSlider", focus_frame(T.RADIUS_SMALL))
	theme.set_icon(&"grabber", &"HSlider", knob(T.PRIMARY_DARK))
	theme.set_icon(&"grabber_highlight", &"HSlider", knob(T.PRIMARY))
	theme.set_icon(&"grabber_disabled", &"HSlider", knob(T.BORDER))

	var field: StyleBoxFlat = box(T.SURFACE, T.BORDER, T.OUTLINE, T.RADIUS_MEDIUM, T.SPACE_3, T.SPACE_2)
	theme.set_stylebox(&"normal", &"LineEdit", field)
	theme.set_stylebox(&"focus", &"LineEdit", focus_frame(T.RADIUS_MEDIUM))
	theme.set_color(&"font_color", &"LineEdit", T.INK)

	theme.set_stylebox(&"background", &"ProgressBar",
			box(T.SURFACE_ALT, T.BORDER, T.OUTLINE, T.RADIUS_ROUND, 0, 0))
	theme.set_stylebox(&"fill", &"ProgressBar",
			box(T.PRIMARY, T.PRIMARY_DARK, T.OUTLINE, T.RADIUS_ROUND, 0, 0))


## Круглый бегунок: белый круг с обводкой ring (как ручка тумблера)
func knob(ring: Color) -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, KNOB_FACE, KNOB_FACE + KNOB_SOFT, KNOB_EDGE,
			KNOB_EDGE + KNOB_SOFT])
	gradient.colors = PackedColorArray([T.WHITE, T.WHITE, ring, ring, T.with_alpha(ring, 0.0)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = T.ICON_SIZE
	texture.height = T.ICON_SIZE
	return texture


# ---------- Прокрутка ----------

func scrolls() -> void:
	for type: StringName in [&"HScrollBar", &"VScrollBar"]:
		theme.set_stylebox(&"scroll", type, box(T.SURFACE_ALT, Color.TRANSPARENT, 0, T.RADIUS_ROUND, 0, 0))
		var grabber: StyleBoxFlat = box(T.IRTYSH_BLUE, Color.TRANSPARENT, 0, T.RADIUS_ROUND, T.SPACE_1, T.SPACE_1)
		theme.set_stylebox(&"grabber", type, grabber)
		theme.set_stylebox(&"grabber_highlight", type, grabber)
		theme.set_stylebox(&"grabber_pressed", type,
				box(T.PRIMARY, Color.TRANSPARENT, 0, T.RADIUS_ROUND, T.SPACE_1, T.SPACE_1))
	theme.set_stylebox(&"focus", &"ScrollContainer", focus_frame(T.RADIUS_MEDIUM))
