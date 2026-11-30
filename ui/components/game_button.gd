@tool
class_name GameButton
extends Button

## Кнопка интерфейса в GD-стиле: толстая обводка, «тень» снизу (тема game_theme).
## Варианты: PRIMARY (зелёная — главное действие), SECONDARY (белая), GHOST (только текст),
## DANGER (красная — удалить, сбросить). Размеры: SMALL, NORMAL, LARGE.
## Иконка — по имени файла из assets/ui/icons (icon_name = &"play").
##
## Отклик: наведение и фокус с клавиатуры — масштаб HOVER_SCALE (лицо приподнимается — это тема),
## нажатие — «вдавливание» (лицо опускается на «тень», масштаб PRESS_SCALE) и пружинный
## возврат; звук sound; короткая вибрация, если включена и телефон умеет.
## «Меньше анимаций» — без масштаба и пружины (цвета и «вдавливание» темы остаются).
## Звучит сама — общий щелчок Sfx её пропускает.

enum Variant { PRIMARY, SECONDARY, GHOST, DANGER }
enum Size { SMALL, NORMAL, LARGE, ACTION_HINT }

## Суффикс вариации темы для каждого варианта (Button…, ButtonRound…)
const VARIANT_SUFFIX: Dictionary = {
	Variant.PRIMARY: "",
	Variant.SECONDARY: "Secondary",
	Variant.GHOST: "Ghost",
	Variant.DANGER: "Danger",
}

## Вид кнопки
@export var variant: Variant = Variant.PRIMARY:
	set(value):
		variant = value
		_restyle()
## Размер: высота и шрифт
@export var size_preset: Size = Size.NORMAL:
	set(value):
		size_preset = value
		_restyle()
## Иконка — имя файла из assets/ui/icons без .svg. Пусто — без иконки
@export var icon_name: StringName = &"":
	set(value):
		icon_name = value
		_restyle()
## Звук нажатия (UiTokens.SOUND_*). «Назад» — SOUND_BACK
@export var sound: StringName = UiTokens.SOUND_PRESS
## Вибрация при нажатии (если включена в настройках и телефон умеет)
@export var haptic: bool = true

# Масштаб и пружина: новая анимация прерывает прежнюю
var _tween: Tween
# Кнопку держат (между button_down и button_up)
var _held: bool = false


func _init() -> void:
	# Иконки — гладкие: в проекте по умолчанию пиксельный фильтр (для графики игры)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	_restyle()
	if Engine.is_editor_hint():
		return
	resized.connect(UiMotion.center_pivot.bind(self))
	mouse_entered.connect(_on_hover_changed)
	mouse_exited.connect(_on_hover_changed)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_hover_changed)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	pressed.connect(_on_pressed)
	UiMotion.center_pivot(self)


## Масштаб, к которому кнопка стремится сейчас: под курсором, в фокусе или обычный.
## Фокус увеличивает только при клавиатуре и пульте: после касания он тоже бывает
## (диалог ставит его на «Отмена»), но пальцу подсказка не нужна
func rest_scale() -> Vector2:
	if not disabled and (is_hovered() or has_focus() and MenuScreen.keyboard_used):
		return Vector2.ONE * UiTokens.HOVER_SCALE
	return Vector2.ONE


## Начало имени вариации темы: обычная кнопка — Button, круглая — ButtonRound
func _style_prefix() -> String:
	return "Button"


## Высота и шрифт по размеру
func _apply_size() -> void:
	var height: int = UiTokens.BUTTON_HEIGHT_LARGE if size_preset == Size.LARGE else UiTokens.BUTTON_HEIGHT
	custom_minimum_size.y = 30 if size_preset == Size.ACTION_HINT else height
	if size_preset == Size.ACTION_HINT:
		add_theme_constant_override(&"icon_max_width", 16)
	else:
		remove_theme_constant_override(&"icon_max_width")
	match size_preset:
		Size.ACTION_HINT:
			add_theme_font_size_override(&"font_size", 14)
		Size.SMALL:
			add_theme_font_size_override(&"font_size", UiTokens.FONT_BODY_SIZE)
		Size.LARGE:
			add_theme_font_size_override(&"font_size", UiTokens.FONT_SUBTITLE)
		_:
			remove_theme_font_size_override(&"font_size")


func _restyle() -> void:
	var type: String = _style_prefix() + VARIANT_SUFFIX[variant]
	theme_type_variation = &"" if type == "Button" else StringName(type)
	icon = load(UiTokens.ICON_DIR + icon_name + ".svg") if icon_name != &"" else null
	expand_icon = false
	_apply_size()


func _animate_scale(target: Vector2, spring: bool) -> void:
	if UiMotion.reduced():
		if _tween != null:
			_tween.kill()
		scale = Vector2.ONE
		return
	_tween = UiMotion.restart(self, _tween)
	if spring:
		UiMotion.spring_property(_tween, self, ^"scale", target)
	else:
		UiMotion.ease_property(_tween, self, ^"scale", target, UiTokens.DURATION_FAST, UiTokens.EASE_APPEAR)


func _on_hover_changed() -> void:
	if not _held:
		_animate_scale(rest_scale(), false)


func _on_focus_entered() -> void:
	# Звук фокуса — только при навигации с клавиатуры или пульта (касание тоже даёт фокус)
	if MenuScreen.keyboard_used:
		Sfx.play(UiTokens.SOUND_FOCUS)
	_on_hover_changed()


func _on_button_down() -> void:
	_held = true
	_animate_scale(Vector2.ONE * UiTokens.PRESS_SCALE, false)


## Отпустили — пружинный возврат
func _on_button_up() -> void:
	_held = false
	_animate_scale(rest_scale(), true)


func _on_pressed() -> void:
	Sfx.play(sound)
	if haptic and Settings.vibration and Settings.can_vibrate():
		Input.vibrate_handheld(UiTokens.HAPTIC_PRESS_MS)
