extends "res://levels/story/neftyaniki_campus_art.gd"

const FACADES = preload("res://levels/story/neftyaniki_facades.gd")
const HAZARDS = preload("res://levels/story/neftyaniki_hazards.gd")
const ROUTE = preload("res://levels/story/neftyaniki_route.gd")
const KHIMIK: Texture2D = preload("res://assets/sprites/neftyaniki/khimik.svg")
const SIBADI: Texture2D = preload("res://assets/sprites/neftyaniki/sibadi.svg")
const MEDACADEMY: Texture2D = preload("res://assets/sprites/neftyaniki/medacademy.svg")
const FOOD_HALL: Texture2D = preload("res://assets/sprites/neftyaniki/mira7a.svg")
const DUSK: Color = Color("385162")
const BRONZE: Color = Color("9e754a")
const ORANGE: Color = Color("c58456")
const VIOLET: Color = Color("713a80")
const CHARCOAL: Color = Color("2c3c48")
const PASSENGER_PALETTES: Array[Array] = [
	[Color("5c6978"), Color("3c464e"), Color("8da7a0")],
	[Color("825650"), Color("565464"), Color("ba9266")],
	[Color("506b61"), Color("394950"), Color("98a099")],
	[Color("77624b"), Color("756d62"), Color("874e50")],
	[Color("585978"), Color("3b3d49"), Color("827a9b")],
	[Color("3f6370"), Color("424f60"), Color("ae8c72")],
	[Color("746757"), Color("856256"), Color("6b8381")],
]
const CHECKPOINT_DUSK: Color = Color("536a85")
const GATE_COLORS: Array[Color] = [Color("e78e83"), Color("f3c784"), Color("9edac4")]
const MIRA_ASPHALT := Color("596a74")
const MIRA_JOIN_ASPHALT := Color("55646e")
const GATE_SIGN: String = "ОМСКИЙ НЕФТЕПЕРЕРАБАТЫЮЩИЙ ЗАВОД"
const BUS_CROWD_PATH := "res://assets/sprites/performance/bus-crowd.png"

enum StreetLayer { BASE, AMBIENCE, SNOWBALL }
var street_layer := StreetLayer.BASE
var visual_time := 0.0
var _background_only: bool = false
var baking_bus_crowd := false
static var _bus_crowd: Texture2D
var _background_viewport: SubViewport
var _background_painter: Node2D
var _background_bounds: Rect2i
var _background_stage: int = -1
var _background_scale: int = 1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not _background_only and bus73_bake.is_empty():
		if _is_live_overlay():
			Settings.graphics_changed.connect(queue_redraw)
		else:
			get_viewport().size_changed.connect(refresh_background)
			Settings.graphics_changed.connect(refresh_background.bind(true))


func _is_live_overlay() -> bool:
	return street_layer != StreetLayer.BASE


func refresh_background(force: bool = false) -> void:
	var stage: int = chapter.place
	var cabin_ready: bool = chapter.scene_file_path == "res://levels/story/chapter_02.tscn" \
		and stage == chapter.Place.BUS and _bus73_asset("shell") != null
	if cabin_ready or _prepared_background() != null or not _uses_static_background(stage) or DisplayServer.get_name() == "headless":
		if _background_viewport != null:
			_background_viewport.queue_free()
			_background_viewport = null
			_background_painter = null
		_background_stage = -1
		queue_redraw()
		return

	var camera: Camera2D = chapter.camera
	var origin := Vector2i(camera.limit_left - 2, camera.limit_top - 2)
	var far_edge := Vector2i(camera.limit_right + 2, camera.limit_bottom + 2)
	var bounds := Rect2i(origin, far_edge - origin)
	# Keep sign text sharp at the default 2x window scale without allocating ultra-wide render targets at 2x.
	var raster_scale: int = 2 if maxi(bounds.size.x, bounds.size.y) <= 2048 else 1
	if AuroraPerformance.world_profile == "720":
		raster_scale = 1
	if not force and _background_stage == stage and _background_bounds == bounds and _background_scale == raster_scale:
		queue_redraw()
		return
	_background_stage = stage
	_background_bounds = bounds
	_background_scale = raster_scale
	if _background_viewport == null:
		_background_viewport = SubViewport.new()
		_background_viewport.disable_3d = true
		_background_viewport.gui_disable_input = true
		_background_viewport.world_2d = World2D.new()
		_background_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_background_viewport)
		_background_painter = get_script().new()
		_background_painter.chapter = chapter
		_background_painter._background_only = true
		_background_viewport.add_child(_background_painter)
	_background_viewport.size = bounds.size * raster_scale
	_background_painter.scale = Vector2.ONE * raster_scale
	_background_painter.position = -Vector2(bounds.position) * raster_scale
	_background_painter.queue_redraw()
	_background_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func _uses_static_background(stage: int) -> bool:
	return (_still_streets() or stage in [chapter.Place.BUS, chapter.Place.TERMINAL,
		chapter.Place.CAMPUS, chapter.Place.COURT] or _is_omgtu_interior(stage))


func _still_streets() -> bool:
	return not Settings.background_animations and Settings.decorative_effects == 0


func needs_live_redraw() -> bool:
	var stage: int = chapter.place
	if _is_omgtu_interior(stage):
		return false
	return (not _still_streets() or stage in [chapter.Place.REFINERY, chapter.Place.BUS,
		chapter.Place.COURT, chapter.Place.MIRA] or not chapter.shot.is_empty())


func _is_omgtu_interior(stage: int) -> bool:
	return stage == chapter.Place.LOBBY or stage >= chapter.Place.FLOOR2


func has_cached_background(stage: int) -> bool:
	return _background_viewport != null and _background_stage == stage


func _draw_cached_background(stage: int) -> bool:
	if not has_cached_background(stage):
		return false
	draw_texture_rect(_background_viewport.get_texture(), Rect2(_background_bounds), false)
	return true


func _draw() -> void:
	if bus73_bake == "shell":
		_paz_shell()
		return
	if baking_bus_crowd:
		draw_set_transform(Vector2(0, -224))
		_seated_passengers(0, 1.6, 0)
		draw_set_transform(Vector2(0, -144))
		_standing_passengers(0, 1.6, 0)
		draw_set_transform(Vector2.ZERO)
		return
	var stage: int = chapter.place
	var width: int = chapter.WIDTHS[stage]
	var indoors: bool = _is_omgtu_interior(stage)
	if street_layer == StreetLayer.AMBIENCE:
		if Settings.background_animations and Settings.decorative_effects > 0 and stage != chapter.Place.BUS and not indoors:
			var time: float = ambient_time(visual_time)
			_sky_flock(width, time, stage, chapter.camera.get_screen_center_position().x)
			_snow_haze(width, time)
		return
	if street_layer == StreetLayer.SNOWBALL:
		if not chapter.shot.is_empty():
			var snowball: Vector2 = chapter.snowball_position()
			draw_circle(snowball, 5, SHADE)
			draw_circle(snowball - Vector2(0, 1), 4, PALE)
		return
	if _background_only:
		_draw_static_background(stage, width)
		return
	var sky_time: float = ambient_time(chapter.clock)
	var cabin := _bus73_asset("shell") if stage == chapter.Place.BUS and not baking_background else null
	if cabin != null:
		_draw_background_texture(cabin, -30)
	var prepared := cabin != null or _draw_prepared_background()
	if prepared or _uses_static_background(stage):
		if not prepared and not _draw_cached_background(stage):
			_draw_static_background(stage, width)
		if Settings.background_animations and not indoors and stage != chapter.Place.BUS:
			_winter_clouds(width, sky_time, 3.0)
		match stage:
			chapter.Place.BUS: _saloon()
			chapter.Place.TERMINAL:
				if not _still_streets(): _terminal_motion(width)
				_terminal_patrol()
			chapter.Place.CAMPUS:
				if not _still_streets(): _campus_motion(width)
			chapter.Place.COURT: _campus_court_motion()
		if _still_streets():
			match stage:
				chapter.Place.REFINERY: _refinery_bird()
				chapter.Place.MIRA: _ice_awning()
	else:
		_draw_street_scene(stage, width, sky_time)


func _draw_street_scene(stage: int, width: int, sky_time: float) -> void:
	_street(width, sky_time)
	match stage:
		chapter.Place.REFINERY: _refinery_stop()
		chapter.Place.NEFTE: _nefte()
		chapter.Place.APRIL: _april()
		chapter.Place.KHIMIK: _khimik()
		chapter.Place.KOROLEV: _korolev()
		chapter.Place.ZAOZERNAYA: _zaozernaya()
		chapter.Place.CROSSING: _crossing()
		chapter.Place.TELECENTER: _telecenter()
		chapter.Place.MIRA: _mira()
		chapter.Place.MIRA_GLIDE: _mira_glide()
		chapter.Place.MIRA_FLIGHT: _mira_flight()
		chapter.Place.SIBADI: _sibadi()
		chapter.Place.FOOD: _food()
		chapter.Place.MED: _medical()


func _draw_static_background(stage: int, width: int) -> void:
	match stage:
		chapter.Place.BUS: _paz_shell()
		chapter.Place.COURT: _campus_court()
		chapter.Place.CAMPUS, chapter.Place.TERMINAL:
			_street(width)
			if stage == chapter.Place.CAMPUS:
				_campus()
				if _still_streets(): _campus_motion(width)
			else:
				_terminal()
				if _still_streets(): _terminal_motion(width)
		_:
			if not _is_omgtu_interior(stage):
				_draw_street_scene(stage, width, 0.0)
				return
			var floor_no: int = 1 if stage == chapter.Place.LOBBY else stage - chapter.Place.FLOOR2 + 2
			_main_interior(width, floor_no)


func _street(w: int, sky_time: float = 0.0) -> void:
	var facade_side: bool = _on_facade_side()
	backdrop(Color("9cb4c5"))
	_winter_clouds(w, sky_time)
	band(138, 238, Color("b6c8d2"))
	band(235, 256, SNOW)
	if facade_side:
		band(248, 278, Color("b7c4c8"))
		band(264, 266, Color("cbd4d2"))
		for x: int in range(0, w, 25):
			box(x, 249, 1, 15, Color("9faeb2"))
			box(x + 13, 266, 1, 12, Color("9faeb2"))
	else:
		band(FAR_ROAD_CURB, 277, FAR_ROAD_ASPHALT)
		for x: int in range(0, w, 38):
			box(x + 2, 257, 17, 2, ICE)
	band(277, 296, Color("c1ccd0"))
	band(295, chapter.camera.limit_bottom + 2, Color("617380"))
	for x: int in range(0, w, 28):
		box(x, 296, 28 if facade_side else 20, 2, Color("dbe5e8"))
		box(x + 3, 284 + x % 8, 8, 1, SHADE)
		box(x + 9, 324 + x % 17, 11, 1, SHADE.darkened(0.12))
	if facade_side:
		for x: int in range(2, w, 41):
			box(x, 327, 19, 1, ICE)


