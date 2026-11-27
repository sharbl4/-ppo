extends MenuScreen

const NOTICE_FILES: Dictionary = {
	"Nunito · SIL Open Font License 1.1": "res://assets/fonts/OFL_Nunito.txt",
	"Russo One · SIL Open Font License 1.1": "res://assets/fonts/OFL_RussoOne.txt",
	"Lucide · ISC": "res://assets/ui/icons/LICENSE.txt",
	"Feather · MIT": "res://assets/ui/icons/LICENSE_Feather.txt",
}

@onready var _header: ScreenHeader = %Header
@onready var _scroll: ScrollContainer = %Scroll
@onready var _copy: RichTextLabel = %Copy
@onready var _licenses_button: GameButton = %LicensesButton

var _showing_licenses := false
var _notices := ""


func _ready() -> void:
	Sfx.music.zone(self, &"menu")
	_copy.add_theme_font_override(&"bold_font", get_theme_font(&"font", &"LabelBold"))
	_scroll.get_v_scroll_bar().custom_minimum_size.x = UiTokens.SPACE_2
	_header.back_pressed.connect(go_back)
	_licenses_button.pressed.connect(_toggle_licenses)
	_header.back_button.grab_focus()
	_show_overview()


func _show_overview() -> void:
	var music_note := "В эту сборку не входят сторонние музыкальные записи из рабочего саундтрека."
	if ResourceLoader.exists("res://songs_final/songs_final/01_menu.mp3", "AudioStreamMP3"):
		music_note = "В эту сборку включён саундтрек для личной игры. Права на песни, исполнения и записи принадлежат их правообладателям."
	_copy.text = """[b]Выбраться из Омска[/b]
Студенческий проект команды SHERTWG. Август Теске — бэкенд и редактор уровней. Антон Неделько — левел-дизайн и фронтенд. Сюжетные события вымышлены, а реальные места адаптированы для игры.

[b]Музыка[/b]
%s

[b]Карта маршрута[/b]
© OpenStreetMap contributors. Картографические данные доступны по лицензии ODbL 1.0.
openstreetmap.org/copyright

[b]Компоненты и материалы[/b]
Движок Godot — MIT. Шрифты Nunito и Russo One — SIL OFL 1.1. Иконки Lucide — ISC, части Feather — MIT. Полные уведомления и лицензии доступны в игре.""" % music_note


func _toggle_licenses() -> void:
	_showing_licenses = not _showing_licenses
	_licenses_button.text = "Об игре" if _showing_licenses else "Тексты лицензий"
	if _showing_licenses:
		if _notices.is_empty():
			_notices = _build_notices()
		_copy.text = _notices
	else:
		_show_overview()
	_scroll.set_deferred("scroll_vertical", 0)


func _build_notices() -> String:
	var sections: PackedStringArray = ["[b]Godot Engine · MIT[/b]\n" + Engine.get_license_text()]
	for title: String in NOTICE_FILES:
		var path: String = NOTICE_FILES[title]
		var notice := FileAccess.get_file_as_string(path)
		if not notice.is_empty():
			sections.append("[b]%s[/b]\n%s" % [title, notice])
	var credits: PackedStringArray = ["[b]Сторонние компоненты Godot[/b]"]
	for component: Dictionary in Engine.get_copyright_info():
		credits.append("\n" + str(component["name"]))
		for part: Dictionary in component["parts"]:
			credits.append("%s · %s" % [", ".join(part["copyright"]), part["license"]])
	sections.append("\n".join(credits))
	var licenses := Engine.get_license_info()
	for title: String in licenses:
		sections.append("[b]%s[/b]\n%s" % [title, licenses[title]])
	return "\n\n".join(sections)
