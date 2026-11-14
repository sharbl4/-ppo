extends Node2D

const GAZELLE: PackedScene = preload("res://objects/platforms/gazelle.tscn")
const CROW: PackedScene = preload("res://characters/enemies/crow/crow.tscn")
const MANHOLE: PackedScene = preload("res://objects/hazards/manhole.tscn")
const SCOOTER: PackedScene = preload("res://characters/enemies/scooter/scooter.tscn")
const WINGS: PackedScene = preload("res://objects/pickups/omsk_bird.tscn")
const FLOCK = preload("res://levels/story/neftyaniki_crow.gd")
const Y: float = 296.0
const BRIDGE: Vector2 = Vector2(414, 865)
const DOCKS: Vector2 = Vector2(420, 877)
const HOLES: Array[Vector2] = [Vector2(1250, 1298), Vector2(1510, 1558), Vector2(1750, 1798)]
const CURB: Rect2 = Rect2(1490, 279, 96, 5)
const FIRST_HOLE: Vector2 = Vector2(311, 359)
const FIRST_FLIGHT: Vector2 = Vector2(710, 925)
const SECOND_FLIGHT: Vector2 = Vector2(620, 920)
const LAUNCH: Rect2 = Rect2(445, 271, 175, 25)
const FERRY_IN: float = 0.82
const FERRY_BOARD: float = 1.75
const FERRY_CROSS: float = 4.10
const FERRY_EXIT: float = 1.55
const FERRY_OUT: float = 0.72
const FERRY_SLOT: float = FERRY_IN + FERRY_BOARD + FERRY_CROSS + FERRY_EXIT + FERRY_OUT + 0.35
var wings: BonusPickup
var ferries: Array[AnimatableBody2D] = []


func configure(place: StringName) -> Array[Vector2]:
	wings = null
	ferries.clear()
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	match place:
		&"NEFTE":
			_flock(Vector2(620, 240), 425, 770, 0.0)
			_flock(Vector2(665, 231), 470, 803, 0.42)
			_flock(Vector2(715, 225), 490, 854, 0.86)
		&"CROSSING":
			_ferry(0)
			_ferry(1)
			_flock(Vector2(1185, 237), 1016, 1305, 0.10)
			_flock(Vector2(1234, 222), 1062, 1345, 0.58)
			_flock(Vector2(1510, 229), 1700, 1418, 0.20)
			_flock(Vector2(1571, 222), 1805, 1480, 0.66)
			for i: int in HOLES.size():
				_hole(HOLES[i].x, [0.0, 1.25, 2.55][i])
			return [BRIDGE, HOLES[0], HOLES[1], HOLES[2]]
		&"MIRA":
			_scooter(615, 446, 647, -1, 0.63)
			_van(796, 102, 0.47, 1.55)
			_scooter(1045, 969, 1128, 1, 0.56)
		&"MIRA_GLIDE":
			_hole(FIRST_HOLE.x, 0.0)
			_scooter(535, 470, 557, -1, 0.37)
			_flock(Vector2(432, 224), 427, 513, 0.1, 249.0, 4.4)
			_flock(Vector2(478, 209), 443, 551, 0.45, 242.0, 4.4)
			_flock(Vector2(523, 210), 480, 570, 0.75, 244.0, 4.4)
			_wings(666, Y)
			return [FIRST_HOLE, FIRST_FLIGHT]
		&"MIRA_FLIGHT":
			_wings(574, LAUNCH.position.y)
			_flock(Vector2(840, 178), 872, 678, 0.0, 235.0, 5.0)
			_flock(Vector2(812, 166), 848, 698, 0.32, 222.0, 5.0)
			return [SECOND_FLIGHT]
		&"CAMPUS":
			_van(466, 126, 0.53, 2.05)
			_scooter(815, 739, 842, -1, 0.50)
			_scooter(1335, 1250, 1350, -1, 0.39)
			_flock(Vector2(1100, 231), 970, 1120, 0.1, 252.0)
			_flock(Vector2(1144, 220), 1020, 1184, 0.56, 248.0)
	return []


func _wings(x: float, floor_y: float) -> void:
	wings = WINGS.instantiate()
	wings.position = Vector2(x, floor_y - 15)
	wings.reappear_on_expiry = true
	wings.z_index = 1
	add_child(wings)


