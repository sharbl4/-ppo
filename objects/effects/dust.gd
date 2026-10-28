extends CPUParticles2D

## Облачко пыли из-под ног: один раз пыхнуло и удалилось.
## Кладётся в уровень, а не в героя, чтобы осталось на месте.


func _ready() -> void:
	emitting = true
	finished.connect(queue_free)
