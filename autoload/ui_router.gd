extends Node
## Переходы между экранами и в игру. Экраны остаются сценами: роутер меняет сцену
## и прячет смену за анимацией. Обычно его зовёт GameState (go_to_scene, change_level,
## restart_level) — там же сбрасывается состояние уровня; MenuScreen.go_back() идёт
## на previous().
##
## Виды перехода:
## - экран меню → экран меню: снимок старого экрана поверх нового уезжает на SCREEN_SHIFT
##   ширины и гаснет («Назад» — в обратную сторону). Без окна (headless) снимка нет —
##   тогда новый экран сам въезжает и проявляется. Ввод не блокируется: новый экран
##   сразу живой;
## - в уровень и из уровня (и «Заново») — шторка: опускается сверху (CURTAIN_COVER),
##   на ней название уровня, под ней меняется сцена, потом поднимается (CURTAIN_REVEAL).
##   Пока шторка видна, дерево на паузе: старая сцена замирает, новая оживает, когда
##   шторка поднялась (таймер уровня не идёт вслепую). Касания ловит шторка.
## - между главами в одной локации — смена сцены без анимации.
## Переход прерываемый: новый go() сразу доводит текущий до конца или подменяет цель,
## если шторка ещё опускается. «Меньше анимаций» — без сдвигов, только быстрое
## проявление. instant — вообще без анимации (для тестов).
##
## Стек экранов: go() кладёт экран меню наверх, а если он уже есть в стеке — снимает всё
## над ним (это переход «назад»). Главное меню — корень. Уровни в стек не попадают.

## Переход закончился: экран path на месте, шторки и снимка нет
signal transition_finished(path: String)
signal route_resource_event(phase: String, path: String, ticks_usec: int, ready: bool)
signal transition_probe(phase: String, path: String, ticks_usec: int)

enum Kind { SCREEN, CURTAIN, SEAMLESS }

const MAIN_MENU: String = "res://ui/menus/main_menu.tscn"
## Всё, что лежит здесь, — уровни: переход к ним и от них — шторкой
const LEVELS_DIR: String = "res://levels/"
## JSON-уровни собираются в этом хосте, но переход всё равно остаётся внутри UiRouter
const JSON_LEVEL_HOST: String = "res://levels/template/level_runtime.tscn"
## Стек не длиннее (самые старые экраны после главного меню забываются)
const STACK_LIMIT: int = 8
const GAME_THEME: Theme = preload("res://ui/theme/game_theme.tres")

## Без анимации: сцена меняется в следующем кадре (тесты)
var instant: bool = false
var allow_level_fixtures := false

var _stack: PackedStringArray = []
# Номер текущего перехода: отложенные шаги прежнего перехода по нему видят, что их отменили
var _generation: int = 0
var _busy: bool = false
var _layer: CanvasLayer
var _splash_backdrop: CanvasLayer
var _snapshot: TextureRect
var _curtain: PanelContainer
var _curtain_title: Label
var _curtain_district: Label
var _screen_tween: Tween
var _curtain_tween: Tween
var _splash_title: TextureRect
var _splash_background: MenuBackground
var _splash_intro_pending: bool = false
var _splash_handoff_active: bool = false


# The pending entries are drained even if their scene has exited. Godot's
# threaded requests have no cancel API and must be collected when finished.
var _stage_requests: Dictionary[String, bool] = {}
var _stage_owner: Node
var _stage_path := ""
var _stage_resource: Resource
var _transition_path := ""
var _transition_scene: PackedScene


func prepare_stage(stage_owner: Node, path: String, type_hint: String = "Texture2D") -> void:
	if OS.get_environment("OMSK_ROUTE_PREFETCH") == "off":
		return
	if _stage_owner == stage_owner and _stage_path == path:
		return
	clear_stage()
	_stage_owner = stage_owner
	_stage_path = path
	if not stage_owner.tree_exiting.is_connected(_release_stage.bind(stage_owner)):
		stage_owner.tree_exiting.connect(_release_stage.bind(stage_owner), CONNECT_ONE_SHOT)
	_request_resource(path, type_hint)