func _on_facade_side() -> bool:
	return chapter.place in [chapter.Place.KHIMIK, chapter.Place.SIBADI, chapter.Place.FOOD,
		chapter.Place.MED, chapter.Place.TERMINAL, chapter.Place.CAMPUS]


func _building(asset: Texture2D, x: float, base: float, title: String, sign_x: float, sign_y: float,
		sign_width: float, sign_height: float, points: int, color: Color = SNOW) -> void:
	sprite(asset, x, base)
	sign_text(title, Rect2(x + sign_x, base - asset.get_height() + sign_y, sign_width, sign_height), points, color)


func _kristall(x: float, base: float) -> void:
	_building(FACADES.KRISTALL, x, base, "К Р И С Т А Л Л", 169, 12, 220, 17, 16, Color("793781"))
	sign_text("БИЛЬЯРД  •  БОУЛИНГ  •  КИНОТЕАТР", Rect2(x + 145, base - FACADES.KRISTALL.get_height() + 55, 202, 17), 9, GOLD)


func _bus_window(pane: Rect2, scroll: float, kristall: float, refinery: float, university: float) -> void:
	var x: float = pane.position.x
	var y: float = pane.position.y
	var w: float = pane.size.x
	var h: float = pane.size.y
	_bus73_window(x, y, scroll + x, 0.65)
	if _bus73_mode == "off":
		return
	if university > 0.0:
		_window_facade(FACADES.MAIN, pane, 113 - fposmod(scroll, 340.0), 0.67, university)
	if kristall > 0.0:
		_window_facade(FACADES.KRISTALL, pane, 174.0 - (chapter.ride_age - 1.0) * 84.0, 0.66, kristall)
	if refinery > 0.0:
		var approach: float = chapter.bus_approach_offset
		box(x, y, w, h, Color(0.65, 0.74, 0.78, refinery))
		box(x, y + h * 0.70, w, h * 0.30, Color(0.82, 0.87, 0.89, refinery))
		_window_facade(FACADES.ONPZ, pane, 32 + approach, 1.15, refinery)
		_window_facade(FACADES.REFINERY_GATE, pane.grow_individual(0, -16, 0, 0), 183 + approach, 0.87, refinery)
		var center: float = 347 + approach
		if center - 24 >= x and center + 24 <= pane.end.x:
			sign_text("ОМСКИЙ НПЗ", Rect2(center - 24, y + 44, 48, 9), 6, Color(0.18, 0.37, 0.49, refinery))


func _window_facade(asset: Texture2D, pane: Rect2, start: float, scale_x: float, alpha: float) -> void:
	var left: float = maxf(pane.position.x, start)
	var right: float = minf(pane.end.x, start + asset.get_width() * scale_x)
	if right > left:
		draw_texture_rect_region(asset, Rect2(left, pane.position.y, right - left, pane.size.y),
			Rect2((left - start) / scale_x, 0, (right - left) / scale_x, asset.get_height()),
			Color(1, 1, 1, alpha))


func _saloon() -> void:
	var ride: int = chapter.ride
	var phantom: bool = ride == chapter.Ride.PHANTOM
	var arrived: bool = ride == chapter.Ride.ARRIVED
	var crowd_time: float = ambient_time(chapter.clock)
	var crowd_sway: float = 0.0 if arrived else 1.6
	var brake_lean: float = -2.0 if chapter.bus_braking and not UiMotion.reduced() else 0.0
	var age: float = chapter.ride_age
	var bump: float = roundf(sin(chapter.clock * 37) * chapter.scene_bump * 0.45)
	if phantom:
		bump += roundf(sin(smoothstep(chapter.BUS_BRAKE_AT, chapter.BUS_STOP_AT, age) * PI) * 2.0)
	var glimpse: float = smoothstep(0.56, 0.94, age) * (1.0 - smoothstep(1.65, 2.22, age)) if phantom else 0.0
	var university: float = (1.0 - smoothstep(0.10, 0.72, age)) if phantom else float(ride == chapter.Ride.REQUEST)
	var refinery: float = smoothstep(1.90, 2.75, age) if phantom else float(arrived)
	var frame := _bus73_asset("frame")
	for x: int in [57, 227, 397]:
		var pane: Rect2 = Rect2(x + 4, 143 + bump, 140, 74)
		if frame == null:
			box(x, 139 + bump, 148, 82, INK)
		_bus_window(pane, chapter.bus_window_offset, glimpse, refinery, university)
		if frame != null:
			draw_texture(frame, Vector2(x, 139 + bump))
		else:
			box(x + 58, 141 + bump, 3, 77, GLASS)
			box(x + 4, 144 + bump, 140, 2, Color(0.9, 0.96, 1, 0.22))
			box(x + 123, 149 + bump, 4, 2, Color("6a6f67"))
	if phantom and age > 1.20 and age < 1.95:
		_penguin(469 - (age - 1.20) * 37, 207, 2, chapter.clock, -1)
	if phantom and age < 1.62:
		var phantom_t: float = clampf((age - 0.12) / 1.43, 0.0, 1.0)
		var reflected_x: float = lerpf(300.0, 524.0, smoothstep(0.0, 1.0, phantom_t))
		if reflected_x < 370.0 or reflected_x > 411.0:
			_reflection(reflected_x, 197 + bump + sin(phantom_t * TAU * 3) * 2, phantom_t < 0.035)
	elif not chapter.left_reflection:
		_reflection(300, 197 + bump, ride == chapter.Ride.SEAT or (ride == chapter.Ride.HOLD and age < 1.0))
	for x: int in [120, 205, 300, 392, 472]:
		_paz_seat(x, 8.0 if x == 300 else 0.0)
	if _still_streets() and _bus_crowd == null and ResourceLoader.exists(BUS_CROWD_PATH):
		_bus_crowd = load(BUS_CROWD_PATH)
	var prepared_crowd := _still_streets() and _bus_crowd != null and not arrived and brake_lean == 0.0
	if prepared_crowd:
		draw_texture_rect_region(_bus_crowd, Rect2(0, 224, 500, 80), Rect2(0, 0, 500, 80))
	else:
		_seated_passengers(crowd_time, crowd_sway, brake_lean)
	_paz_door(chapter.bus_door)
	for x: int in [43, 213, 310, 382, 551]:
		_paz_rail(x)
	box(193, 109, 254, 21, INK)
	var display: PackedStringArray = chapter.bus_display().split("|")
	if display.size() == 2:
		sign_text(display[0], Rect2(193, 109, 254, 10), 8, GOLD)
		sign_text(display[1], Rect2(193, 119, 254, 10), 8, GOLD)
	else:
		sign_text(display[0], Rect2(193, 109, 254, 21), 10, GOLD)
	if chapter.bus_braking and ride == chapter.Ride.HOLD:
		box(98, 111, 76, 15, RED)
		sign_text("ТОРМОЖЕНИЕ", Rect2(98, 111, 76, 15), 8, SNOW)
	if not chapter.player.visible:
		_seated_hero(chapter.BUS_SEAT, F, chapter.player.facing,
			age / chapter.STAND_TIME if ride == chapter.Ride.HOLD else 0.0)
	if prepared_crowd:
		draw_texture_rect_region(_bus_crowd, Rect2(0, 224, 500, 80), Rect2(0, 80, 500, 80))
	else:
		_standing_passengers(crowd_time, crowd_sway, brake_lean)
	for i: int in 3:
		var px: float = chapter.RIDER_SHELTERS[i]
		if ride == chapter.Ride.EVADE and i == chapter.hidden_count:
			draw_arc(Vector2(px, 291), 19, PI, TAU, 12, GOLD, 2)
		var passenger: int = (i + chapter.hidden_count) % 3
		_bus_passenger(Vector2(px, 295 + i % 2), [4, 1, 3][passenger],
			sin(crowd_time * 2.0 + i + 1.4) * crowd_sway + brake_lean, false)
	if ride >= chapter.Ride.APPROACH and ride < chapter.Ride.ARRIVED:
		_draw_controller()


func _seated_passengers(time: float, sway: float, lean: float) -> void:
	for i: int in 4:
		var seat: Vector2 = [Vector2(117, 289), Vector2(202, 290), Vector2(385, 287), Vector2(465, 290)][i]
		_bus_passenger(seat, i, sin(time * 2.0 + i) * sway + lean, true)


func _standing_passengers(time: float, sway: float, lean: float) -> void:
	for i: int in 3:
		var feet: Vector2 = [Vector2(65, 300), Vector2(235, 303), Vector2(358, 299)][i]
		var rail: float = [43.0, 213.0, 382.0][i]
		_bus_passenger(feet, i + 4, sin(time * 2.0 + i + 0.7) * sway + lean, false, rail)


func _bus_passenger(at: Vector2, style: int, sway: float, seated: bool, rail: float = 0.0) -> void:
	var clothes: Array = PASSENGER_PALETTES[style]
	var coat: Color = clothes[0]
	var hat: Color = clothes[1]
	var scarf: Color = clothes[2]
	var skin: Color = Color("ce9e85").lerp(Color("a87965"), (style % 4) / 4.0)
	var x: float = at.x + roundf(sway)
	var hip: float = at.y - (23.0 if seated else 20.0)
	var shoulder: float = hip - (20.0 if seated else 23.0) - style % 3 * 2
	var facing: float = -1.0 if seated or style % 2 == 0 else 1.0
	var step: float = -12.0 if seated else 0.0
	for leg: int in [-1, 1]:
		var boot := Vector2(at.x + step + leg * 4, at.y - 2)
		var knee := Vector2(x + step + leg * 3, lerpf(hip, at.y, 0.45))
		var trousers: Color = CHARCOAL if leg == -1 else INK
		line([Vector2(x + leg * 4, hip - 2), knee, boot], trousers, 5)
		box(boot.x - 4 + facing, boot.y, 8, 2, INK.darkened(0.2))
	var half_width: float = 8.0 + style % 3
	polygon([Vector2(x - half_width + 2, shoulder), Vector2(x + half_width - 2, shoulder),
		Vector2(x + half_width, hip), Vector2(x - half_width, hip)], coat)
	box(x - 1, shoulder + 2, 1, hip - shoulder - 4, coat.darkened(0.25))
	box(x - 7, shoulder - 10, 13, 10, skin)
	box(x + facing * 6 - 1, shoulder - 6, 3, 3, skin)
	box(x + facing * 4, shoulder - 6, 1, 1, INK)
	box(x - 7, shoulder - 14, 14, 6, hat)
	if style % 3 == 0:
		box(x - 4, shoulder - 16, 8, 2, hat.lightened(0.18))
	elif style % 3 == 1:
		box(x - 4 + facing * 5, shoulder - 8, 9, 2, hat.darkened(0.2))
	box(x - 7, shoulder - 1, 14, 3, scarf)
	box(x + facing * 4 - 1, shoulder + 1, 3, 6, scarf)
	if rail != 0.0:
		var grip := Vector2(rail, shoulder - 2)
		var side: float = signf(rail - x)
		line([Vector2(x + side * 5, shoulder + 4), Vector2(x + side * 13, shoulder + 9), grip], coat, 5)
		box(grip.x - 3, grip.y - 2, 6, 5, skin.darkened(0.2))
	else:
		var hand := Vector2(x + facing * (11.0 if seated else 8.0), hip - 2)
		line([Vector2(x - facing * 5, shoulder + 4), Vector2(x - facing * 3, hip - 4), hand],
			coat.lightened(0.15), 5)
		box(hand.x - 2, hand.y - 2, 4, 4, skin)
		if style % 2 == 1:
			box(hand.x - 6, hand.y + 2, 12, 8 if seated else 13, scarf.darkened(0.25))


