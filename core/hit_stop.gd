class_name HitStop
extends RefCounted

## Короткая «микро-пауза» в момент топота по врагу: герой и враги замирают
## на пару физических кадров, чтобы удар чувствовался весомее.
##
## Engine.time_scale не трогаем: его использует GameState.game_speed, таймер
## уровня и тесты. Пауза считается по номерам физических кадров, поэтому
## не зависит от замедления и не «переезжает» в следующий уровень.
## «Меньше анимаций» (UiMotion.reduced) — паузы нет совсем.

# Физический кадр, до которого (не включая) все замерли
static var _until_frame: int = 0


## Запустить паузу на duration секунд (по умолчанию — UiTokens.HITSTOP_TIME)
static func start(duration: float = UiTokens.HITSTOP_TIME) -> void:
	if UiMotion.reduced():
		return
	var frames: int = maxi(1, roundi(duration * Engine.physics_ticks_per_second))
	_until_frame = maxi(_until_frame, Engine.get_physics_frames() + frames)


## Идёт ли пауза прямо сейчас
static func active() -> bool:
	return Engine.get_physics_frames() < _until_frame


## Сбросить паузу (новый уровень, тесты)
static func reset() -> void:
	_until_frame = 0
