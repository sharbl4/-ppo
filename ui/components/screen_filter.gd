extends CanvasLayer

## Яркость и контраст: прямоугольник на весь экран с шейдером поверх всех слоёв.
## Создаёт GameState, значения — из настроек. При 1.0 и 1.0 слой выключен
## и ничего не стоит.

@onready var rect: ColorRect = $Rect


## Яркость и контраст картинки (1.0 — как есть). При 1.0 и 1.0 слой выключен
func set_levels(brightness: float, contrast: float) -> void:
	var material: ShaderMaterial = rect.material
	material.set_shader_parameter("brightness", brightness)
	material.set_shader_parameter("contrast", contrast)
	visible = not (is_equal_approx(brightness, 1.0) and is_equal_approx(contrast, 1.0))
