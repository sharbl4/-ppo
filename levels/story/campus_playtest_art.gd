extends Node2D

var door_x: float


func _draw() -> void:
	draw_rect(Rect2(-900, -999, 2200, 1550), Color("b9b6a8"))
	draw_rect(Rect2(-900, -22, 2200, 150), Color("d6cfc0"))
	draw_rect(Rect2(-900, 109, 2200, 19), Color("b1a99d"))
	draw_rect(Rect2(-900, 128, 2200, 380), Color("797c78"))
	for x: int in range(-50, 500, 105):
		draw_rect(Rect2(x, -32, 39, 3), Color("f3f1df"))
	for x: int in [36, 82, 128]:
		draw_rect(Rect2(x, 58, 27, 43), Color("e8e6da"))
		draw_rect(Rect2(x + 2, 60, 23, 39), Color("96aeba"))
		draw_rect(Rect2(x + 13, 60, 1, 39), Color("e8e6da"))
		draw_rect(Rect2(x + 2, 79, 23, 1), Color("e8e6da"))
	for x: int in [171, 243, 285]:
		draw_rect(Rect2(x, 47, 5, 81), Color("b4ab9c"))
	draw_rect(Rect2(door_x - 12, 78, 24, 50), Color("484442"))
	draw_rect(Rect2(door_x - 9, 81, 18, 47), Color("8f715f"))
	draw_rect(Rect2(door_x + 3, 105, 4, 2), Color("e6ba6c"))
	draw_rect(Rect2(door_x - 15, 69, 30, 6), Color("476a72"))
