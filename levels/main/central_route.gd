extends "res://levels/template/level.gd"

## Уличные события Центрального округа и скрытый боковой маршрут.
const METRO_START: Vector2 = Vector2(3968, 436)
const STREET_RETURN: Vector2 = Vector2(4296, 308)
const STREET_CAMERA_BOTTOM: int = 432
const CAMERA_SCRIPT: GDScript = preload("res://characters/player/player_camera.gd")
const GUARD_SCRIPT: GDScript = preload("res://levels/main/angar_guard.gd")
const HUD: GDScript = preload("res://ui/hud/hud.gd")
const OBSTACLES = preload("res://levels/story/story_obstacles.gd")
const BOSS_NAME: String = "Охранник ANGAR"
const SQUARE_OBSTACLES: Array = [OBSTACLES.Kind.STREET, 165, 360, 620, 794, 978, 1160,
	1297, 1571, 1770, 1940, 2090, 2295, 2410, 2580, 2685, 2900]
const FORTRESS_OBSTACLES: Array = [OBSTACLES.Kind.SNOW, 3005, 3235, 3390, 3650, 3770, 3850, 4100, 4400]
const PARK_OBSTACLES: Array = [OBSTACLES.Kind.STREET, 4667, 4768, 4870, 4915, 5006,
	5280, 5645, 5735, 5815, 5915]

var _in_metro: bool = false
var _metro_camera_bottom: int
var _car_player_near: bool = false
var _car_used: bool = false
var _car_timer: float = 0.0
var _car_clock: float = 0.0
var _arena_checkpoint_set: bool = false
var _car_button: GameButton
var _car_lights: Node2D

@onready var _guard: GUARD_SCRIPT = $AngarGuard
@onready var _central_hud: HUD = $HUD


func _ready() -> void:
	super()
	_metro_camera_bottom = camera.limit_bottom
	camera.limit_bottom = STREET_CAMERA_BOTTOM
	$MetroEntrance.body_entered.connect(_enter_metro)
	$MetroExit.body_entered.connect(_leave_metro)
	$MetroBack.body_entered.connect(_leave_metro)
	$GuardArena.body_entered.connect(_begin_fight)
	$GuardArena.body_exited.connect(_leave_fight_zone)
	_guard.health_changed.connect(_on_guard_health)
	_guard.defeated.connect(_on_guard_defeated)
	$DistrictExit.monitoring = false
	$CarArea.body_entered.connect(_on_car_entered)
	$CarArea.body_exited.connect(_on_car_exited)
	_build_car_interaction()
	_build_tunnel_cover()
	_hide_tunnel()
	OBSTACLES.add_to($Decor, SQUARE_OBSTACLES, func(_x: float) -> float: return 320.0)
	OBSTACLES.add_to($Landmarks, FORTRESS_OBSTACLES, func(_x: float) -> float: return 320.0)
	OBSTACLES.add_to($Decor, PARK_OBSTACLES, func(_x: float) -> float: return 368.0)


func _enter_metro(body: Node2D) -> void:
	if body == player and not _in_metro:
		_in_metro = true
		_set_tunnel_tokens(true)
		$Landmarks/MetroTunnel.show()
		$Landmarks/MetroExitSign.show()
		$Landmarks/MetroBackSign.show()
		$Landmarks/TunnelBackdrop.show()
		$TunnelVeil.hide()
		_move_player.call_deferred(METRO_START)


func _leave_metro(body: Node2D) -> void:
	if body == player and _in_metro:
		_in_metro = false
		_move_player.call_deferred(STREET_RETURN)


func _move_player(destination: Vector2) -> void:
	camera.limit_bottom = _metro_camera_bottom if _in_metro else STREET_CAMERA_BOTTOM
	player.global_position = destination
	player.velocity = Vector2.ZERO
	(camera as CAMERA_SCRIPT).snap_to_player()
	if not _in_metro:
		_hide_tunnel()


func _hide_tunnel() -> void:
	$Landmarks/MetroTunnel.hide()
	$Landmarks/MetroExitSign.hide()
	$Landmarks/MetroBackSign.hide()
	$Landmarks/TunnelBackdrop.hide()
	$TunnelVeil.show()
	_set_tunnel_tokens(false)


