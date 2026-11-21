extends RefCounted

## Уличные предметы с общими цветами и читаемым краем для прыжка.
const SNOW: Color = Color("ebf0f1")
const ICE: Color = Color("adc4d0")
const SHADOW: Color = Color("8098a8")
const INK: Color = Color("2d3b43")


## Верх сугроба используется и для отрисовки, и для коллизии.
static func snow_top(bounds: Rect2) -> PackedVector2Array:
	var x: float = bounds.position.x
	var w: float = bounds.size.x
	var floor_y: float = bounds.end.y
	var h: float = bounds.size.y
	return PackedVector2Array([
		Vector2(x, floor_y), Vector2(x + w * 0.19, floor_y - h * 0.55),
		Vector2(x + w * 0.42, floor_y - h), Vector2(x + w * 0.59, floor_y - h),
		Vector2(x + w * 0.82, floor_y - h * 0.57), Vector2(bounds.end.x, floor_y),
	])


## Слежавшийся снег с мягким склоном и настом на гребне.
static func snowbank(target: CanvasItem, bounds: Rect2) -> void:
	var profile: PackedVector2Array = snow_top(bounds)
	target.draw_colored_polygon(profile, ICE)
	var crust: PackedVector2Array = profile.duplicate()
	for index: int in range(profile.size() - 2, 0, -1):
		crust.append(profile[index].lerp(Vector2(profile[index].x, bounds.end.y), 0.42))
	target.draw_colored_polygon(crust, SNOW)
	for index: int in [1, 2, 3]:
		var speck: Vector2 = profile[index].lerp(Vector2(profile[index].x, bounds.end.y), 0.71).round()
		target.draw_rect(Rect2(speck, Vector2(3 + index * 2, 1)), SHADOW)


## Контейнеры стоят на площадке для вывоза мусора.
static func dumpsters(target: CanvasItem, bounds: Rect2, ground: float, count: int = 1) -> void:
	var height: float = minf(36.0, ground - bounds.position.y)
	var base: float = bounds.position.y + height
	if ground > base:
		target.draw_rect(Rect2(bounds.position.x, base, bounds.size.x, ground - base), SHADOW)
		target.draw_rect(Rect2(bounds.position.x, base, bounds.size.x, 3), ICE)
	var width: float = bounds.size.x / count
	for index: int in count:
		var x: float = bounds.position.x + index * width
		var y: float = bounds.position.y
		var tint: Color = Color("527b72") if index % 2 == 0 else Color("4e7082")
		target.draw_colored_polygon(PackedVector2Array([Vector2(x+1,y+4),
			Vector2(x+width-1,y+4), Vector2(x+width-6,base-5), Vector2(x+6,base-5)]), tint)
		target.draw_rect(Rect2(x+2,y+5,width-4,3), tint.darkened(0.38))
		target.draw_rect(Rect2(x,y,width,5), tint.darkened(0.19))
		target.draw_rect(Rect2(x+2,y,width-6,2), SNOW)
		for rib: int in range(9, int(width)-6, 9):
			target.draw_rect(Rect2(x+rib,y+9,2,height-16), tint.lightened(0.14))
		target.draw_rect(Rect2(x+width*0.5-6,y+9,12,7), Color("d5ddd6"))
		target.draw_rect(Rect2(x+width*0.5-4,y+11,8,2), tint)
		for wheel: float in [x+9, x+width-9]:
			target.draw_circle(Vector2(wheel,base-4), 4, INK)


## Лавка со спинкой позади игровой поверхности.
static func bench(target: CanvasItem, seat: Rect2, base: float) -> void:
	var x: float = seat.position.x
	var y: float = seat.position.y
	var w: float = seat.size.x
	for support: float in [x+7, x+w-7]:
		target.draw_line(Vector2(support,y-12), Vector2(support,base), INK, 3)
	target.draw_rect(Rect2(x+2,y-13,w-4,6), Color("8d7968"))
	target.draw_rect(Rect2(x,y,w,6), Color("73645b"))
	target.draw_rect(Rect2(x+2,y,w-4,2), SNOW)


## Стоящий фургон с плоской крышей, подножкой и колёсами.
static func van(target: CanvasItem, bounds: Rect2, ground: float, tint: Color) -> void:
	var x: float = bounds.position.x
	var y: float = bounds.position.y
	var w: float = bounds.size.x
	var h: float = ground - y
	var cab: float = x + w * 0.72
	var skirt: float = ground - 7
	target.draw_colored_polygon(PackedVector2Array([Vector2(x,y), Vector2(x+w-2,y),
		Vector2(x+w,y+5), Vector2(x+w,skirt), Vector2(x,skirt)]), tint)
	target.draw_rect(Rect2(x+3,y+4,cab-x-7,h-14), tint.lightened(0.10))
	target.draw_rect(Rect2(x+3,y,w-7,3), SNOW)
	target.draw_colored_polygon(PackedVector2Array([Vector2(cab,y+7), Vector2(x+w-7,y+7),
		Vector2(x+w-5,y+h*0.43), Vector2(cab,y+h*0.43)]), Color("476676"))
	target.draw_rect(Rect2(x,skirt-4,w,5), tint.darkened(0.32))
	target.draw_rect(Rect2(x+2,skirt-10,4,6), Color("a35f59"))
	target.draw_rect(Rect2(x+w-6,skirt-10,5,5), Color("eddda8"))
	target.draw_rect(Rect2(cab+2,y+h*0.48,6,2), INK)
	for wheel: float in [x+w*0.20, x+w*0.80]:
		target.draw_circle(Vector2(wheel,ground-7), 7, INK)
		target.draw_circle(Vector2(wheel,ground-7), 3, SHADOW)


## Стопка шин у ворот мастерской.
static func tires(target: CanvasItem, bounds: Rect2) -> void:
	var y: float = bounds.position.y
	var w: float = bounds.size.x
	var x: float = bounds.position.x
	for row: int in range(0, int(bounds.size.y), 10):
		var h: float = minf(10.0, bounds.end.y - y - row)
		target.draw_rect(Rect2(x+2,y+row,w-4,h), INK)
		target.draw_rect(Rect2(x+6,y+row+1,w-12,2), Color("64717a"))
		for tread: int in range(9, int(w)-8, 12):
			target.draw_line(Vector2(x+tread,y+row+4), Vector2(x+tread+4,y+row+h-2), SHADOW.darkened(0.38))
	target.draw_rect(Rect2(x+5,y,w-10,2), SNOW)