func _request_resource(path: String, type_hint: String) -> void:
	if path in _stage_requests:
		return
	var error := ResourceLoader.load_threaded_request(path, type_hint)
	route_resource_event.emit("request", path, Time.get_ticks_usec(), false)
	if error != OK:
		route_resource_event.emit("failed", path, Time.get_ticks_usec(), false)
		return
	_stage_requests[path] = true
	set_process(true)


func take_stage(stage_owner: Node, path: String) -> Resource:
	if _stage_owner == stage_owner and _stage_path == path:
		_collect_stage(path)
	var resource := _stage_resource if _stage_owner == stage_owner and _stage_path == path else null
	route_resource_event.emit("transition", path, Time.get_ticks_usec(), resource != null)
	if _stage_owner == stage_owner:
		clear_stage()
	return resource


func clear_stage() -> void:
	_stage_owner = null
	_stage_path = ""
	_stage_resource = null


func _release_stage(stage_owner: Node) -> void:
	if _stage_owner == stage_owner:
		clear_stage()


func _process(_delta: float) -> void:
	for path: String in _stage_requests.keys():
		_collect_stage(path)
	if _stage_requests.is_empty():
		set_process(false)


func _collect_stage(path: String) -> void:
	if path not in _stage_requests:
		return
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_stage_requests.erase(path)
	var resource: Resource
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		resource = ResourceLoader.load_threaded_get(path)
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		ResourceLoader.load_threaded_get(path)
	if path == _stage_path and is_instance_valid(_stage_owner):
		_stage_resource = resource
	if path == _transition_path:
		_transition_scene = resource as PackedScene
	route_resource_event.emit("ready" if resource != null else "failed", path,
		Time.get_ticks_usec(), resource != null)


func _ready() -> void:
	set_process(false)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_splash_backdrop = CanvasLayer.new()
	_splash_backdrop.name = "SplashBackdrop"
	_splash_backdrop.layer = -1
	add_child(_splash_backdrop)
	_layer = CanvasLayer.new()
	_layer.layer = UiTokens.ROUTER_LAYER
	add_child(_layer)
	_snapshot = TextureRect.new()
	_snapshot.name = "Snapshot"
	_snapshot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_snapshot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_snapshot.stretch_mode = TextureRect.STRETCH_SCALE
	_snapshot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_snapshot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_snapshot.visible = false
	_layer.add_child(_snapshot)
	_build_curtain()


## Перейти на сцену path. back разворачивает анимацию, seamless отключает её.
func go(path: String, back: bool = false, seamless: bool = false) -> void:
	if Levels.is_retired(path) and not allow_level_fixtures:
		path = "res://ui/menus/level_select.tscn"
		seamless = false
	var known: bool = _stack.has(path)
	_update_stack(path)
	_start(path, Kind.SEAMLESS if seamless else _kind_for(path), back or known)


## Перейти в главное меню, сохранив фон и заголовок заставки между сценами.
func go_from_splash(title: TextureRect, background: MenuBackground) -> void:
	var path: String = MAIN_MENU
	_update_stack(path)
	_splash_background = background
	_splash_title = title.duplicate() as TextureRect
	_splash_title.name = "SplashTitle"
	_splash_title.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_splash_title.position = title.global_position
	_splash_title.size = title.size
	_splash_title.pivot_offset = Vector2.ZERO
	_splash_title.scale = title.scale
	_splash_title.modulate.a = 1.0
	_splash_title.hide()
	_splash_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash_title.z_index = 1
	_layer.add_child(_splash_title)
	_splash_intro_pending = true
	_splash_handoff_active = true
	_start(path, Kind.SCREEN, false)


## Главное меню вызывает это при готовности, чтобы подготовить место для заголовка.
func consume_splash_intro() -> bool:
	var pending: bool = _splash_intro_pending
	_splash_intro_pending = false
	return pending


## Загрузить текущий уровень заново («Заново») — под шторкой. Путь — источник
## уровня (level_path: .tscn или .json), а не путь сцены
func reload() -> void:
	_start(_source_path(get_tree().current_scene), Kind.CURTAIN, false)