func _van(x: float, stroke: float, speed: float, wait: float, before_edge: bool = false) -> AnimatableBody2D:
	var van: AnimatableBody2D = GAZELLE.instantiate()
	van.position = Vector2(x, Y - 28)
	van.set(&"offset", Vector2(stroke, 0))
	van.set(&"speed_ratio", speed)
	van.set(&"pause_time", wait)
	# The original Gazelle is a moving platform. This bumper uses standard player side damage.
	var bumper: Area2D = Area2D.new()
	bumper.name = "SideHit"
	bumper.position.y = 18
	var shape_node: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(72, 19)
	shape_node.shape = shape
	bumper.add_child(shape_node)
	van.add_child(bumper)
	bumper.body_entered.connect(func(node: Node2D) -> void:
		if node is Player and node.global_position.y > van.global_position.y + 2.0:
			if before_edge and node.position.x <= 352:
				return
			node.hit_by_enemy(van.global_position.x))
	add_child(van)
	return van


func _ferry(index: int) -> void:
	var van: AnimatableBody2D = _van(308, 0, 0.0, 0.0, true)
	van.name = "Ferry%d" % (index + 1)
	if index == 1:
		van.get_node(^"Visual/Body").color = Color("a7c2cf")
	ferries.append(van)
	_ferry_visible(van, false)
	# Both vehicles approach from the same side, in alternating slots.
	# Return them offstage with collision disabled, never under the rider.
	var tween: Tween = van.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(0.2 + FERRY_SLOT * index)
	tween.tween_callback(_run_ferry.bind(van))


func _run_ferry(van: AnimatableBody2D) -> void:
	var y: float = Y - 28
	van.position = Vector2(308, y)
	var route: Tween = van.create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	route.tween_callback(_ferry_visible.bind(van, true))
	route.tween_property(van, ^"modulate:a", 1.0, 0.38)
	route.parallel().tween_property(van, ^"position", Vector2(DOCKS.x, y), FERRY_IN).set_trans(Tween.TRANS_SINE)
	route.tween_interval(FERRY_BOARD)
	route.tween_property(van, ^"position", Vector2(DOCKS.y, y), FERRY_CROSS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	route.tween_interval(FERRY_EXIT)
	route.tween_property(van, ^"position", Vector2(962, y), FERRY_OUT)
	route.parallel().tween_property(van, ^"modulate:a", 0.0, 0.32).set_delay(FERRY_OUT - 0.32)
	route.tween_callback(_ferry_visible.bind(van, false))
	route.tween_interval(FERRY_SLOT * 2 - FERRY_IN - FERRY_BOARD - FERRY_CROSS - FERRY_EXIT - FERRY_OUT - 0.12)
	route.tween_callback(van.set.bind(&"position", Vector2(308, y)))
	route.tween_interval(0.12)


func _ferry_visible(van: AnimatableBody2D, active: bool) -> void:
	van.visible = active
	if not active:
		van.modulate.a = 0.0
	van.get_node(^"CollisionShape2D").set_deferred(&"disabled", not active)
	van.get_node(^"SideHit").set_deferred(&"monitoring", active)


func _flock(at: Vector2, from: float, to: float, delay: float, dive: float = 279.0, rest: float = 3.1) -> void:
	var crow: Enemy = CROW.instantiate()
	crow.set_script(FLOCK)
	crow.position = at
	crow.set(&"approach", Vector2(from, to))
	crow.set(&"stagger", delay)
	crow.set(&"dive_y", dive)
	crow.set(&"rest_time", rest)
	add_child(crow)


func _hole(x: float, phase: float) -> void:
	var manhole: Node2D = MANHOLE.instantiate()
	manhole.position = Vector2(x, Y)
	manhole.set(&"width_tiles", 3)
	manhole.set(&"phase_offset", phase)
	manhole.set(&"up_time", 2.2)
	manhole.set(&"down_time", 1.4)
	add_child(manhole)


func _scooter(x: float, left: float, right: float, direction: int, speed: float) -> void:
	var scooter: Area2D = SCOOTER.instantiate()
	scooter.position = Vector2(x, Y - 12)
	scooter.set(&"start_direction", direction)
	scooter.set(&"speed_ratio", speed)
	scooter.set(&"patrol_min_x", left)
	scooter.set(&"patrol_max_x", right)
	add_child(scooter)