func _draw_controller() -> void:
	var x: float = roundf(chapter.controller_x)
	var facing: float = chapter.controller_facing
	var phase: float = chapter.controller_stride * TAU / 37.0
	var swing: float = sin(phase) * facing if chapter.controller_moving else 0.0
	var bob: float = absf(cos(phase)) if chapter.controller_moving else 0.0
	var y: float = F - 3
	var coat: Color = Color("425264")
	line([Vector2(x + 3, y - 14 - bob), Vector2(x + 3 - swing * 7, y - 1 - maxf(0, -swing) * 4)], GLASS, 5)
	line([Vector2(x - 3, y - 14 - bob), Vector2(x - 3 + swing * 7, y - 1 - maxf(0, swing) * 4)], INK, 5)
	box(x - 8, y - 34 - bob, 16, 20, coat)
	box(x - 6, y - 43 - bob, 12, 9, Color("ce9e85"))
	box(x - 7, y - 47 - bob, 14, 6, INK)
	box(x + facing * 5 - 2, y - 44 - bob, 6, 3, INK)
	box(x + facing * 3, y - 39 - bob, 1, 1, INK)
	line([Vector2(x - 6, y - 30 - bob), Vector2(x - 7 - swing * 4, y - 20 - bob)], coat.darkened(0.12), 4)
	line([Vector2(x + 6, y - 30 - bob), Vector2(x + 7 + swing * 4, y - 20 - bob)], coat.lightened(0.13), 4)
	box(x + facing * 4 - 1, y - 30 - bob, 3, 4, GOLD)


func _reflection(x: float, y: float, sit: bool) -> void:
	_hero_pose(Vector2(x, y), -1, Color(0.67, 0.85, 0.91, 0.53), sit)
	box(x - 7, y - (13 if sit else 16), 1, 6, Color(0.88, 0.77, 0.56, 0.75))
	for i: int in 3:
		box(x - 9, y - (13 if sit else 16) + i * 2, 3, 1, Color(0.95, 0.90, 0.78, 0.70))


func _hero_pose(at: Vector2, facing: float, tint: Color, sit: bool = false) -> void:
	var size_y: float = 24 if sit else 32
	_hero_region(at, facing, size_y, size_y, 32, tint)


func _factory(x: float, base: float) -> void:
	sprite(FACADES.ONPZ, x, base)
	if not Settings.background_animations or Settings.decorative_effects == 0:
		return
	var time: float = ambient_time(chapter.clock)
	var top: float = base - FACADES.ONPZ.get_height()
	draw_stack_smoke(self, Vector2(x + 106, top + 29), time, 1.19)
	draw_stack_smoke(self, Vector2(x + 396, top + 57), time, 1.42)


func _refinery_stop() -> void:
	_factory(0, 246)
	_factory(660, 241)
	_building(FACADES.REFINERY_GATE, 483, 246, GATE_SIGN, 31, 75, 321, 14, 9, Color("316e98"))
	_refinery_spruce(456, 246, 105)
	_refinery_spruce(846, 245, 116)
	sprite(BUS, 220, 275)
	sign_text("73", Rect2(235, 186, 25, 12), 9, GOLD)
	box(572, 208, 164, 68, Color(0.38, 0.56, 0.66, 0.52))
	box(577, 211, 154, 60, Color(0.67, 0.75, 0.79, 0.43))
	box(583, 215, 46, 52, Color(0.53, 0.62, 0.65, 0.57))
	box(694, 229, 24, 37, Color(0.53, 0.62, 0.65, 0.57))
	box(568, 203, 171, 7, DUSK)
	box(567, 202, 172, 3, SNOW)
	box(575, 208, 4, 70, CHARCOAL)
	box(731, 208, 4, 70, CHARCOAL)
	box(641, 221, 45, 17, INK)
	sign_text("1 мин", Rect2(641, 221, 45, 17), 10, GOLD if not Settings.background_animations or int(chapter.bird_age) % 2 == 0 else Color("ead592"))
	_branch_sign("Омский НПЗ", 595, 181)
	_drift(567, F, 49, 10)
	_winter_walker(753, 884, 267, chapter.clock, 0.7, Color("6d7064"))
	box(695, 245, 12, 10, DUSK)
	box(696, 245, 10, 2, SNOW)
	if not _background_only:
		_refinery_bird()


func _refinery_bird() -> void:
	if chapter.bird == chapter.Bird.THIEF:
		var t: float = clampf(chapter.bird_age / 1.10, 0.0, 1.0)
		_magpie(Vector2(449, 176).lerp(Vector2(641, 201), t) - Vector2(0, 55 * sin(t * PI)))
	elif chapter.bird == chapter.Bird.DISTRACTED:
		_magpie(Vector2(641 + minf(chapter.bird_age * 82, 246), 201 - minf(chapter.bird_age * 55, 90)))
		if chapter.stole_coin:
			draw_circle(Vector2(chapter.BIRD_DROP, 277), 7, GOLD)
		else:
			polygon([Vector2(727, 280), Vector2(733, 271), Vector2(740, 280)], PALE)
	if chapter.bird == chapter.Bird.RETURNED:
		_branch_sign("Площадь Лицкевича", 861)


func _refinery_spruce(x: float, base: float, height: float) -> void:
	box(x - 2, base - height + 14, 4, height - 14, Color("475753"))
	for tier: int in 5:
		var y: float = base - height + tier * 17.0
		var reach: float = 10.0 + tier * 6.0
		polygon([Vector2(x, y - 4), Vector2(x - reach, y + 28),
			Vector2(x - reach * 0.35, y + 24), Vector2(x + reach, y + 30)], Color("375257"))
		line([Vector2(x - reach * 0.75, y + 23), Vector2(x, y + 5),
			Vector2(x + reach * 0.63, y + 22)], Color("98b4b9"), 1.5)


func _magpie(at: Vector2) -> void:
	draw_set_transform(at.round())
	polygon([Vector2(-16, 3), Vector2(-6, -2), Vector2(6, -5), Vector2(9, 0), Vector2(3, 7), Vector2(-5, 7)], INK)
	polygon([Vector2(-10, -4), Vector2(4, -1), Vector2(4, 4), Vector2(-2, 2)], SNOW)
	box(6, -6, 5, 5, Color("343e53"))
	box(10, -3, 4, 1, GOLD)
	draw_set_transform(Vector2.ZERO)


func _driveway(left: float, width: float, setback: float = 0.0) -> void:
	var center: float = left + width * 0.5
	_road_join(Vector2(center + setback, 226), Vector2(center, FAR_ROAD_CURB),
		width * 0.18, width * 0.5, FAR_ROAD_ASPHALT)


func _recessed_blocks(left: int, right: int, base: float, seed: int) -> void:
	var x: int = left
	while x + 68 <= right:
		var phase: int = (x + seed) % 5
		var w: int = mini(108 + phase * 10, right - x)
		var house: Texture2D = PANEL_HOUSE if phase % 2 == 0 else BRICK_HOUSE
		_five_storey(house, x, base + (phase % 3) * 3, w, 0.51 + phase * 0.035,
			Color(0.74, 0.85, 0.91, 0.61))
		x += w + 12 + phase * 2


func _residential_entrance(x: float, base: float, width: float) -> void:
	# Short shoveled path, snow shoulders and a bench; all behind the playable sidewalk.
	polygon([Vector2(x, base - 8), Vector2(x + width, base - 8),
		Vector2(x + width + 11, base), Vector2(x - 8, base)], Color("a6b2b4"))
	line([Vector2(x - 8, base), Vector2(x + width + 11, base)], ICE)
	var seat_x: float = x + width - 22
	box(seat_x, base - 15, 26, 4, Color("836d5b"))
	box(seat_x - 1, base - 10, 28, 2, Color("695c52"))
	box(seat_x + 2, base - 8, 2, 5, Color("56626a"))
	box(seat_x + 22, base - 8, 2, 5, Color("56626a"))
	box(x + width + 12, base - 9, 6, 7, Color("687775"))
	box(x + width + 11, base - 10, 8, 2, SNOW)


func _nefte() -> void:
	_factory(40, 212)
	_five_storey(PANEL_HOUSE, 65, 239, 212, 0.95)
	_housing(292, 218, 9, 9, Color("adafa2"))
	_housing(525, 227, 9, 12, Color("b7b5a5"))
	for x: int in [540, 621]:
		box(x, 73, 11, 152, Color("a46c58"))
		box(x - 5, 70, 21, 3, SNOW)
		for y: int in range(80, 175, 15):
			box(x + 3, y, 4, 9, Color("c1bc9f"))
	_five_storey(RENOVATED_PANEL_HOUSE, 881, 244, 272)
	_building(LICKEVICHA, 380, 250, "ЭЛЬДОРАДО", 75, 16, 126, 13, 13, Color("a13d3a"))
	sign_text("НА ЛИЦКЕВИЧА", Rect2(654, 158, 93, 13), 8, GOLD)
	sign_text("ФОТО", Rect2(659, 174, 40, 10), 6)
	sign_text("ПРОДУКТЫ", Rect2(659, 200, 84, 12), 7)
	_wires(1200, 150)
	for x: int in [106, 273, 813, 1033]:
		_tree(x, 248, 57 + x % 24)
	_crosswalk(330)
	_winter_walker(409, 727, 250, chapter.clock, 0.16, Color("806659"))
	_winter_walker(806, 1078, 255, chapter.clock, 0.58, Color("627479"))
	_street_steam(808, 242, chapter.clock, 0.82)
	for i: int in 4:
		_street_car(448 + i * 55, 246, [Color("a4abb0"), Color("536d82"), Color("745e65"), Color("87928a")][i], -1)
	_traffic(1200, 2.0)
	_shelter(242, "Площадь Лицкевича")
	_crow_post(770, 212)
	_crow_post(840, 204)
	_branch_sign("Улица 22 Апреля", 1140)


