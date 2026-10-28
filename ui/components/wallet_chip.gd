class_name WalletChip
extends CounterChip

## Кошелёк в шапке экрана: CounterChip с золотой монетой. Следит за
## Progress.wallet_changed: число прокручивается к новому, на прибавке — звук жетона.

## Следить за кошельком игрока (false — число ставят вручную через set_count)
@export var follow_wallet: bool = true


func _init() -> void:
	super()
	icon_name = &"coins"
	icon_color = UiTokens.GOLD_DARK
	rise_sound = UiTokens.SOUND_COIN


func _ready() -> void:
	super()
	if follow_wallet:
		set_count(Progress.wallet_tokens, false)
		Progress.wallet_changed.connect(set_count.bind(true))