## Куда ведёт «Назад» с текущего экрана: экран под ним в стеке, иначе главное меню
func previous() -> String:
	var scene: Node = get_tree().current_scene
	var index: int = _stack.find(scene.scene_file_path) if scene != null else -1
	return _stack[index - 1] if index > 0 else MAIN_MENU


## Идёт переход
func is_busy() -> bool:
	return _busy


## Стек экранов снизу вверх (копия)
func get_stack() -> PackedStringArray:
	return _stack.duplicate()


## Шторка: видна и где она (для тестов и отладки)
func get_curtain() -> Control:
	return _curtain


func _start(path: String, kind: Kind, backward: bool) -> void:
	if _is_level_path(path):
		AuroraPerformance.level_requested(path)
	if _splash_handoff_active and path != MAIN_MENU:
		_clear_splash_handoff()
	_generation += 1
	_transition_path = ""
	_transition_scene = null
	_busy = true
	_finish_screen_motion()
	if instant:
		_hide_curtain()
		_swap.call_deferred(path, kind, backward, _generation)
	elif kind == Kind.CURTAIN:
		if OS.has_feature("aurora") and OS.get_environment("OMSK_SCENE_LOADING") != "sync" \
				and path.begins_with(LEVELS_DIR) and path.ends_with(".tscn"):
			_transition_path = path
			if _stage_owner == get_tree().current_scene and _stage_path == path:
				_transition_scene = _stage_resource as PackedScene
			if _transition_scene == null:
				_request_resource(path, "PackedScene")
		_cover(path, backward, _generation)
	else:
		_hide_curtain()
		# Сцену меняем не посреди обработки нажатия, а после
		_swap.call_deferred(path, kind, backward, _generation)


## Шторка или сдвиг: шторка, если идём в уровень или уходим с него
func _kind_for(path: String) -> Kind:
	var from_level: bool = _is_level(get_tree().current_scene)
	return Kind.CURTAIN if from_level or _is_level_path(path) else Kind.SCREEN


func _is_level_path(path: String) -> bool:
	return path.begins_with(LEVELS_DIR) or path.get_extension().to_lower() == "json"


## Сцена — уровень: у корня есть источник уровня (level_path, см. level.gd)
func _is_level(scene: Node) -> bool:
	return scene != null and scene.get("level_path") is String


## Откуда загружена сцена: у уровня — его источник (level_path), у экрана — путь сцены
func _source_path(scene: Node) -> String:
	if _is_level(scene) and scene.get("level_path") != "":
		return scene.get("level_path")
	return scene.scene_file_path


func _update_stack(path: String) -> void:
	var index: int = _stack.find(path)
	if index >= 0:
		_stack.resize(index + 1)
	elif path == MAIN_MENU:
		_stack = PackedStringArray([path])
	elif not _is_level_path(path):
		_stack.append(path)
		if _stack.size() > STACK_LIMIT:
			_stack.remove_at(1)


# ---------- Смена сцены ----------