func _april() -> void:
	var front: Array[Color] = [Color("b9ad9c"), Color("b5b4a6"), Color("b69a88"), Color("a9a99f")]
	var houses: Array[Texture2D] = [BRICK_HOUSE, PANEL_HOUSE, RED_BRICK_HOUSE, RENOVATED_PANEL_HOUSE]
	for i: int in 12:
		var x: float = i * 239.0 - 20.0
		if i in [4, 8]:
			_recessed_blocks(int(x) + 5, int(x) + 228, 232, i * 11)
			_spruce(x + 27, 247, 51)
			_spruce(x + 216, 246, 43)
			_campus_birch(x + 159, 245, 67, -1)
			_residential_entrance(x + 86, 243, 42)
			continue
		if i in [2, 7]:
			_housing(x, 239, 9, 10, front[i % 4])
		else:
			_five_storey(houses[(i + floori(i * 0.25)) % 4], x, 241 + i % 3, 212, 0.93 + (i % 3) * 0.05)
		_tree(x + 21, 251, 46 + (i * 21) % 28)
	box(98, 199, 260, 50, Color("b7b8aa"))
	box(98, 196, 260, 5, SNOW)
	box(101, 209, 254, 5, Color("aa5047"))
	for x: int in range(106, 345, 18):
		box(x, 220, 13, 21, Color("6e8993"))
	sign_text("22 АПРЕЛЯ", Rect2(205, 201, 86, 8), 6, Color("2d515b"))
	_crosswalk(795)
	_crosswalk(1835)
	_wires(2760, 147)
	_shelter(480, "Улица 22 Апреля")
	_shelter(1510, "Улица Энергетиков")
	_fence_street(531, 274, 195)
	_fence_street(1323, 274, 200)
	_winter_walker(510, 737, 254, chapter.clock, 0.42, Color("7b6b67"))
	_winter_walker(945, 1270, 246, chapter.clock, 0.78, Color("6a665a"))
	_winter_walker(1885, 2170, 246, chapter.clock, 0.27, Color("5d7177"))
	_winter_walker(2316, 2618, 248, chapter.clock, 0.53, Color("8b675e"))
	_traffic(2760, 4.6)
	for p: Vector2 in [Vector2(875, 208), Vector2(920, 202), Vector2(2265, 213), Vector2(2310, 206)]:
		_crow_post(p.x, p.y)
	_stepanych_mark(HAZARDS.APRIL_HOLE)


func _khimik() -> void:
	_housing(614, 226, 7, 11, Color("a99787"))
	_khimik_square()
	sprite(KHIMIK, 103, 229)
	for info: Array in [["ОБЛАСТНОЙ", 532, 75], ["МОЛОДЁЖНЫЙ", 551, 83], ["ЦЕНТР", 601, 91]]:
		var area := Rect2(float(info[1]), float(info[2]), 70, 9)
		sign_text(info[0], Rect2(area.position + Vector2.ONE, area.size), 7, Color("555851"))
		sign_text(info[0], area, 7, Color("e1dbca"))
	_khimik_roof()
	_khimik_banner()
	_island(198, 260, 67)
	box(227, 245, 10, 17, Color("97857a"))
	box(225, 244, 14, 3, Color("ae9b8d"))
	polygon([Vector2(226, 244), Vector2(227, 239), Vector2(230, 237), Vector2(230, 234),
		Vector2(227, 232), Vector2(229, 228), Vector2(234, 226), Vector2(236, 230),
		Vector2(235, 236), Vector2(239, 240), Vector2(241, 244)], Color("515b57"))
	_island(619, 253, 82)
	_campus_birch(75, 258, 128, -1)
	_campus_birch(104, 248, 106, 1)
	_campus_birch(54, 258, 119, 1)
	_spruce(41, 250, 83)
	_spruce(89, 254, 63)
	_khimik_forecourt_rail()
	box(734, 186, 92, 54, Color("454e51"))
	box(738, 183, 86, 4, Color("d7dad3"))
	box(779, 211, 39, 24, Color("687e87"))
	box(746, 211, 12, 29, Color("8e5e50"))
	box(779, 222, 39, 1, Color("abb8b6"))
	sign_text("ROSTIC’S", Rect2(739, 190, 61, 11), 8)
	for i: int in 3:
		_street_car(611 + i * 50, 265 - i * 6, [Color("445560"), Color("9c9c98"), Color("647986")][i], -1)
	_mira_line(870, [755])
	_crosswalk(765)
	_winter_walker(175, 435, 245, chapter.clock, 0.28, Color("806b64"))
	_winter_walker(360, 548, 268, chapter.clock, 0.18, Color("526a7c"))
	_branch_sign("Проспект Королёва", 795, 226)


func _khimik_square() -> void:
	var paving := Color("a9aeaa")
	polygon([Vector2(165, 220), Vector2(668, 220), Vector2(741, 279),
		Vector2(96, 279)], paving)
	for x: int in range(102, 731, 25):
		line([Vector2(x, 279), Vector2(410 + (x - 410) * 0.79, 222)], Color("909b98"))
	for y: int in [225, 231, 238, 247, 258, 271]:
		var left: float = lerpf(164, 97, (y - 220.0) / 59.0)
		var right: float = lerpf(668, 741, (y - 220.0) / 59.0)
		box(left, y, right - left, 1, Color("959e99"))
	box(129, 277, 574, 2, Color("c3c9c3"))
	_drift(101, 274, 62, 7)
	_drift(552, 272, 49, 5)


func _khimik_roof() -> void:
	draw_set_transform(Vector2(285, 129), -0.28, Vector2(0.82, 1.08))
	draw_circle(Vector2.ZERO, 11, Color("54758a"))
	draw_circle(Vector2.ZERO, 9, Color("65879a"))
	box(-5, -3, 10, 3, SNOW)
	box(-5, 0, 10, 2, Color("406788"))
	box(-5, 2, 10, 2, Color("ae4e48"))
	draw_set_transform(Vector2.ZERO)
	for x: int in [257, 312]:
		box(x, 124, 1, 15, Color("72776f"))
		box(x + 1, 125, 8, 5, SNOW)
		box(x + 1, 127, 8, 1, Color("406788"))
		box(x + 1, 129, 8, 1, Color("ae4e48"))


func _khimik_banner() -> void:
	var colors: Array[Color] = [Color("997051"), Color("6c8167"), Color("99556d"),
		Color("aa687b"), Color("965065"), Color("b78a53"), Color("8e5977")]
	var widths: Array[int] = [39, 57, 76, 54, 57, 47, 23]
	var titles: Array[String] = ["", "ФЕШ", "ХИМИК", "КВН", "СТУДВЕСНА", "", ""]
	var left: float = 144
	for i: int in widths.size():
		var w: int = widths[i]
		box(left, 214, w, 20, colors[i])
		polygon([Vector2(left, 214), Vector2(left + w * 0.62, 214),
			Vector2(left + w * 0.25, 233), Vector2(left, 233)], colors[i].lightened(0.12))
		if not titles[i].is_empty():
			sign_text(titles[i], Rect2(left + 1, 214, w - 2, 19), 7 if i == 4 else 13)
		box(left, 212, 1, 22, Color("777069"))
		left += w
	for at: Vector2 in [Vector2(151, 217), Vector2(162, 227), Vector2(172, 219), Vector2(462, 222)]:
		draw_circle(at, 3, Color("c5a277"))
		draw_circle(at, 1, Color("a46059"))


func _khimik_forecourt_rail() -> void:
	# Low separate fence panels stand between the sidewalk and the open plaza.
	for x: int in [174, 270, 366, 457, 535]:
		var tint := Color("626d66")
		box(x, 258, 2, 17, tint)
		box(x + 47, 258, 2, 17, tint)
		box(x, 260, 48, 1, tint)
		box(x, 273, 48, 1, tint)
		line([Vector2(x + 2, 261), Vector2(x + 46, 273)], tint)
		line([Vector2(x + 2, 273), Vector2(x + 46, 261)], tint)


func _plaza_pavers(left: int, right: int, base: float) -> void:
	box(left, base - 10, right - left, 18, Color("adb8ba"))
	for i: int in range(left + 5, right, 24):
		line([Vector2(i, base - 8), Vector2(i - 3, base + 7)], Color("9ca8aa"))
	box(left, base - 4, right - left, 1, Color("cbd0cc"))
	box(left, base + 2, right - left, 1, Color("bfcaca"))


func _korolev() -> void:
	_recessed_blocks(1012, 1344, 226, 22)
	for i: int in 7:
		var x: float = 30.0 + i * 331
		if i == 3:
			continue
		if i in [0, 2, 4]:
			_housing(x, 239, 9, 14, Color("baaa91"))
		else:
			_five_storey(RED_BRICK_HOUSE if i == 1 else RENOVATED_PANEL_HOUSE, x, 242, 292)
	for x: int in range(91, 1950, 98):
		if x < 935 or x > 1055:
			_tree(x, 247, 48 + x % 28)
	for x: int in range(1067, 1250, 35):
		_spruce(x, 247, 49 + x % 29)
	_fence_street(1023, 249, 304)
	_wires(2100, 145)
	_shelter(727, "Проспект Королёва")
	_crosswalk(1890)
	_traffic(2100, 3.1)
	_winter_walker(450, 700, 255, chapter.clock, 0.28, Color("6d6571"))
	_winter_walker(1255, 1582, 251, chapter.clock, 0.67, Color("7e6e59"))
	_branch_sign("Заозёрная", 2038)


func _zaozernaya() -> void:
	for i: int in 5:
		var x: int = 16 + i * 239
		if i == 2:
			_five_storey(BRICK_HOUSE, x, 243, 215)
		else:
			_housing(x, 236, 9, 10, [Color("b5ac97"), Color("b6b8a9"), Color("b58f78")][i % 3])
	_recessed_blocks(1206, 1775, 228, 53)
	_five_storey(RENOVATED_PANEL_HOUSE, 1086, 242, 323, 0.90)
	_five_storey(PANEL_HOUSE, 1612, 242, 158, 0.82)
	_residential_entrance(1160, 248, 45)
	_residential_entrance(1294, 248, 48)
	for x: int in [124, 287, 624, 847]:
		_tree(x, 247, 63 + x % 17)
	_campus_birch(1131, 246, 70, 1)
	_campus_birch(1417, 245, 77, -1)
	_spruce(1559, 239, 47)
	_spruce(1665, 244, 48)
	_street_car(1370, 242, Color("7d898b"), -1)
	_winter_walker(1080, 1424, 248, chapter.clock, 0.46, Color("765963"))
	_winter_walker(1583, 1740, 249, chapter.clock, 0.69, Color("546872"))
	_street_steam(1430, 245, chapter.clock)
	_wires(1770, 143)
	_shelter(602, "Улица Заозёрная")
	_driveway(1460, 130, 19)
	_fence_street(1268, 270, 158)
	_crow_post(964, 209)
	_crow_post(1018, 203)
	_traffic(1770, 4.2)
	_branch_sign("К развязке", 1709)


