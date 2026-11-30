extends Node2D

const GAZELLE: PackedScene = preload("res://objects/platforms/gazelle.tscn")
const CROW: PackedScene = preload("res://characters/enemies/crow/crow.tscn")
const MANHOLE: PackedScene = preload("res://objects/hazards/manhole.tscn")
const SCOOTER: PackedScene = preload("res://characters/enemies/scooter/scooter.tscn")
const WINGS: PackedScene = preload("res://objects/pickups/omsk_bird.tscn")
const FLOCK = preload("res://levels/story/neftyaniki_crow.gd")
const STREET_TRAP = preload("res://levels/story/neftyaniki_street_trap.gd")
const AUDIO = preload("res://levels/story/chapter_audio.gd")
const Y: float = 296.0
const BRIDGE: Vector2 = Vector2(414, 865)
const DOCKS: Vector2 = Vector2(420, 877)
const APRIL_HOLE: Vector2 = Vector2(1690, 1738)
const MIRA_HOLE: Vector2 = Vector2(1120, 1168)
const FIRST_HOLE: Vector2 = Vector2(311, 359)
const FIRST_FLIGHT: Vector2 = Vector2(710, 925)
const SECOND_FLIGHT: Vector2 = Vector2(620, 920)
const LAUNCH: Rect2 = Rect2(445, 271, 175, 25)
const SHUTTLE_WAIT: float = 2.40
const SHUTTLE_TRAVEL: float = 3.65
const SHUTTLE_ROOF: float = 268.0
const ICE_X: float = 796.0
const ICE_PERIOD: float = 4.7
const ICE_WARN: float = 1.05
const ICE_FALL: float = 0.48
const ICE_SETTLE: float = 0.43
const APRIL_VENT: float = 1312.0
const APRIL_BLOWER: float = 2560.0
const KOROLEV_BLOWER: float = 1504.0
const ZAOZERNAYA_CAR: float = 1544.0
const TELECENTER_VENT: float = 584.0
const TRAP_WARNING: Array[StringName] = [&"doors", &"tin", &"bell"]

var hero: Player
var wings: BonusPickup
var _left_wings_start: bool = false
var shuttle: AnimatableBody2D
var ice_phase: float
var _ice_zone: Area2D
var _ice_hit: bool
var _warning_clips: Dictionary[StringName, AudioStream] = {}


func configure(place: StringName) -> Array[Vector2]:
	wings = null
	_left_wings_start = false
	shuttle = null
	_ice_zone = null
	ice_phase = 2.0
	_ice_hit = false
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	match place:
		&"NEFTE":
			_flock(Vector2(770, 212), 667, 817, 0.10, 274.0, 4.4)
			_flock(Vector2(840, 204), 713, 919, 1.45, 272.0, 4.7)
		&"APRIL":
			_flock(Vector2(875, 208), 772, 1045, 0.18, 274.0, 4.0)
			_flock(Vector2(920, 202), 817, 1101, 1.76, 274.0, 4.5)
			_flock(Vector2(2265, 213), 2064, 2380, 0.3, 274.0, 4.5)
			_flock(Vector2(2310, 206), 2127, 2420, 1.82, 274.0, 4.7)
			_street_trap(STREET_TRAP.Kind.STEAM, APRIL_VENT)
			_street_trap(STREET_TRAP.Kind.SNOWBALL, APRIL_BLOWER)
			_hole(APRIL_HOLE.x, 0.5)
			return [APRIL_HOLE]
		&"KOROLEV":
			_scooter(1065, 940, 1107, -1, 0.54)
			_street_trap(STREET_TRAP.Kind.SNOWBALL, KOROLEV_BLOWER)
		&"ZAOZERNAYA":
			_flock(Vector2(964, 209), 889, 1060, 0.20, 274.0, 4.3)
			_flock(Vector2(1018, 203), 925, 1110, 1.72, 274.0, 4.6)
			_street_trap(STREET_TRAP.Kind.CAR, ZAOZERNAYA_CAR)
		&"CROSSING":
			_shuttle()
			return [BRIDGE]
		&"TELECENTER":
			_street_trap(STREET_TRAP.Kind.STEAM, TELECENTER_VENT)
		&"MIRA":
			_scooter(615, 446, 647, -1, 0.63)
			_ice_trap()
			_scooter(1020, 943, 1080, 1, 0.56)
			_hole(MIRA_HOLE.x, 0.35)
			return [MIRA_HOLE]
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
	return []