func _build_tunnel_cover() -> void:
	var cover: TileMapLayer = $TunnelVeil
	cover.tile_set = ground.tile_set
	var surface: Vector2i = ground.local_to_map(Vector2(3904, 352))
	var asphalt: Vector2i = ground.get_cell_atlas_coords(surface - Vector2i(1, 0))
	for y: int in range(9):
		for x: int in range(28):
			cover.set_cell(Vector2i(x, y), 0, asphalt)


func _set_tunnel_tokens(shown: bool) -> void:
	for token_name: String in ["Token9", "Token10"]:
		var token: Node2D = get_node_or_null("Pickups/" + token_name)
		if token != null:
			token.visible = shown


func _begin_fight(body: Node2D) -> void:
	if body == player and _guard.remaining > 0:
		if not _arena_checkpoint_set:
			GameState.set_checkpoint(Vector2(5240, 356))
			_arena_checkpoint_set = true
		_guard.begin()


func _leave_fight_zone(body: Node2D) -> void:
	if body == player and _guard.remaining > 0:
		_guard.active = false
		_central_hud.set_boss_health("", 0, 0)


func _on_guard_health(remaining: int, maximum: int) -> void:
	_central_hud.set_boss_health(BOSS_NAME, remaining, maximum)


func _on_guard_defeated() -> void:
	$GuardBarrier/CollisionShape2D.set_deferred(&"disabled", true)
	$GuardBarrier.hide()
	$DistrictExit.set_deferred(&"monitoring", true)
	Sfx.play(&"ui_success")


func _build_car_interaction() -> void:
	_car_button = GameButton.new()
	_car_button.name = "CarInteract"
	_car_button.text = "Сигнал ДПС" if OS.has_feature("mobile") else "Сигнал ДПС · E"
	_car_button.size_preset = GameButton.Size.SMALL
	_car_button.variant = GameButton.Variant.SECONDARY
	_car_button.focus_mode = Control.FOCUS_NONE
	_car_button.position = Vector2(2719, 224)
	_car_button.theme = preload("res://ui/theme/game_theme.tres")
	_car_button.z_index = 3
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_E
	_car_button.shortcut = Shortcut.new()
	_car_button.shortcut.events = [key]
	_car_button.hide()
	add_child(_car_button)
	_car_button.pressed.connect(_use_car)
	_car_lights = $Landmarks/PatrolOctavia/Beacon
	_car_lights.hide()
	var siren: AudioStreamPlayer2D = $CarSiren
	siren.stream = _make_siren()


func _make_siren() -> AudioStreamWAV:
	const SAMPLE_RATE: int = 22050
	const LENGTH: float = 1.8
	var count: int = int(SAMPLE_RATE * LENGTH)
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(count * 2)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / SAMPLE_RATE
		var pitch: float = 530.0 + 360.0 * (1.0 + sin(t * TAU * 1.65)) * 0.5
		phase += TAU * pitch / SAMPLE_RATE
		var envelope: float = minf(t * 18.0, 1.0) * minf((LENGTH - t) * 5.0, 1.0)
		samples.encode_s16(i * 2, roundi((sin(phase) + 0.25 * sin(phase * 2.0)) * envelope * 7800.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = samples
	return stream


func _on_car_entered(body: Node2D) -> void:
	if body == player:
		_car_player_near = true
		_car_button.visible = not _car_used


func _on_car_exited(body: Node2D) -> void:
	if body == player:
		_car_player_near = false
		_car_button.hide()


func _use_car() -> void:
	if _car_used or not _car_player_near or not GameState.can_pause():
		return
	_car_used = true
	_car_button.hide()
	_car_timer = 2.8
	_car_clock = 0.0
	$CarSiren.play()
	$Landmarks/CarRadio.show()


func _process(delta: float) -> void:
	if _in_metro and camera.limit_bottom == _metro_camera_bottom and player.global_position.y < 360.0:
		_in_metro = false
		camera.limit_bottom = STREET_CAMERA_BOTTOM
		_hide_tunnel()
	if _car_timer > 0.0:
		_car_timer -= delta
		_car_clock += delta
		_car_lights.visible = _car_timer > 0.0 and (Settings.reduce_flashes or fmod(_car_clock, 0.52) < 0.26)
		if _car_timer <= 0.0:
			$Landmarks/CarRadio.hide()