func _crossing() -> void:
	_recessed_blocks(285, 955, 222, 27)
	# The service road runs behind the playable crossing and its drop.
	box(289, 226, 662, 4, Color("a4b3b7"))
	_fence_street(311, 235, 25)
	_fence_street(399, 235, 480)
	for x: int in [409, 545, 724, 853]:
		_light_pole(x, 235, 35)
	_housing(12, 233, 6, 13, Color("ada797"))
	_housing(936, 225, 6, 15, Color("b0aaa0"))
	for x: int in [185, 293, 988, 1128]:
		_tree(x, 251, 54 + x % 24)
	_driveway(318, 94)
	_driveway(867, 155, -26)
	_chasm(HAZARDS.BRIDGE, 287.0)
	var span: Vector2 = HAZARDS.BRIDGE
	_fence_street(span.x - 29, 284, int(span.y - span.x) + 56)
	box(span.x - 30, 290, span.y - span.x + 60, 6, Color("616f73"))
	for x: int in range(int(span.x + 12), int(span.y), 42):
		box(x, 300, 12, 4, GOLD.darkened(0.37))
	_branch_sign("На крышу «Газели»", 331, 223)
	_branch_sign("На тротуар", 923, 224)
	_branch_sign("Телецентр", 1153, 233)


func _telecenter() -> void:
	_recessed_blocks(333, 664, 225, 62)
	_housing(613, 227, 7, 13, Color("b6ac9e"))
	box(46, 176, 318, 66, Color("b3b5a7"))
	box(46, 173, 318, 5, SNOW)
	for x: int in range(62, 358, 21):
		box(x, 192, 14, 37, Color("697d87"))
	var top: Vector2 = Vector2(197, 12)
	line([Vector2(180, 180), top, Vector2(214, 180)], Color("97726a"), 2)
	for i: int in 10:
		var a: float = float(i) / 10
		var y: float = lerpf(173, 20, a)
		var dx: float = lerpf(16, 2, a)
		line([Vector2(197 - dx, y), Vector2(197 + dx, y - 12), Vector2(197 + dx, y),
			Vector2(197 - dx, y)], Color("97726a") if i % 3 < 2 else SNOW)
	for x: int in [91, 228, 300, 375, 698]:
		_spruce(x, 249, 59 + x % 28)
	_road_join(Vector2(425, 220), Vector2(842, FAR_ROAD_CURB), 23, 88, FAR_ROAD_ASPHALT)
	_fence_street(421, 277, 364)
	_crosswalk(705)
	_shelter(116, "Телецентр")
	_winter_walker(114, 330, 250, chapter.clock, 0.32, Color("5f6e79"))
	_wires(950, 150)
	_branch_sign("Обход съезда · Мира", 884, 228)


func _mira() -> void:
	_recessed_blocks(663, 904, 226, 13)
	_recessed_blocks(1133, 1360, 226, 37)
	_five_storey(RED_BRICK_HOUSE, 34, 242, 292)
	_housing(436, 238, 6, 10, Color("c2ac95"))
	_five_storey(BRICK_HOUSE, 883, 240, 192, 0.95)
	for x: int in [43, 301, 511, 692, 1059, 1259]:
		_tree(x, 250, 72 + x % 28)
	_wires(1360, 142)
	_crosswalk(864)
	_driveway(732, 105)
	_driveway(1063, 109, 13)
	_traffic(1360, 3.5)
	_winter_walker(64, 545, 247, chapter.clock, 0.45, Color("716154"))
	_winter_walker(924, 1245, 250, chapter.clock, 0.81, Color("6b6a84"))
	_residential_entrance(971, 245, 42)
	_shelter(386, "Проспект Мира")
	if not _background_only:
		_ice_awning()
	_stepanych_mark(HAZARDS.MIRA_HOLE)
	_branch_sign("К СибАДИ", 1298)


func _sibadi() -> void:
	_building(SIBADI, 130, 244, "СИБИРСКИЙ ГОСУДАРСТВЕННЫЙ АВТОМОБИЛЬНО-ДОРОЖНЫЙ УНИВЕРСИТЕТ",
		105, 51, 390, 10, 7, Color("41618a"))
	var entrance_sign := Rect2(375, 186, 110, 11)
	draw_rect(entrance_sign, Color("30434f"))
	sign_text("У СибАДИ одна потеха...", entrance_sign, 8)
	_plaza_pavers(166, 698, 256)
	for x: int in [202, 547]:
		_island(x, 258, 116)
		_fence_street(x + 6, 267, 105)
	for x: int in [94, 751, 821]:
		_tree(x, 251, 65 + x % 23)
	_wires(880, 149)
	_winter_walker(252, 621, 267, chapter.clock, 0.26, Color("69696f"))
	_traffic(880, 2.23)
	_branch_sign("Проспект Мира, 7А", 806)


func _food() -> void:
	_five_storey(BRICK_HOUSE, 18, 218, 232, 0.88)
	_five_storey(RENOVATED_PANEL_HOUSE, 628, 221, 212, 0.91)
	sprite(FOOD_HALL, 120, 247)
	_food_sign("Rostic’s", Rect2(158, 168, 120, 15), Color("99393c"), 11)
	_food_sign("Додо Пицца", Rect2(300, 168, 154, 15), Color("343d3e"), 12)
	_food_sign("ПРОВІАНТЪ", Rect2(466, 168, 78, 15), Color("6b4d36"), 8)
	_food_sign("Вкусно — и точка", Rect2(553, 168, 137, 15), Color("41513d"), 9)
	sign_text("7А", Rect2(136, 221, 20, 12), 7, SNOW)
	_plaza_pavers(136, 697, 252)
	for x: int in [372, 390, 408]:
		draw_arc(Vector2(x, 248), 7, PI, TAU, 12, Color("c37746"), 2)
	_winter_walker(291, 540, 259, chapter.clock, 0.56, Color("6b6b7d"))
	_winter_walker(575, 725, 254, chapter.clock, 0.27, Color("825b57"))
	_traffic(810, 3.7)
	_wires(810, 145)
	_branch_sign("Медакадемия", 754)


func _food_sign(value: String, area: Rect2, color: Color, points: int) -> void:
	draw_rect(area, color)
	sign_text(value, area, points)


func _medical() -> void:
	_five_storey(RED_BRICK_HOUSE, 605, 224, 252, 0.91)
	_building(MEDACADEMY, 142, 248, "МЕДИЦИНСКАЯ АКАДЕМИЯ", 156, 39, 257, 20, 11, Color("6f6657"))
	_plaza_pavers(154, 693, 257)
	for x: int in [97, 714, 758]:
		_spruce(x, 246, 71 + x % 25)
	_wires(830, 152)
	_fence_street(161, 272, 410)
	_winter_walker(252, 597, 254, chapter.clock, 0.52, Color("6f646b"))
	_traffic(830, 1.85)
	_branch_sign("ТК «Терминал»", 771)


func _ice_awning() -> void:
	var x: float = HAZARDS.ICE_X
	var stage: float = chapter._hazards.ice_phase
	var warn: bool = stage < HAZARDS.ICE_WARN
	var landing: float = stage - HAZARDS.ICE_WARN - HAZARDS.ICE_FALL
	box(x - 34, 192, 68, 9, Color("616f72"))
	box(x - 34, 191, 68, 2, SNOW)
	box(x - 32, 200, 4, 58, Color("728788"))
	box(x + 27, 200, 4, 58, Color("728788"))
	_drift(x - 36, F, 18, 7)
	_drift(x + 23, F, 19, 8)
	# Blink and sprinkle snow before the hitbox becomes active.
	if warn and fposmod(stage * 5.0, 1.0) < 0.64:
		box(x - 30, 195, 7, 5, Color("eac671"))
	if warn:
		for i: int in 6:
			box(x - 8 + i * 3, 209 + fposmod(stage * 39 + i * 6, 57), 2, 2, SNOW)
	if stage < HAZARDS.ICE_WARN + HAZARDS.ICE_FALL:
		var tip: float = chapter._hazards.ice_height()
		polygon([Vector2(x - 11, tip - 6), Vector2(x + 13, tip - 7), Vector2(x + 9, tip + 4),
			Vector2(x + 2, tip + 8), Vector2(x - 3, tip + 2)], Color("b0d1dd"))
		box(x - 8, tip - 5, 15, 2, PALE)
	elif landing < 1.0:
		var spread: float = minf(1, landing * 4)
		for i: int in 5:
			box(x - 2 + spread * (i - 2) * 10, 290 + i % 2, 3, 3, Color("afcbd5"))
	box(x - 57, 258, 26, 19, INK)
	box(x - 56, 259, 24, 16, GOLD)
	sign_text("НАЛЕДЬ", Rect2(x - 57, 258, 26, 17), 5, INK)
	box(x - 53, 277, 2, 5, INK)
	box(x - 37, 277, 2, 5, INK)


func _shelter(x: float, nameplate: String) -> void:
	box(x - 45, 214, 90, 39, Color("8cabb6"))
	box(x - 43, 218, 86, 29, Color("b2c5c9"))
	box(x - 40, 219, 11, 27, Color("d7dedb"))
	box(x - 46, 214, 3, 40, DUSK)
	box(x + 43, 214, 3, 40, DUSK)
	box(x - 49, 210, 98, 6, DUSK)
	box(x - 49, 209, 98, 2, SNOW)
	box(x - 21, 244, 44, 3, WOOD)
	box(x - 17, 247, 3, 6, DUSK)
	box(x + 16, 247, 3, 6, DUSK)
	box(x - 37, 222, 74, 10, Color("285975"))
	sign_text(nameplate, Rect2(x - 36, 222, 72, 10), 7)


func _traffic(w: float, seed: float) -> void:
	var west: float = fposmod(seed * 91 + ambient_time(chapter.clock) * 54.0, w + 100.0)
	var east: float = fposmod(seed * 44 + ambient_time(chapter.clock) * 36.0, w + 100.0)
	var front: bool = _on_facade_side()
	_street_car(west - 50, 316 if front else 262, Color("556978"), 1)
	_street_car(w + 50 - east, 347 if front else 272, Color("847779"), -1)


