class_name WalletChip
extends PanelContainer

## Кошелёк в шапке экрана: белая пилюля, золотая монета и число жетонов. Следит за
## Progress.wallet_changed: число «прокручивается» к новому (DURATION_TRANSITION), пилюля
## подпрыгивает пружиной, на прибавке — звук жетона. «Меньше анимаций» — число сразу.

## Следить за кошельком игрока (false — число ставят вручную через set_count)
@export var follow_wallet: bool = true

## Число на экране сейчас (во время прокрутки — промежуточное)
var shown: int = 0
## К какому числу идём
var target: int = 0

var _label: Label
var _count_tween: Tween
var _bump_tween: Tween


func _init() -> void:
	theme_type_variation = &"PanelChip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	add_child(row)
	var coin: TextureRect = TextureRect.new()
	coin.texture = load(UiTokens.ICON_DIR + "coins.svg")
	coin.custom_minimum_size = Vector2.ONE * UiTokens.ICON_SIZE
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Золото на белом — тёмное: светлое не видно
	coin.modulate = UiTokens.GOLD_DARK
	row.add_child(coin)
	_label = Label.new()
	_label.name = "Count"
	_label.theme_type_variation = &"LabelBold"
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_label)
	_show(0)


func _ready() -> void:
	resized.connect(UiMotion.center_pivot.bind(self))
	if follow_wallet:
		set_count(Progress.wallet_tokens, false)
		Progress.wallet_changed.connect(set_count.bind(true))


## Поставить число. animate — прокрутить от текущего (и подпрыгнуть)
func set_count(count: int, animate: bool) -> void:
	if count == target and not animate:
		_show(count)
		return
	var rising: bool = count > target
	target = count
	if _count_tween != null:
		_count_tween.kill()
	if not animate or UiMotion.reduced():
		_show(count)
		return
	if rising:
		Sfx.play(UiTokens.SOUND_COIN)
	_count_tween = UiMotion.restart(self, _count_tween)
	var roll: MethodTweener = _count_tween.tween_method(_show_rounded, float(shown), float(count),
			UiTokens.DURATION_TRANSITION)
	roll.set_trans(UiTokens.TRANS).set_ease(UiTokens.EASE_APPEAR)
	_bump_tween = UiMotion.restart(self, _bump_tween)
	scale = Vector2.ONE * UiTokens.HOVER_SCALE
	UiMotion.spring_property(_bump_tween, self, ^"scale", Vector2.ONE)


## Текст числа на экране
func get_text() -> String:
	return _label.text


func _show(count: int) -> void:
	shown = count
	_label.text = str(count)


func _show_rounded(count: float) -> void:
	_show(roundi(count))
