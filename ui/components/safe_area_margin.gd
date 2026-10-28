class_name SafeAreaMargin
extends RefCounted

## Применить safe-area к MarginContainer, сохранив его исходные offsets.
## Вызывать повторно при изменении размера viewport; фон не оборачивать.

const BASE_OFFSETS_META: StringName = &"safe_area_base_offsets"


## Прибавить системные отступы к исходным offsets контейнера
static func apply(container: MarginContainer, viewport: Viewport = null) -> void:
	if container == null:
		return
	var active_viewport: Viewport = viewport if viewport != null else container.get_viewport()
	apply_insets(container, SafeArea.viewport_insets(active_viewport))


## Применить заданные логические отступы без повторного накопления offsets
static func apply_insets(container: MarginContainer, insets: Vector4) -> void:
	if container == null:
		return
	if not container.has_meta(BASE_OFFSETS_META):
		container.set_meta(BASE_OFFSETS_META, Vector4(container.offset_left, container.offset_top,
				container.offset_right, container.offset_bottom))
	var base: Vector4 = container.get_meta(BASE_OFFSETS_META)
	container.offset_left = base.x + insets.x
	container.offset_top = base.y + insets.y
	container.offset_right = base.z - insets.z
	container.offset_bottom = base.w - insets.w