func _mira_glide() -> void:
	_recessed_blocks(415, 940, 222, 39)
	_five_storey(PANEL_HOUSE, 6, 241, 208)
	_five_storey(RENOVATED_PANEL_HOUSE, 236, 240, 203, 0.89)
	_residential_entrance(299, 248, 34)
	_winter_walker(89, 366, 248, chapter.clock, 0.76, Color("6b625d"))
	_campus_fence(396, 415, 245)
	_campus_fence(551, 650, 245)
	for x: int in [644, 709, 812, 878]:
		_spruce(x, 245, 40 + x % 14)
	for post: Vector2 in [Vector2(432, 229), Vector2(478, 214), Vector2(523, 215)]:
		_crow_post(post.x, post.y)
	_driveway(404, 149)
	_stepanych_mark(HAZARDS.FIRST_HOLE)
	_chasm(HAZARDS.FIRST_FLIGHT, 278.0)
	_branch_sign("Крылья · держи прыжок", 659, 227)
	_landing(HAZARDS.FIRST_FLIGHT.y)
	_housing(914, 243, 4, 8, Color("baaa96"))
	_traffic(1040, 1.7)


func _mira_flight() -> void:
	_recessed_blocks(351, 956, 222, 47)
	for x: int in [377, 515, 624, 708, 883]:
		_tree(x, 241, 46 + x % 22)
	_five_storey(BRICK_HOUSE, 6, 242, 179)
	_five_storey(RED_BRICK_HOUSE, 194, 242, 195, 0.91)
	_five_storey(PANEL_HOUSE, 940, 246, 150, 0.77)
	_winter_walker(947, 1142, 253, chapter.clock, 0.61, Color("726c59"))
	_campus_fence(317, 445, 243)
	_campus_fence(760, 860, 243)
	_campus_fence(928, 1090, 243)
	_crow_post(840, 183)
	_crow_post(812, 171)
	var deck: Rect2 = HAZARDS.LAUNCH
	_chasm(HAZARDS.SECOND_FLIGHT, 278.0)
	box(deck.position.x, deck.position.y, deck.size.x, deck.size.y, CHARCOAL)
	box(deck.position.x, deck.position.y, deck.size.x, 4, ICE)
	for x: int in range(int(deck.position.x) + 10, int(deck.end.x) - 5, 18):
		box(x, deck.position.y + 9, 5, 14, DUSK)
	_branch_sign("Помост · взлёт", 545, 204)
	_landing(HAZARDS.SECOND_FLIGHT.y)
	box(HAZARDS.SECOND_FLIGHT.y + 12, 254, 88, 21, CHARCOAL)
	sign_text("Посадка →", Rect2(HAZARDS.SECOND_FLIGHT.y + 12, 254, 88, 21), 10, SNOW)
	_branch_sign("СибАДИ", 1031)


func _chasm(gap: Vector2, edge_y: float) -> void:
	var width: float = gap.y - gap.x
	box(gap.x, edge_y - 1, width, 376 - edge_y, Color("293d4d"))
	polygon([Vector2(gap.x, edge_y), Vector2(gap.x + 10, edge_y + 17),
		Vector2(gap.x + 6, edge_y + 38), Vector2(gap.x + 17, 375), Vector2(gap.x, 375)], DUSK)
	polygon([Vector2(gap.y, edge_y), Vector2(gap.y - 14, edge_y + 24),
		Vector2(gap.y - 9, edge_y + 48), Vector2(gap.y - 20, 375), Vector2(gap.y, 375)], DUSK)
	for x: int in range(int(gap.x) + 24, int(gap.y) - 14, 31):
		box(x, 347 + x % 15, 13, 2, SHADE.darkened(0.2))
	for edge: float in [gap.x - 14, gap.y + 2]:
		box(edge, edge_y - 10, 12, 3, CHARCOAL)
		box(edge + 2, edge_y - 10, 7, 3, GOLD)


func _stepanych_mark(gap: Vector2) -> void:
	box(gap.x, 296, gap.y - gap.x, 21, CHARCOAL)
	box(gap.x - 4, 294, 4, 4, GOLD)
	box(gap.y, 294, 4, 4, GOLD)


func _crow_post(x: float, y: float) -> void:
	box(x - 2, y, 4, 268 - y, CHARCOAL)
	box(x - 6, y, 12, 2, SHADE)


func _direction(x: float, y: float, heading: float) -> void:
	for dx: int in [0, 14]:
		var origin: Vector2 = Vector2(x + dx, y)
		polygon([origin + Vector2(-5 * heading, -4), origin + Vector2(5 * heading, 0),
			origin + Vector2(-5 * heading, 4)], DUSK)


func _landing(x: float) -> void:
	box(x, 295, 75, 4, Color("397b9b"))
	for i: int in 3:
		_direction(x + 17 + 20 * i, 286, 1)


func _campus() -> void:
	var w: int = chapter.WIDTHS[chapter.place]
	_campus_mira_ground()
	_mira_asphalt(w)
	sprite(ULK1_MIRA, -143, 223)
	sign_text("МАШИНОСТРОИТЕЛЬНЫЙ ИНСТИТУТ", Rect2(241, 137, 105, 8), 4, Color("5a5248"))
	sprite(OMGTU_MIRA, 870, 216, 0.86)
	sign_text("ОМСКИЙ ГОСУДАРСТВЕННЫЙ ТЕХНИЧЕСКИЙ УНИВЕРСИТЕТ",
		Rect2(926, 156, 250, 8), 5, Color("4b4845"))
	_ulk6_from_mira(1361)

	_campus_path(478, 449, 22, 8, 221)
	_road_join(Vector2(1307, 218), Vector2(1347, 302), 14, 44, MIRA_JOIN_ASPHALT)
	# From the stop the plaza fans out before the entrance.
	_campus_path(1082, 1072, 94, 113, 218)
	for x: int in range(981, 1175, 19):
		box(x, 254 + x % 4, 10, 1, Color("a8afac"))
	for y: int in [226, 238, 252, 266]:
		box(972, y, 211, 1, Color("a4aaa6"))
	_campus_grove(10, 405, 31)
	_campus_grove(506, 825, 82)
	_campus_grove(885, 962, 39)
	_campus_grove(1194, 1307, 83)
	_campus_grove(1390, w + 16, 5)
	_campus_fence(0, 453)
	_campus_fence(499, 959)
	_campus_fence(1195, 1302)
	_campus_fence(1391, w)
	for x: int in [961, 996, 1139, 1198]:
		box(x, 237, 2, 22, Color("626f6a"))
	box(962, 242, 35, 1, Color("747f74"))
	box(1139, 242, 60, 1, Color("747f74"))
	for x: int in [993, 1138]:
		box(x, 246, 6, 7, Color("a9a89d"))
		box(x - 1, 246, 8, 1, SNOW)
	_mira_line(w, [157, 461, 819, 1295])
	_mira_curb_rail(0, 377)
	_mira_curb_rail(940, 1001)
	_mira_curb_rail(1162, 1301)
	_mira_curb_rail(1391, w)
	_belyashi(chapter.KIOSK - 44.0)
	_mira_stop(864, 282)
	sign_text("Технический университет", Rect2(766, 248, 69, 8), 5)
	var entry: float = chapter.MAIN_DOOR
	box(entry - 23, 193, 46, 23, Color("3e4f54"))
	box(entry - 20, 195, 18, 20, Color("8da4ab"))
	box(entry + 2, 195, 18, 20, Color("91aab0"))
	box(entry - 21, 205, 42, 1, Color("ccd4cb"))
	box(entry - 27, 216, 54, 3, Color("c8ceca"))
	box(entry - 25, 187, 50, 7, Color("43535a"))
	sign_text("ГЛАВНЫЙ ВХОД", Rect2(entry - 25, 187, 50, 7), 5)
	_branch_sign("Во двор", entry - 56, 239)
	_direction(entry - 27, 283, 1)
	_branch_sign("Бульвар Инженеров", 1324, 245)


func _campus_motion(w: int) -> void:
	_belyashi_motion(chapter.KIOSK - 44.0)
	_winter_walker(72, 432, 279, chapter.clock, 0.53, Color("6b606a"))
	_winter_walker(890, 1022, 280, chapter.clock, 0.3, Color("63727a"))
	_winter_walker(1146, 1222, 254, chapter.clock, 0.67, Color("857160"))
	_traffic(w, 3.2)


func _belyashi(x: float) -> void:
	sprite(BELYASHI, x, 274)
	sign_text("ГОРЯЧИЕ БЕЛЯШИ", Rect2(x + 2, 220, 65, 9), 6, Color("9e3f3a"))
	sign_text("ПОНЧИКИ ОТ ГЛЕБА", Rect2(x + 69, 220, 63, 9), 5, Color("745845"))
	sign_text("ШАУРМА И ВЫПЕЧКА", Rect2(x + 133, 220, 67, 9), 5, Color("754b45"))
	box(x + 202, 220, 59, 6, Color("435660"))
	box(x + 212, 262, 38, 3, Color("806d60"))
	box(x + 214, 265, 2, 7, Color("566265"))
	box(x + 247, 265, 2, 7, Color("566265"))


func _belyashi_motion(x: float) -> void:
	var phase: float = fposmod(ambient_time(chapter.clock) * 0.6, 1.0)
	if Settings.background_animations and Settings.decorative_effects > 0:
		for i: int in 4:
			var t: float = fposmod(phase + i * 0.25, 1.0)
			box(x + 38 + roundf(t * 9.0), 235 - roundf(t * 22.0), 3 + roundf(t * 4.0), 2,
				Color(0.94, 0.95, 0.93, 0.23 * (1.0 - t)))
	_winter_walker(x - 25, x + 33, 281, chapter.clock * 0.63, 0.32, Color("812f42"))
	_winter_walker(x + 51, x + 59, 284, chapter.clock * 0.14, 0.27, Color("666072"))
	_winter_walker(x + 129, x + 152, 281, chapter.clock * 0.11, 0.42, Color("53636a"))
	_winter_walker(x + 218, x + 244, 282, chapter.clock * 0.35, 0.56, Color("926566"))


