extends Node

## Mirrors the gameplay canvas into a smaller render target. Physics, camera,
## scene paths and input stay in the Window with the full-resolution UI.
const WORLD_LAYER: int = 1 << 19
const COMPOSITE_SHADER: Shader = preload("res://levels/template/world_composite.gdshader")

var world: Node2D
var sky: CanvasLayer
var factor: float
var viewport: SubViewport
var _window: Viewport
var _original_mask: int
var _original_layer: int
var _layer: CanvasLayer


func _ready() -> void:
	_window = world.get_viewport()
	_original_mask = _window.canvas_cull_mask
	_original_layer = world.visibility_layer

	viewport = SubViewport.new()
	viewport.name = "WorldTarget"
	viewport.world_2d = _window.find_world_2d()
	viewport.disable_3d = true
	viewport.gui_disable_input = true
	viewport.size_2d_override_stretch = true
	viewport.canvas_item_default_texture_filter = _window.canvas_item_default_texture_filter
	viewport.snap_2d_transforms_to_pixel = _window.snap_2d_transforms_to_pixel
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)

	_layer = CanvasLayer.new()
	_layer.layer = 0
	add_child(_layer)
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.texture = viewport.get_texture()
	var composite := ShaderMaterial.new()
	composite.shader = COMPOSITE_SHADER
	picture.material = composite
	_layer.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_window.size_changed.connect(_resize)
	Settings.graphics_changed.connect(_apply_profile)
	_apply_profile()


func _apply_profile() -> void:
	factor = AuroraPerformance.FACTORS[AuroraPerformance.world_profile]
	var scaled: bool = factor < 1.0
	_layer.visible = scaled
	world.visibility_layer = WORLD_LAYER if scaled else _original_layer
	_window.canvas_cull_mask = _original_mask & ~WORLD_LAYER if scaled else _original_mask
	sky.custom_viewport = viewport if scaled else _window
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if scaled else SubViewport.UPDATE_DISABLED
	if scaled:
		_resize()
		_sync_camera()
		if not RenderingServer.frame_pre_draw.is_connected(_sync_camera):
			RenderingServer.frame_pre_draw.connect(_sync_camera)
	elif RenderingServer.frame_pre_draw.is_connected(_sync_camera):
		RenderingServer.frame_pre_draw.disconnect(_sync_camera)
		viewport.size = Vector2i(2, 2)


func _resize() -> void:
	if factor >= 1.0:
		return
	# In canvas_items mode ViewportTexture.get_size() on Window includes the
	# stretch factor a second time in Godot 4.4.
	var logical: Vector2 = _window.get_visible_rect().size
	var pixels: Vector2 = Vector2((_window as Window).size) if _window is Window \
			else logical * _window.get_stretch_transform().get_scale()
	viewport.size = Vector2i((pixels * factor).round()).max(Vector2i(2, 2))
	viewport.size_2d_override = Vector2i(logical)


func _sync_camera() -> void:
	if viewport.canvas_transform != _window.canvas_transform:
		viewport.canvas_transform = _window.canvas_transform
	if viewport.global_canvas_transform != _window.global_canvas_transform:
		viewport.global_canvas_transform = _window.global_canvas_transform


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_sync_camera):
		RenderingServer.frame_pre_draw.disconnect(_sync_camera)
	_window.size_changed.disconnect(_resize)
	if sky.is_inside_tree():
		sky.custom_viewport = _window
	_window.canvas_cull_mask = _original_mask
	world.visibility_layer = _original_layer
