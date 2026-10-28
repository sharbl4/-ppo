class_name UiMotion
extends RefCounted

## Движение интерфейса: все анимации компонентов и экранов идут через эти функции,
## поэтому кривые и длительности везде одинаковые (UiTokens), а «Меньше анимаций»
## (Settings.reduce_motion) выключает движение в одном месте.
##
## Правила:
## - анимация прерываемая: новая убивает прежнюю того же узла (передай её в restart),
##   конечное значение ставится всегда — состояние не ломается от быстрых тапов;
## - ввод не блокируется: твины не трогают mouse_filter и фокус;
## - «Меньше анимаций»: движение (сдвиг, масштаб, пружина) — сразу к концу,
##   проявление (прозрачность) остаётся, но быстрое.


## Включено ли «Меньше анимаций»
static func reduced() -> bool:
	return Settings.reduce_motion


## Новый твин для узла вместо прежнего (прежний останавливается там, где был).
## Твин живёт, пока жив узел, и идёт на паузе, если идёт узел
static func restart(node: Node, previous: Tween) -> Tween:
	if previous != null and previous.is_valid():
		previous.kill()
	return node.create_tween()


## Длительность с учётом «Меньше анимаций»: движение — 0 (сразу к концу)
static func motion_time(duration: float) -> float:
	return 0.0 if reduced() else duration


## Длительность проявления: при «Меньше анимаций» — быстрая
static func fade_time(duration: float) -> float:
	return minf(duration, UiTokens.DURATION_FAST) if reduced() else duration


## Плавно поменять свойство: появление (ease out), уход (ease in) или смена (in-out)
static func ease_property(tween: Tween, node: Object, property: NodePath, value: Variant,
		duration: float, ease_type: Tween.EaseType) -> PropertyTweener:
	return tween.tween_property(node, property, value, duration).set_trans(UiTokens.TRANS).set_ease(ease_type)


## Пружина: свойство приходит к value с небольшим перелётом и успокаивается.
## При «Меньше анимаций» — сразу value
static func spring_property(tween: Tween, node: Object, property: NodePath, value: Variant) -> void:
	if reduced():
		tween.tween_property(node, property, value, 0.0)
		return
	var from: Variant = node.get_indexed(property)
	tween.tween_method(_spring_step.bind(node, property, from, value), 0.0, UiTokens.SPRING_DURATION,
			UiTokens.SPRING_DURATION)
	# Последний кадр — точно в цель (пружина к концу почти успокоилась)
	tween.tween_callback(node.set_indexed.bind(property, value))


## Затухающее колебание от 0 к 1 за время t (секунд): 1 − e^(−ζωt)·(cos ω′t + ζω/ω′·sin ω′t)
static func spring_curve(t: float) -> float:
	var omega: float = TAU * UiTokens.SPRING_FREQUENCY
	var zeta: float = UiTokens.SPRING_DAMPING
	var omega_d: float = omega * sqrt(1.0 - zeta * zeta)
	var decay: float = exp(-zeta * omega * t)
	return 1.0 - decay * (cos(omega_d * t) + zeta * omega / omega_d * sin(omega_d * t))


## Точка поворота и масштаба — в центре (для Control, который пружинит на месте)
static func center_pivot(control: Control) -> void:
	control.pivot_offset = control.size / 2.0


static func _spring_step(t: float, node: Object, property: NodePath, from: Variant, to: Variant) -> void:
	node.set_indexed(property, lerp(from, to, spring_curve(t)))