func _swap(path: String, kind: Kind, backward: bool, generation: int) -> void:
	if generation != _generation:
		return
	if _is_level_path(path):
		AuroraPerformance.level_loading(path)
	var scene_path: String = path
	if path.get_extension().to_lower() == "json":
		if not LevelEditorRuntime.prepare_runtime(path):
			push_error("UiRouter: не удалось подготовить JSON-уровень " + path)
			get_tree().paused = false
			_hide_curtain()
			_busy = false
			return
		scene_path = JSON_LEVEL_HOST
	var packed: PackedScene
	if scene_path == _transition_path:
		while scene_path in _stage_requests:
			_collect_stage(scene_path)
			if scene_path not in _stage_requests:
				break
			await get_tree().process_frame
			if generation != _generation:
				return
		packed = _transition_scene
		_transition_scene = null
		_transition_path = ""
	if _stage_owner == get_tree().current_scene and _stage_path == scene_path:
		var prepared := take_stage(get_tree().current_scene, scene_path) as PackedScene
		if packed == null:
			packed = prepared
	if packed == null:
		_probe_transition("sync_load_start", scene_path)
		packed = load(scene_path)
	if packed == null:
		push_error("UiRouter: не удалось загрузить сцену " + scene_path)
		get_tree().paused = false
		_hide_curtain()
		_clear_splash_handoff()
		_busy = false
		return
	_probe_transition("packed_ready", scene_path)
	if kind == Kind.SCREEN and not instant and not _splash_handoff_active:
		_take_snapshot()
	var old: Node = get_tree().current_scene
	if _splash_handoff_active and not instant:
		# Старую сцену дерево убирает сразу, а новую добавляет в конце кадра.
		_splash_background.reparent(_splash_backdrop, false)
		_splash_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Под шторкой и новая сцена стоит, пока шторка не поднимется: таймер уровня и физика
	# пойдут ровно тогда, когда игрок их видит
	get_tree().paused = kind == Kind.CURTAIN and not instant
	var diagnose := not transition_probe.get_connections().is_empty()
	var old_ref: WeakRef = weakref(old) if diagnose and is_instance_valid(old) else null
	_probe_transition("change_scene_start", scene_path)
	var result: Error = get_tree().change_scene_to_packed(packed)
	_probe_transition("change_scene_returned", scene_path)
	if result != OK:
		push_error("UiRouter: не удалось открыть сцену %s (%s)" % [scene_path, error_string(result)])
		if is_instance_valid(old) and _splash_handoff_active and not instant:
			_attach_splash_background(old)
		_clear_splash_handoff()
		_hide_curtain()
		get_tree().paused = false
		_busy = false
		return
	if _splash_handoff_active and not instant:
		_splash_title.show()
	# Новая сцена встаёт в дерево в конце кадра
	while get_tree().current_scene == old or get_tree().current_scene == null:
		await get_tree().process_frame
		if generation != _generation:
			return
	if diagnose:
		_probe_transition("new_scene_attached", scene_path)
		_probe_transition("old_scene_freed" if old_ref == null or old_ref.get_ref() == null
			else "old_scene_alive", scene_path)
	if _splash_handoff_active and path == MAIN_MENU and not instant:
		_animate_splash_handoff(path, generation)
	elif instant or kind == Kind.SEAMLESS:
		if _splash_handoff_active:
			_clear_splash_handoff()
			var scene: Node = get_tree().current_scene
			if scene != null and scene.has_method("finish_splash_menu_entrance"):
				scene.call("finish_splash_menu_entrance")
		_finish(path)
	elif kind == Kind.CURTAIN:
		_reveal(path, generation)
	else:
		_slide_in(path, backward, generation)


## Заголовок заставки поднимается на место логотипа; затем меню появляется снизу.
func _probe_transition(phase: String, path: String) -> void:
	if not transition_probe.get_connections().is_empty():
		transition_probe.emit(phase, path, Time.get_ticks_usec())


func _animate_splash_handoff(path: String, generation: int) -> void:
	var scene: Node = get_tree().current_scene
	_attach_splash_background(scene)
	var logo: Control = scene.get_node_or_null("%Logo") as Control
	if logo == null or _splash_title == null:
		_clear_splash_handoff()
		_finish(path)
		return
	await get_tree().process_frame
	if generation != _generation or not is_instance_valid(logo) or not is_instance_valid(_splash_title):
		return
	var target: Rect2 = logo.get_global_rect()
	_screen_tween = _new_tween(_screen_tween)
	var move_time: float = UiMotion.motion_time(UiTokens.DURATION_TRANSITION)
	UiMotion.ease_property(_screen_tween, _splash_title, ^"position", target.position, move_time,
			UiTokens.EASE_APPEAR)
	UiMotion.ease_property(_screen_tween.parallel(), _splash_title, ^"scale",
			target.size / _splash_title.size, move_time, UiTokens.EASE_APPEAR)
	_screen_tween.tween_callback(_finish_splash_title.bind(path, generation, logo))


