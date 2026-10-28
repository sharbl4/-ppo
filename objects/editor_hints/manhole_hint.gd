@tool
extends EditorHint

## Люк: настоящая дыра (width_tiles) и полоска цикла над ней.
## Зелёный — Степаныч высунут (люк закрыт), оранжевый — трясётся, красный — яма.
## Белая засечка — с какого места цикла люк начинает (phase_offset).

## Длина полоски цикла, пикселей
@export var bar_length: float = 48.0


## Рисует в редакторе дыру люка и его цикл
func draw_hint() -> void:
	var width: float = parent_value("width_tiles", 1) * 16.0
	draw_rect(Rect2(0, 0, width, 16), Color(color, 0.25), true)
	draw_rect(Rect2(0, 0, width, 16), color, false, 1.0)

	var up: float = parent_value("up_time", 0.0)
	var down: float = parent_value("down_time", 0.0)
	var warn: float = minf(parent_value("warn_time", 0.0), up)
	var phase: float = parent_value("phase_offset", 0.0)
	var total: float = up + down
	if total <= 0.0:
		return
	var x: float = width / 2.0 - bar_length / 2.0
	var y: float = -16.0
	var px_per_second: float = bar_length / total
	draw_rect(Rect2(x, y, (up - warn) * px_per_second, 3), Color(0.3, 0.9, 0.3))
	draw_rect(Rect2(x + (up - warn) * px_per_second, y, warn * px_per_second, 3), Color(1.0, 0.6, 0.1))
	draw_rect(Rect2(x + up * px_per_second, y, down * px_per_second, 3), Color(0.95, 0.25, 0.2))
	var start: float = x + fmod(phase, total) * px_per_second
	draw_line(Vector2(start, y - 2), Vector2(start, y + 5), Color.WHITE, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(x, y - 3), "%.1f / %.1f с" % [up, down],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