func _terminal() -> void:
	var w: int = chapter.WIDTHS[chapter.place]
	_campus_mira_ground()
	_terminal_streets(w)
	_ulk8_from_mira(786, 224, 0.76)
	sprite(ULK1_MIRA, 822, 223)
	_campus_grove(830, w + 14, 19)
	_campus_fence(818, w)
	_housing(7, 224, 6, 7, Color("acaba0"))
	_terminal_flank()
	sprite(FACADES.TERMINAL, 184, 244)
	box(251, 120, 294, 12, Color("625b54"))
	sign_text("ТОРГОВЫЙ КОМПЛЕКС", Rect2(254, 120, 149, 12), 9)
	for x: int in range(264, 536, 34):
		box(x, 97, 22, 2, Color("c0c7c2"))
		box(x, 98, 1, 15, Color("899a9c"))
		box(x + 21, 98, 1, 15, Color("899a9c"))
	sign_text("Т Е Р М И Н А Л", Rect2(264, 94, 236, 20), 17, Color("354a55"))
	sign_text("Т Е Р М И Н А Л", Rect2(264, 93, 236, 20), 17, Color("f3ede0"))
	sign_text("ELIX GYM", Rect2(251, 160, 36, 10), 5)
	sign_text("DOSMARCO", Rect2(292, 160, 38, 10), 5)
	sign_text("PARADISE", Rect2(371, 160, 33, 10), 5)
	sign_text("SUNLIGHT", Rect2(413, 160, 41, 10), 5)
	sign_text("ДОЧКИ", Rect2(461, 180, 29, 10), 5)
	sign_text("DNS", Rect2(511, 159, 39, 12), 7, Color("f2bd8e"))
	box(199, 245, 364, 17, Color("8f9695"))
	for i: int in 6:
		var x: float = 230 + i * 48
		box(x - 20, 249, 40, 1, ICE)
		_street_car(x, 256, [Color("c0c5c6"), Color("7d8382"), Color("516476")][i % 3], -1)
	_mira_curb_rail(175, 649)
	_mira_curb_rail(850, w)
	_campus_birch(601, 257, 46, -1)
	_spruce(811, 242, 69)
	_campus_birch(831, 253, 89, 1)
	_mira_line(w, [129, 557, 874])
	_direction(990, 283, 1)


func _terminal_motion(w: int) -> void:
	_winter_walker(197, 545, 274, chapter.clock, 0.44, Color("786969"))
	_winter_walker(554, 670, 269, chapter.clock, 0.15, Color("5d7178"))
	_traffic(w, 6.4)


func _terminal_patrol() -> void:
	_terminal_octavia(Vector2(738, 270))
	var officer: Vector2 = chapter.terminal_officer
	draw_set_transform(officer)
	var navy := Color("242c3a")
	var lime := Color("c3cb64")
	box(-7, -1, 14, 2, Color("424f55"))
	box(-5, -14, 4, 13, navy)
	box(1, -14, 4, 13, navy.lightened(0.08))
	box(-6, -2, 5, 2, INK)
	box(1, -2, 5, 2, INK)
	polygon([Vector2(-6, -28), Vector2(6, -28), Vector2(8, -16), Vector2(5, -13),
		Vector2(-5, -13), Vector2(-8, -16)], navy)
	line([Vector2(-6, -26), Vector2(-8, -21)], lime, 3)
	line([Vector2(6, -26), Vector2(8, -21)], lime, 3)
	line([Vector2(-8, -21), Vector2(-9, -15)], Color("c99780"), 2)
	line([Vector2(8, -21), Vector2(9, -15)], Color("c99780"), 2)
	box(2, -22, 2, 2, GOLD)
	box(-3, -34, 6, 7, Color("d1a088"))
	box(-5, -37, 10, 4, navy)
	box(-4, -34, 8, 1, GOLD)
	box(-5, -33, 10, 1, INK)
	draw_set_transform(Vector2.ZERO)
	_terminal_signal(Vector2(684, 288))
	_terminal_signal(Vector2(798, 288))


func _terminal_signal(feet: Vector2) -> void:
	var x := feet.x
	var y := feet.y
	box(x - 3, y - 2, 6, 3, SHADE)
	box(x - 1, y - 46, 3, 45, Color("65747b"))
	box(x - 6, y - 54, 13, 23, INK)
	box(x - 5, y - 53, 11, 1, SHADE)
	var red: bool = chapter.terminal_red
	for i: int in 2:
		var active := red == (i == 0)
		var lamp_y := y - 51.0 + i * 10.0
		var color := Color("ff7466") if i == 0 else Color("a6ef84")
		box(x - 4, lamp_y, 9, 8, color.darkened(0.69 if active else 0.9))
		var icon := color if active else color.darkened(0.80)
		box(x, lamp_y + 1, 2, 2, icon)
		line([Vector2(x + 1, lamp_y + 3), Vector2(x + 1, lamp_y + 5)], icon)
		line([Vector2(x + (0 if i == 0 else -1), lamp_y + 7),
			Vector2(x + 1, lamp_y + 5), Vector2(x + (2 if i == 0 else 3), lamp_y + 7)], icon)
		line([Vector2(x - 1, lamp_y + (4 if i == 0 else 5)), Vector2(x + 1, lamp_y + 3),
			Vector2(x + 3, lamp_y + (4 if i == 0 else 5))], icon)


func _terminal_octavia(at: Vector2) -> void:
	draw_set_transform(at)
	var white := Color("d7dedf")
	var police_blue := Color("315a96")
	box(-27, -2, 54, 5, Color("47555e"))
	box(-24, -9, 9, 10, INK)
	box(15, -9, 9, 10, INK)
	polygon([Vector2(-26, -9), Vector2(-27, -20), Vector2(-23, -28), Vector2(-17, -41),
		Vector2(-12, -44), Vector2(12, -44), Vector2(17, -41), Vector2(23, -28),
		Vector2(27, -20), Vector2(26, -9), Vector2(21, -3), Vector2(-21, -3)], white)
	polygon([Vector2(-20, -29), Vector2(-15, -40), Vector2(15, -40), Vector2(20, -29)], Color("2b455a"))
	polygon([Vector2(-17, -36), Vector2(-15, -40), Vector2(11, -40), Vector2(1, -35)], Color("557484"))
	box(-23, -33, 6, 3, white)
	box(18, -33, 6, 3, white)
	box(-25, -23, 3, 8, police_blue)
	box(23, -23, 3, 8, police_blue)
	box(-14, -47, 28, 3, INK)
	box(-13, -47, 11, 2, Color("417aba"))
	box(-2, -47, 4, 2, ICE)
	box(2, -47, 11, 2, Color("a84348"))
	sign_text("ДПС", Rect2(-13, -29, 26, 9), 8, police_blue)
	polygon([Vector2(-14, -17), Vector2(-5, -17), Vector2(0, -15), Vector2(5, -17),
		Vector2(14, -17), Vector2(10, -11), Vector2(-10, -11)], INK)
	for x: int in range(-10, 12, 3):
		box(x, -16, 1, 4, Color("51616b"))
	box(-1, -20, 2, 2, Color("456561"))
	polygon([Vector2(-24, -22), Vector2(-16, -18), Vector2(-14, -14), Vector2(-24, -16)], PALE)
	polygon([Vector2(24, -22), Vector2(16, -18), Vector2(14, -14), Vector2(24, -16)], PALE)
	box(-21, -8, 42, 2, Color("394249"))
	box(-12, -11, 24, 6, police_blue)
	box(4, -11, 1, 6, ICE)
	sign_text("А4991", Rect2(-12, -11, 16, 6), 5)
	sign_text("55", Rect2(5, -11, 7, 6), 5)
	draw_set_transform(Vector2.ZERO)


func _mira_asphalt(w: int) -> void:
	band(298, chapter.camera.limit_bottom + 2, MIRA_ASPHALT)
	band(302, 317, MIRA_JOIN_ASPHALT)
	band(335, chapter.camera.limit_bottom + 2, Color("52626c"))
	for x: int in range(0, w, 52):
		box(x + 6, 327, 27, 1, Color("a1aeb3"))
		box(x + 12, 328, 19, 1, Color("758792"))
		box(x + 27, 307 + x % 12, 13, 1, Color("627580"))
		box(x + 3, 341 + x % 21, 21, 1, Color("60717c"))
	band(298, 301, Color("4b5c65"))


func _terminal_streets(w: int) -> void:
	_mira_asphalt(w)
	_road_join(Vector2(733, 219), Vector2(748, 302), 13, 95, MIRA_JOIN_ASPHALT, true)
	box(650, 298, 10, 3, Color("3f5059"))
	for i: int in 3:
		box(652 + 2 * i, 298, 1, 3, Color("77848a"))


func _terminal_flank() -> void:
	# Cladding and glazing recede together towards the far end of the street.
	polygon([Vector2(542, 115), Vector2(705, 161), Vector2(705, 224), Vector2(542, 241)],
		Color("8d766a"))
	polygon([Vector2(542, 225), Vector2(704, 213), Vector2(705, 224), Vector2(542, 241)],
		Color("6d635d"))
	polygon([Vector2(549, 122), Vector2(699, 164), Vector2(699, 179), Vector2(549, 153)],
		Color("57717c"))
	for i: int in 10:
		var t: float = float(i) / 10.0
		var x: float = lerpf(550, 699, t)
		line([Vector2(x, lerpf(123, 164, t)), Vector2(x, lerpf(153, 179, t))],
			Color("9ca9a7"), 1)
	for i: int in 5:
		var y: float = 160 + i * 14
		line([Vector2(549, y), Vector2(704, 183 + i * 7)], Color("806e64"))
	line([Vector2(543, 114), Vector2(705, 160)], Color("ddded4"), 2)


func _campus_court() -> void:
	var w: int = chapter.WIDTHS[chapter.place]
	backdrop(Color("9cb4c5"))
	band(133, 243, Color("b6c8ce"))
	band(232, 251, SNOW)
	band(252, F, Color("a8b5b7"))
	band(F, chapter.camera.limit_bottom + 2, Color("77888f"))
	for y: int in [256, 263, 274, 294, 314, 340]:
		box(0, y, w, 1, Color("8b9b9d"))
	for x: int in range(12, w, 41):
		line([Vector2(x, 296), Vector2(570 + (x - 570) * 0.87, 254)], Color("94a2a2"))

	# Same main building and pink cladding as on Mira, seen from the campus side.
	sprite(OMGTU_MIRA, 202, 251, 1.48)
	_building(FACADES.MAIN, 762, 248, "ОМГТУ · ГЛАВНЫЙ КОРПУС", 42, 35, 272, 14, 9)
	_island(30, 261, 151)
	_island(275, 265, 115)
	_island(475, 254, 136)
	_campus_grove(17, 188, 53)
	_campus_birch(380, 259, 96, -1)
	_campus_birch(524, 255, 89, 1)
	_spruce(394, 259, 77)
	_campus_fence(0, 150, 268)
	_campus_fence(201, 315, 267)
	_bench(307, 275)
	_light_pole(439, 270, 68)
	_light_pole(956, 270, 63)

	var entry: float = chapter.COURT_DOOR
	box(entry - 27, 208, 54, 44, DUSK)
	box(entry - 30, 251, 60, 4, SNOW)
	box(entry - 29, 197, 58, 9, DUSK)
	sign_text("ВЕСТИБЮЛЬ", Rect2(entry - 28, 197, 56, 9), 6)
	box(entry + 29, 222, 5, 9, INK)
	_direction(entry - 25, 284, 1)
	_bench(chapter.BENCH, F)