func _attach_splash_background(scene: Node) -> void:
	var background: Node = scene.get_node_or_null("Background")
	if background != null:
		background.queue_free()
		scene.remove_child(background)
	_splash_background.reparent(scene, false)
	scene.move_child(_splash_background, 0)
	_splash_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splash_background = null


func _finish_splash_title(path: String, generation: int, logo: Control) -> void:
	if generation != _generation:
		return
	_clear_splash_handoff()
	if is_instance_valid(logo):
		logo.modulate.a = 1.0
	var scene: Node = get_tree().current_scene
	if scene != null and scene.has_method("begin_splash_menu_entrance"):
		scene.call("begin_splash_menu_entrance")
	_finish(path)


func _clear_splash_handoff() -> void:
	if is_instance_valid(_splash_title):
		_splash_title.hide()
		_splash_title.queue_free()
	_splash_title = null
	if is_instance_valid(_splash_background) and _splash_background.get_parent() == _splash_backdrop:
		_splash_background.hide()
		_splash_background.queue_free()
	_splash_background = null
	_splash_intro_pending = false
	_splash_handoff_active = false


func _finish(path: String) -> void:
	_snapshot.visible = false
	_snapshot.texture = null
	_busy = false
	transition_finished.emit(path)


# ---------- Экран → экран: снимок и сдвиг ----------

## Снимок того, что сейчас на экране (без окна — headless — снимка нет, новый просто проявится)
func _take_snapshot() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	_snapshot.texture = ImageTexture.create_from_image(image)
	_snapshot.position = Vector2.ZERO
	_snapshot.modulate.a = 1.0
	_snapshot.visible = true


func _slide_in(path: String, backward: bool, generation: int) -> void:
	var scene: Control = get_tree().current_scene as Control
	var width: float = get_viewport().get_visible_rect().size.x
	var shift: float = 0.0 if UiMotion.reduced() else UiTokens.SCREEN_SHIFT * width
	if backward:
		shift = -shift
	_screen_tween = _new_tween(_screen_tween)
	_screen_tween.set_parallel(true)
	var appear: float = UiMotion.fade_time(UiTokens.DURATION_SMOOTH)
	var move: float = UiMotion.motion_time(UiTokens.DURATION_SMOOTH)
	if _snapshot.visible:
		# Старый экран уходит в сторону и гаснет поверх нового. Новый стоит на месте:
		# сдвинь его — у края открылась бы полоса пустого фона
		UiMotion.ease_property(_screen_tween, _snapshot, ^"position:x", -shift, move, UiTokens.EASE_APPEAR)
		UiMotion.ease_property(_screen_tween, _snapshot, ^"modulate:a", 0.0, appear, UiTokens.EASE_APPEAR)
	elif scene != null:
		# Снимка нет (без окна): новый экран сам въезжает и проявляется
		scene.position.x = shift
		scene.modulate.a = 0.0
		UiMotion.ease_property(_screen_tween, scene, ^"position:x", 0.0, move, UiTokens.EASE_APPEAR)
		UiMotion.ease_property(_screen_tween, scene, ^"modulate:a", 1.0, appear, UiTokens.EASE_APPEAR)
	_screen_tween.chain().tween_callback(_on_motion_done.bind(path, generation))


## Прервали сдвиг — сразу в конечное состояние: экран на месте, снимка нет
func _finish_screen_motion() -> void:
	if _screen_tween != null and _screen_tween.is_valid():
		_screen_tween.kill()
	var scene: Control = get_tree().current_scene as Control
	if scene != null:
		scene.position.x = 0.0
		scene.modulate.a = 1.0
	_snapshot.visible = false
	_snapshot.texture = null


# ---------- Шторка ----------

