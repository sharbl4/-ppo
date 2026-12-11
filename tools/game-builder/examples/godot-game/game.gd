# SPDX-License-Identifier: MIT
extends Node2D

var score := 0
var target := Vector2(205, 375)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if event.position.distance_to(target) <= 48:
			score += 1
			target = Vector2(55 + (score * 197 + 89) % 322, 135 + (score * 113 + 89) % 560)
			queue_redraw()

func _draw() -> void:
	draw_string(ThemeDB.fallback_font, Vector2(80, 80), "Попадания: %d" % score,
		HORIZONTAL_ALIGNMENT_CENTER, 272, 30, Color("#e9f4ff"))
	draw_circle(target, 48, Color("#63e0c1"), true, -1.0, true)
