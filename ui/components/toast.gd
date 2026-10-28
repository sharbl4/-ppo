class_name Toast
extends Control

## Тост — короткое сообщение сверху по центру («Сохранено», «Надето»): выезжает сверху,
## висит TOAST_TIME и уходит. Касания не ловит, фокус не берёт, работает и на паузе.
## Новый тост сразу убирает прежний. Показать: Toast.show_message(экран, "Текст", &"check").

## Группа показанных тостов (новый убирает прежние)
const GROUP: StringName = &"ui_toast"
const GAME_THEME: Theme = preload("res://ui/theme/game_theme.tres")

var _panel: PanelContainer
var _label: Label
var _icon: TextureRect
var _tween: Tween


func _init() -> void:
	theme = GAME_THEME
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.theme_type_variation = &"PanelToast"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_panel.add_child(row)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2.ONE * UiTokens.ICON_SIZE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.visible = false
	row.add_child(_icon)
	_label = Label.new()
	_label.theme_type_variation = &"LabelOnDark"
	row.add_child(_label)


## Показать сообщение поверх host (экран). icon_name — иконка из assets/ui/icons или пусто
static func show_message(host: Node, message: String, icon_name: StringName = &"") -> Toast:
	for old: Node in host.get_tree().get_nodes_in_group(GROUP):
		old.remove_from_group(GROUP)
		old.queue_free()
	var toast: Toast = Toast.new()
	toast._label.text = message
	if icon_name != &"":
		toast._icon.texture = load(UiTokens.ICON_DIR + icon_name + ".svg")
		toast._icon.visible = true
	toast.add_to_group(GROUP)
	host.add_child(toast)
	toast._play()
	return toast


## Текст тоста
func get_text() -> String:
	return _label.text


func _play() -> void:
	_panel.size = _panel.get_combined_minimum_size()
	var x: float = (size.x - _panel.size.x) / 2.0
	var shown_y: float = UiTokens.SPACE_4
	var hidden_y: float = shown_y if UiMotion.reduced() else -_panel.size.y
	_panel.position = Vector2(x, hidden_y)
	_panel.modulate.a = 0.0
	_tween = UiMotion.restart(self, _tween)
	_tween.set_parallel(true)
	UiMotion.ease_property(_tween, _panel, ^"position:y", shown_y,
			UiMotion.motion_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
	UiMotion.ease_property(_tween, _panel, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_APPEAR)
	_tween.chain().tween_interval(UiTokens.TOAST_TIME)
	UiMotion.ease_property(_tween.chain(), _panel, ^"modulate:a", 0.0,
			UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_LEAVE)
	UiMotion.ease_property(_tween, _panel, ^"position:y", hidden_y,
			UiMotion.motion_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_LEAVE)
	_tween.chain().tween_callback(queue_free)