func _street_trap(kind: STREET_TRAP.Kind, x: float) -> void:
	var cue: StringName = TRAP_WARNING[kind]
	if not _warning_clips.has(cue):
		_warning_clips[cue] = AUDIO.clip(cue)
	var trap: STREET_TRAP = STREET_TRAP.new()
	trap.hero = hero
	trap.kind = kind
	trap.warning_sound = _warning_clips[cue]
	trap.position = Vector2(x, Y)
	add_child(trap)


func _wings(x: float, floor_y: float) -> void:
	wings = WINGS.instantiate()
	wings.position = Vector2(x, floor_y - 15)
	wings.reappear_on_expiry = true
	wings.z_index = 1
	add_child(wings)


func finish_flight() -> void:
	if is_instance_valid(wings):
		remove_child(wings)
		wings.queue_free()
		wings = null


func refresh_wings_at_start() -> void:
	if wings == null or not wings.collected:
		_left_wings_start = false
		return
	var distance := absf(hero.position.x - wings.position.x)
	if distance >= 62.0:
		_left_wings_start = true
	elif _left_wings_start and distance < 36.0 and hero.is_on_floor():
		_left_wings_start = false
		GameState.remove_bonus(&"glide")
		wings.restore()


func _shuttle() -> void:
	shuttle = GAZELLE.instantiate()
	shuttle.name = "CrossingGazelle"
	shuttle.set(&"offset", Vector2.ZERO)
	shuttle.position = Vector2(DOCKS.x, SHUTTLE_ROOF)
	shuttle.collision_mask = 0
	shuttle.z_index = -1
	var roof: CollisionShape2D = shuttle.get_node(^"CollisionShape2D")
	roof.one_way_collision_margin = 4.0
	var body: Node2D = shuttle.get_node(^"Visual")
	add_child(shuttle)
	var path: Tween = shuttle.create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	path.tween_interval(SHUTTLE_WAIT)
	path.tween_callback(body.set.bind(&"scale", Vector2.ONE))
	path.tween_property(shuttle, ^"position:x", DOCKS.y, SHUTTLE_TRAVEL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	path.tween_interval(SHUTTLE_WAIT)
	path.tween_callback(body.set.bind(&"scale", Vector2(-1, 1)))
	path.tween_property(shuttle, ^"position:x", DOCKS.x, SHUTTLE_TRAVEL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _ice_trap() -> void:
	_ice_zone = Area2D.new()
	_ice_zone.name = "FallingIce"
	_ice_zone.position = Vector2(ICE_X, 255)
	_ice_zone.collision_layer = 0
	_ice_zone.collision_mask = 1
	var collider: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(28, 82)
	collider.shape = shape
	_ice_zone.add_child(collider)
	add_child(_ice_zone)


func _physics_process(delta: float) -> void:
	if _ice_zone == null:
		return
	ice_phase = fposmod(ice_phase + delta, ICE_PERIOD)
	if ice_phase >= ICE_WARN and ice_phase < ICE_WARN + ICE_FALL + ICE_SETTLE:
		if not _ice_hit:
			for body: Node2D in _ice_zone.get_overlapping_bodies():
				if body is Player and absf(body.position.y - ice_height()) < 17:
					_ice_hit = true
					body.hit_by_enemy(ICE_X)
					break
	else:
		_ice_hit = false


func ice_height() -> float:
	var fall: float = clampf((ice_phase - ICE_WARN) / ICE_FALL, 0.0, 1.0)
	return lerpf(201.0, Y - 6, fall * fall)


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
