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
	# В редакторе @tool-узлы рисуются без запущенного автозагрузчика настроек.
	if Engine.is_editor_hint():
		return true
	return is_instance_valid(Settings) and Settings.get(&"reduce_motion") == true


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
## delay — через сколько секунд начать (лесенка). При «Меньше анимаций» — сразу value.
## Годится и для параллельного твина: последний шаг ставит value точно
static func spring_property(tween: Tween, node: Object, property: NodePath, value: Variant,
		delay: float = 0.0) -> void:
	if reduced():
		tween.tween_property(node, property, value, 0.0).set_delay(delay)
		return
	var from: Variant = node.get_indexed(property)
	tween.tween_method(_spring_step.bind(node, property, from, value), 0.0, UiTokens.SPRING_DURATION,
			UiTokens.SPRING_DURATION).set_delay(delay)


## Появление элемента экрана: через delay проявляется и пружинит из APPEAR_SCALE в 1.
## «Меньше анимаций» — только быстрое проявление. Твин — параллельный
static func pop_in(tween: Tween, control: Control, delay: float) -> void:
	center_pivot(control)
	control.modulate.a = 0.0
	ease_property(tween, control, ^"modulate:a", 1.0, fade_time(UiTokens.DURATION_SMOOTH),
			UiTokens.EASE_APPEAR).set_delay(delay)
	if reduced():
		control.scale = Vector2.ONE
		return
	control.scale = Vector2.ONE * UiTokens.APPEAR_SCALE
	spring_property(tween, control, ^"scale", Vector2.ONE, delay)


## Появление по очереди (лесенка): видимые элементы items — pop_in с шагом step секунд.
## Твин — параллельный
static func pop_in_each(tween: Tween, items: Array, step: float) -> void:
	var delay: float = 0.0
	for item: Variant in items:
		var control: Control = item as Control
		if control != null and control.visible:
			pop_in(tween, control, delay)
			delay += step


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
	# Последний шаг — точно в цель (пружина к концу почти успокоилась)
	node.set_indexed(property, to if t >= UiTokens.SPRING_DURATION else lerp(from, to, spring_curve(t)))