func _build_curtain() -> void:
	_curtain = PanelContainer.new()
	_curtain.name = "Curtain"
	_curtain.theme = GAME_THEME
	_curtain.theme_type_variation = &"PanelCurtain"
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Пока шторка видна, касания до сцены под ней не доходят
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.visible = false
	_layer.add_child(_curtain)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_curtain.add_child(column)
	_curtain_title = Label.new()
	_curtain_title.name = "Title"
	_curtain_title.theme_type_variation = &"LabelDisplay"
	_curtain_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_curtain_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_curtain_title)
	_curtain_district = Label.new()
	_curtain_district.name = "District"
	_curtain_district.theme_type_variation = &"LabelBold"
	_curtain_district.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_curtain_district)


## Опустить шторку (с того места, где она сейчас), потом сменить сцену
func _cover(path: String, backward: bool, generation: int) -> void:
	var index: int = Levels.find(path)
	if index >= 0:
		_curtain_title.text = Levels.LIST[index]["title"]
		_curtain_district.text = Levels.LIST[index]["district"]
		if _curtain_title.text.begins_with(_curtain_district.text + " · "):
			_curtain_district.text = ""
	else:
		var meta: Dictionary = _json_level_meta(path) if path.get_extension().to_lower() == "json" else {}
		_curtain_title.text = str(meta.get("title", Levels.archived_title(path)))
		var district: String = str(meta.get("district", ""))
		_curtain_district.text = str(ShopCatalog.find(district).get("name", district))
	_curtain_title.add_theme_font_size_override(&"font_size", UiTokens.FONT_SUBTITLE \
			if _curtain_title.text.contains(" · ") else UiTokens.FONT_TITLE)
	# Старая сцена замирает под шторкой: герой не получит урон, кнопки не нажмутся дважды
	get_tree().paused = true
	var was_hidden: bool = not _curtain.visible
	if was_hidden:
		_curtain.position.y = -_curtain.size.y
		_curtain.modulate.a = 1.0
		_curtain.visible = true
	_curtain_tween = _new_tween(_curtain_tween)
	if UiMotion.reduced():
		# Не опускается, а проявляется на месте
		_curtain.position.y = 0.0
		if was_hidden:
			_curtain.modulate.a = 0.0
		UiMotion.ease_property(_curtain_tween, _curtain, ^"modulate:a", 1.0,
				UiMotion.fade_time(UiTokens.CURTAIN_COVER), UiTokens.EASE_APPEAR)
	else:
		_curtain.modulate.a = 1.0
		UiMotion.ease_property(_curtain_tween, _curtain, ^"position:y", 0.0, UiTokens.CURTAIN_COVER,
				UiTokens.EASE_APPEAR)
	_curtain_tween.tween_callback(_swap.bind(path, Kind.CURTAIN, backward, generation))


func _json_level_meta(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or not parsed.get("meta", {}) is Dictionary:
		return {}
	return parsed["meta"]


## Поднять шторку над новой сценой
func _reveal(path: String, generation: int) -> void:
	_curtain_tween = _new_tween(_curtain_tween)
	if UiMotion.reduced():
		UiMotion.ease_property(_curtain_tween, _curtain, ^"modulate:a", 0.0,
				UiMotion.fade_time(UiTokens.CURTAIN_REVEAL), UiTokens.EASE_LEAVE)
	else:
		UiMotion.ease_property(_curtain_tween, _curtain, ^"position:y", -_curtain.size.y,
				UiTokens.CURTAIN_REVEAL, UiTokens.EASE_LEAVE)
	_curtain_tween.tween_callback(_on_curtain_lifted.bind(path, generation))


func _hide_curtain() -> void:
	if _curtain_tween != null and _curtain_tween.is_valid():
		_curtain_tween.kill()
	if _curtain.visible:
		get_tree().paused = false
	_curtain.visible = false


func _on_curtain_lifted(path: String, generation: int) -> void:
	_curtain.visible = false
	get_tree().paused = false
	_on_motion_done(path, generation)


func _on_motion_done(path: String, generation: int) -> void:
	if generation == _generation:
		_finish(path)


## Твин роутера: идёт на паузе и не ускоряется вместе с игрой (Engine.time_scale)
func _new_tween(old: Tween) -> Tween:
	var tween: Tween = UiMotion.restart(self, old)
	tween.set_ignore_time_scale(true)
	return tween
