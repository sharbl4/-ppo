extends SceneTree

## Тест дизайн-токенов: контраст текста (WCAG 2.1) для всех пар «текст на фоне»,
## которые использует интерфейс, шкалы отступов и движения, шрифты и тема. Запуск:
##   timeout 60 <godot> --headless --path . -s tests/test_tokens.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): токены — через load().

## AA для обычного текста и для крупного (от 24 px или от 19 px жирным)
const AA: float = 4.5
const AA_LARGE: float = 3.0
const THEME_PATH: String = "res://ui/theme/game_theme.tres"
const CYRILLIC: String = "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя«»—…№"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var t: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	t = load("res://ui/design/tokens.gd")
	test_contrast()
	test_scales()
	test_fonts()
	test_theme()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


## Относительная яркость по WCAG 2.1
func luminance(color: Color) -> float:
	var sum: float = 0.0
	var weights: Array[float] = [0.2126, 0.7152, 0.0722]
	var channels: Array[float] = [color.r, color.g, color.b]
	for i: int in 3:
		var c: float = channels[i]
		c = c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)
		sum += weights[i] * c
	return sum


func contrast(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Цвет поверх фона с учётом прозрачности
func over(color: Color, background: Color) -> Color:
	return Color(background.lerp(Color(color, 1.0), color.a), 1.0)


func test_contrast() -> void:
	print("Контраст текста")
	var pairs: Array = [
		["ink на primary (кнопка)", t.INK, t.PRIMARY, AA],
		["ink на primary под пальцем", t.INK, t.PRIMARY_PRESSED, AA],
		["ink на primary_light (панель)", t.INK, t.PRIMARY_LIGHT, AA],
		["ink на белом", t.INK, t.SURFACE, AA],
		["ink на surface_alt", t.INK, t.SURFACE_ALT, AA],
		["белый на primary_dark", t.WHITE, t.PRIMARY_DARK, AA],
		["белый на danger", t.WHITE, t.DANGER, AA],
		["белый на danger под пальцем", t.WHITE, t.DANGER_PRESSED, AA],
		["ink на gold", t.INK, t.GOLD, AA],
		["ink на warning", t.INK, t.WARNING, AA],
		["muted на белом", t.TEXT_MUTED, t.SURFACE, AA],
		["muted на surface_alt", t.TEXT_MUTED, t.SURFACE_ALT, AA],
		["muted на primary_light", t.TEXT_MUTED, t.PRIMARY_LIGHT, AA],
		["белый на deep", t.WHITE, t.DEEP, AA],
		["gold на deep (жетоны на тёмном)", t.GOLD, t.DEEP, AA],
		["белый на затемнении поверх primary", t.WHITE, over(t.OVERLAY, t.PRIMARY), AA],
		["ink на подсветке ghost", t.INK, over(t.with_alpha(t.PRIMARY, t.GHOST_TINT_ALPHA), t.SURFACE), AA],
		["выключенное (крупный текст)", t.DISABLED_TEXT, t.DISABLED, AA_LARGE],
		# Крупная GD-надпись: белый читается за счёт обводки primary_dark
		["обводка GD-надписи", t.WHITE, t.PRIMARY_DARK, AA_LARGE],
	]
	for pair: Array in pairs:
		var ratio: float = contrast(pair[1], pair[2])
		check(ratio >= pair[3], "%s: %.2f (нужно %.1f)" % [pair[0], ratio, pair[3]])
	# Белого текста на зелёном нет: он не проходит даже 3:1
	check(contrast(t.WHITE, t.PRIMARY) < AA_LARGE, "белый на primary не годится (%.2f) — не используем"
			% contrast(t.WHITE, t.PRIMARY))


func test_scales() -> void:
	print("Шкалы")
	var spaces: Array[int] = [t.SPACE_1, t.SPACE_2, t.SPACE_3, t.SPACE_4, t.SPACE_5, t.SPACE_6, t.SPACE_7]
	var ok: bool = true
	for i: int in spaces.size():
		ok = ok and spaces[i] % 4 == 0 and (i == 0 or spaces[i] > spaces[i - 1])
	check(ok, "отступы кратны 4 и растут")
	var fonts: Array[int] = [t.FONT_TITLE, t.FONT_SUBTITLE, t.FONT_BUTTON, t.FONT_BODY_SIZE,
			t.FONT_CAPTION, t.FONT_SMALL]
	ok = true
	for i: int in range(1, fonts.size()):
		ok = ok and fonts[i] < fonts[i - 1]
	check(ok and t.FONT_SMALL >= 11, "размеры шрифта убывают, мелкий не меньше 11")
	check(t.TOUCH_MIN >= 44 and t.BUTTON_HEIGHT >= t.TOUCH_MIN and t.ROUND_SMALL >= t.TOUCH_MIN,
			"кнопки не меньше зоны касания")
	check(t.DURATION_FAST < t.DURATION_NORMAL and t.DURATION_NORMAL < t.DURATION_SMOOTH
			and t.DURATION_SMOOTH < t.DURATION_SHEET and t.DURATION_TRANSITION <= 0.5,
			"длительности растут, переход не дольше 0.5 с")
	check(t.SPRING_DAMPING > 0.0 and t.SPRING_DAMPING < 1.0, "пружина затухает и чуть пружинит")


func test_fonts() -> void:
	print("Шрифты")
	for path: String in [t.FONT_DISPLAY, t.FONT_BODY]:
		var font: Font = load(path)
		var missing: String = ""
		for c: String in CYRILLIC:
			if not font.has_char(c.unicode_at(0)):
				missing += c
		check(missing == "", "%s: кириллица и знаки на месте%s" % [path.get_file(),
				"" if missing == "" else " (нет: " + missing + ")"])
		var license: String = path.get_base_dir() + "/OFL_" + path.get_file().get_slice("-", 0) + ".txt"
		check(FileAccess.file_exists(license), "лицензия рядом: " + license.get_file())
	check(FileAccess.file_exists("res://assets/ui/icons/LICENSE.txt"), "лицензия иконок рядом")


func test_theme() -> void:
	print("Тема")
	var theme: Theme = load(THEME_PATH)
	check(theme != null, "тема загружается")
	check(theme.get_color(&"font_color", &"Label").is_equal_approx(t.INK), "текст — ink")
	check(theme.get_stylebox(&"normal", &"Button").bg_color.is_equal_approx(t.PRIMARY), "кнопка — primary")
	check(theme.get_color(&"font_color", &"Button").is_equal_approx(t.INK), "текст кнопки — ink")
	check(theme.get_stylebox(&"normal", &"Button").border_width_bottom == t.OUTLINE + t.BUTTON_DEPTH,
			"у кнопки «тень» снизу")
	for type: StringName in [&"ButtonSecondary", &"ButtonGhost", &"ButtonDanger", &"LabelTitle",
			&"LabelCaption", &"LabelDisplay", &"PanelLight"]:
		check(theme.get_type_variation_base(type) != &"", "вариация есть: " + type)
	check(theme.get_color(&"font_outline_color", &"LabelDisplay").is_equal_approx(t.PRIMARY_DARK)
			and theme.get_constant(&"outline_size", &"LabelDisplay") == t.TEXT_OUTLINE,
			"GD-надпись: белая с обводкой primary_dark")