func _campus_court_motion() -> void:
	var entry: float = chapter.COURT_DOOR
	var aperture: float = roundf(chapter.door_open * 17)
	box(entry - 24, 211, 22 - aperture, 38, Color("91a9ad"))
	box(entry + 2 + aperture, 211, 22 - aperture, 38, Color("91a9ad"))
	box(entry - 24, 231, 48, 2, Color("bdcdd0"))
	box(entry + 30, 223, 3, 3, Color("679f8b") if chapter.campus_pass else Color("a96258"))
	var phase: int = chapter.double.phase
	if phase <= chapter.double.Phase.COFFEE:
		_slush(chapter.double.COFFEE.x, chapter.double.COFFEE.y, Color("8ba4ba"))
		if phase == chapter.double.Phase.COFFEE:
			_mark(chapter.double.COFFEE_MARK)
	if phase == chapter.double.Phase.ICE:
		if chapter.double.ice_released:
			_slush(chapter.double.FALLEN_ICE.x, chapter.double.FALLEN_ICE.y, Color("94bccd"))
			_mark(chapter.double.ICE_MARK)
		else:
			var ice: Vector2 = chapter.double.ICE_TARGET
			box(ice.x - 29, ice.y - 8, 67, 5, SNOW)
			box(ice.x - 23, ice.y - 5, 40, 4, DUSK)
			polygon([ice - Vector2(11, 1), ice + Vector2(12, 1), ice + Vector2(7, 15),
				ice + Vector2(0, 9), ice + Vector2(-4, 18)], Color("a5d1de"))
		_drift(422, F, 60, 9)
	if phase >= chapter.double.Phase.BOARD:
		var board: Vector2 = chapter.double.BOARD
		if phase == chapter.double.Phase.WON:
			polygon([Vector2(board.x - 3, F - 1), Vector2(board.y, F + 6), Vector2(board.y + 2, F + 11),
				Vector2(board.x - 3, F + 4)], WOOD)
		else:
			box(board.x - 3, F - 3, board.y - board.x + 3, 5, WOOD)
			box(board.x, F - 3, board.y - board.x - 6, 1, GOLD)
			_mark(chapter.double.BOARD_MARK)
	var shadow: Vector2 = chapter.double.position
	var waiting: bool = phase == chapter.double.Phase.WAIT
	var statue: bool = phase == chapter.double.Phase.WON
	_hero_pose(shadow + Vector2(0, 12), chapter.double.facing, BRONZE if statue else Color("c2bdcb"), waiting or statue)
	box(shadow.x - 13, shadow.y - 6, 4, 23, BRONZE if statue else DUSK)
	for i: int in 3:
		box(shadow.x - 9, shadow.y - 2 + i * 2, 4, 1, GOLD)
	if waiting:
		_campus_id(shadow.x + 15, 268, false)
		box(shadow.x + 6, shadow.y - 2, 8, 4, Color("dfd0b0"))
	if statue and not chapter.campus_pass:
		_campus_id(chapter.double.pass_x, F - 8, true)


func _campus_id(x: float, y: float, dropped: bool) -> void:
	if dropped:
		var lift: float = roundf(sin(chapter.clock * 5.0) * 2.0)
		polygon([Vector2(x - 4, y - 12 + lift), Vector2(x + 4, y - 12 + lift),
			Vector2(x, y - 7 + lift)], GOLD)
	box(x - 7, y, 15, 9, INK)
	box(x - 6, y + 1, 13, 7, PALE)
	box(x - 5, y + 2, 4, 5, Color("6e8997"))
	box(x + 1, y + 2, 5, 1, DUSK)
	box(x + 1, y + 4, 4, 1, DUSK)


func _slush(left: float, right: float, tint: Color) -> void:
	polygon([Vector2(left - 4, F), Vector2(left + 3, F - 6), Vector2(right - 6, F - 5),
		Vector2(right + 6, F - 1), Vector2(right, F + 2)], tint)
	box(left + 6, F - 4, right - left - 14, 1, SNOW)


func _mark(x: float) -> void:
	box(x - 9, F - 4, 18, 4, GOLD)
	box(x - 4, F - 4, 8, 1, SNOW)


func _main_interior(w: int, floor_no: int) -> void:
	backdrop(Color("bbb7a9"))
	band(112, 260, Color("d6cfc0"))
	band(260, F, Color("b1a99d"))
	band(F, chapter.camera.limit_bottom + 2, Color("797c78"))
	for x: int in range(4, w, 44):
		box(x, 298, 1, 74, Color("686d69"))
		if x % 3 == 1:
			box(x, 102, 39, 3, PALE)
	for x: int in [224, 387]:
		box(x - 4, 123, 15, 168, Color("a8a498"))
		box(x, 123, 8, 168, Color("e2dbcb"))
	if floor_no == 1:
		_main_lobby_details()
	else:
		_corridor_details(floor_no)
	if floor_no == 4:
		_door(444, 149, 63, false)
		box(422, 130, 109, 14, DUSK)
		sign_text("4-Й ЭТАЖ", Rect2(422, 130, 109, 14), 11)
		box(524, 166, 45, 27, DUSK)
		sign_text("АУДИТОРИИ", Rect2(524, 168, 45, 21), 6)
		box(524, 204, 80, 17, DUSK)
		line([Vector2(542, 212), Vector2(532, 212)], SNOW, 1)
		line([Vector2(536, 208), Vector2(532, 212), Vector2(536, 216)], SNOW, 1)
		sign_text("ЛЕСТНИЦА", Rect2(545, 204, 55, 17), 8)
		return
	_stairs(w, floor_no)


func _main_lobby_details() -> void:
	box(45, 140, 152, 139, INK)
	for x: int in [48, 85, 122, 159]:
		box(x, 144, 32, 132, DUSK)
		box(x + 2, 148, 28, 84, CHECKPOINT_DUSK)
		box(x + 2, 198, 28, 23, Color("ae8987"))
		box(x + 2, 215, 28, 1, Color("ece2c9"))
	sign_text("ВЫХОД НА ПРОСПЕКТ МИРА", Rect2(43, 124, 154, 12), 8, Color("59645b"))
	box(235, 138, 151, 26, DUSK)
	sign_text("ОМГТУ · ГЛАВНЫЙ КОРПУС", Rect2(235, 138, 151, 26), 9)
	box(204, 234, 255, 62, Color("b7ad9b"))
	box(369, 245, 92, 51, Color("9c8770"))
	box(365, 241, 98, 6, Color("645e56"))
	box(373, 257, 84, 1, Color("bcaa92"))
	box(395, 188, 64, 43, INK)
	box(398, 191, 58, 34, Color("35474b"))
	box(422, 229, 9, 13, INK)
	box(404, 157, 50, 16, DUSK)
	sign_text(ROUTE.CCTV_TIME, Rect2(404, 157, 50, 16), 12)
	for x: float in ROUTE.GATES:
		box(x - 13, 259, 26, 37, Color("646e70"))
		box(x - 10, 262, 8, 31, Color("aeb6ae"))
		box(x - 14, 255, 28, 6, Color("474f55"))
	box(ROUTE.SIDE_GATE - 3, 252, 6, 44, Color("4b5d63"))
	if _checkpoint_is_passive():
		for x: float in ROUTE.GATES:
			_checkpoint_signal(x, 2, false)
		_checkpoint_guard(ROUTE.GUARD_X + 21)


func _checkpoint_is_passive() -> bool:
	return true


func _checkpoint_signal(x: float, state: int, show_prompt: bool) -> void:
	var tint: Color = GATE_COLORS[state]
	box(x - 6, 253, 12, 3, tint)
	if state == 2:
		line([Vector2(x + 5, 273), Vector2(x + 10, 255)], Color("b0bbb4"), 3)
	else:
		box(x - 25, 270, 37, 6, Color("707a7d"))
		box(x - 25, 270, 37, 1, Color("c0c5bb"))
	if show_prompt:
		var badge := Rect2(x - 31, 234, 62, 16)
		draw_rect(badge, INK)
		box(x - 31, 249, 62, 1, tint)
		sign_text(["■", "••", "←"][state], badge, 9, tint)


func _checkpoint_guard(x: float) -> void:
	_person(x, 293, Color("4b5e69"), Color("323e49"))


func _corridor_details(floor_no: int) -> void:
	var color: Color = [Color("78878a"), Color("748985"), Color("8f7e76")][floor_no - 2]
	for x: int in [54, 122, 190]:
		box(x, 137, 42, 91, Color("e6e8dd"))
		box(x + 3, 141, 35, 82, Color("98b0ba"))
		box(x + 20, 141, 1, 82, Color("d2ddd8"))
		box(x + 3, 182, 36, 1, Color("d2ddd8"))
	box(255, 154, 116, 27, color)
	sign_text("%d-Й ЭТАЖ" % floor_no, Rect2(255, 154, 116, 27), 12)
	box(332, 212, 22, 61, Color("aaa293"))
	box(331, 207, 19, 12, Color("718066"))
	for x: int in [88, 164]:
		_bench(x, 293)


func _stairs(w: int, floor_no: int) -> void:
	var left: float = ROUTE.STAIRS.x
	var right: float = ROUTE.STAIRS.y
	var top: float = ROUTE.LANDING_Y
	polygon([Vector2(left, F), Vector2(right, top), Vector2(w, top), Vector2(w, F + 35),
		Vector2(right, F + 35), Vector2(left, F + 16)], Color("938b7e"))
	for i: int in 16:
		var x: float = lerpf(left, right, float(i) / 16)
		var y: float = lerpf(F, top, float(i) / 16)
		box(x, y - 2, (right - left) / 16 + 1, 5, Color("aaa59c"))
		box(x + (right - left) / 16, y - 8, 2, 8, Color("6c7470"))
	box(right, top - 2, w - right, 5, Color("adaca1"))
	line([Vector2(left - 6, F - 30), Vector2(right, top - 31),
		Vector2(right + 70, top - 31)], Color("545c60"), 4)
	for i: int in 9:
		var a: float = float(i) / 8
		var x: float = lerpf(left, right, a)
		var y: float = lerpf(F, top, a)
		box(x, y - 28, 2, 27, Color("677276"))
	box(right + 32, top - 101, 129, 22, Color("536c76"))
	sign_text("ЛЕСТНИЦА · %d-Й ЭТАЖ" % (floor_no + 1), Rect2(right + 32, top - 101, 129, 22), 8)
