extends RefCounted

## Static paint and stickers above the baked or live scenery.
const PAINT := preload("res://assets/sprites/jvcr/paint.png")
const BRICK := preload("res://assets/sprites/jvcr/paint-brick.png")
const JV := preload("res://assets/sprites/jvcr/paint-jv.png")
const CR := preload("res://assets/sprites/jvcr/paint-cr.png")
const TAG := preload("res://assets/sprites/jvcr/sticker-tag.png")
const SQUARE := preload("res://assets/sprites/jvcr/sticker-square.png")
const OMSK := preload("res://assets/sprites/jvcr/sticker-omsk.png")
const PIN := preload("res://assets/sprites/jvcr/sticker-pin.png")

const CHKALOVSK := {
	&"COURT": [[BRICK, Rect2(221, 251, 80, 21)], [SQUARE, Rect2(193, 253, 13, 13)]],
	&"KOSMOS": [[TAG, Rect2(424, 224, 52, 24)]],
	&"GARAGES": [[JV, Rect2(511, 237, 29, 29)], [CR, Rect2(549, 237, 34, 30)],
			[PIN, Rect2(611, 247, 13, 12)]],
	&"PRIVATE": [[PAINT, Rect2(454, 244, 83, 28)], [PIN, Rect2(540, 256, 12, 11)]],
	&"VALYA": [[TAG, Rect2(491, 245, 56, 27)], [PIN, Rect2(552, 251, 14, 13)]],
	&"STOP": [[TAG, Rect2(459, 237, 48, 23)], [OMSK, Rect2(456, 263, 48, 10)]],
	&"LETOV": [[SQUARE, Rect2(486, 247, 16, 16)]],
	&"DEAD_END": [[JV, Rect2(153, 231, 28, 28)], [CR, Rect2(191, 231, 32, 28)]],
	&"PASSAGE0": [[TAG, Rect2(487, 249, 43, 20)], [PIN, Rect2(537, 255, 13, 12)]],
	&"PASSAGE1": [[JV, Rect2(37, 185, 45, 39)], [CR, Rect2(96, 185, 49, 39)]],
	&"PASSAGE2": [[PAINT, Rect2(181, 166, 102, 27)]],
	&"PASSAGE3": [[TAG, Rect2(549, 255, 44, 21)]],
	&"PASSAGE4": [[PAINT, Rect2(662, 247, 62, 23)], [PIN, Rect2(723, 267, 10, 9)]],
}

const NEFTYANIKI := {
	&"REFINERY": [[TAG, Rect2(585, 235, 45, 22)]],
	&"NEFTE": [[PAINT, Rect2(662, 219, 72, 23)]],
	&"APRIL": [[TAG, Rect2(445, 239, 49, 24)]],
	&"KHIMIK": [[TAG, Rect2(769, 205, 43, 20)]],
	&"KOROLEV": [[TAG, Rect2(689, 232, 41, 19)]],
	&"ZAOZERNAYA": [[TAG, Rect2(561, 232, 43, 20)]],
	&"CROSSING": [[BRICK, Rect2(210, 214, 63, 18)]],
	&"TELECENTER": [[PAINT, Rect2(245, 176, 79, 17)]],
	&"MIRA": [[TAG, Rect2(355, 233, 51, 23)], [PIN, Rect2(411, 231, 12, 11)]],
	&"MIRA_GLIDE": [[BRICK, Rect2(242, 226, 72, 13)]],
	&"MIRA_FLIGHT": [[BRICK, Rect2(201, 223, 76, 18)]],
	&"SIBADI": [[SQUARE, Rect2(260, 228, 15, 15)], [OMSK, Rect2(278, 232, 49, 10)]],
	&"FOOD": [[TAG, Rect2(122, 192, 29, 16)]],
	&"MED": [[BRICK, Rect2(160, 232, 83, 15)]],
	&"TERMINAL": [[BRICK, Rect2(559, 175, 100, 35)], [PIN, Rect2(542, 207, 12, 11)]],
	&"CAMPUS": [[TAG, Rect2(358, 177, 36, 18)], [SQUARE, Rect2(373, 195, 15, 15)]],
	&"COURT": [[TAG, Rect2(712, 187, 37, 18)]],
}

const KIROVSK := {
	&"BRIDGE": [[TAG, Rect2(3245, 253, 44, 21)]],
	&"KIROVSK": [[TAG, Rect2(203, 232, 38, 17)],
			[JV, Rect2(1100, 234, 34, 19)], [CR, Rect2(1137, 234, 39, 19)],
			[OMSK, Rect2(3560, 245, 47, 10)],
			[JV, Rect2(3628, 235, 29, 32)], [CR, Rect2(3667, 235, 43, 34)],
			[SQUARE, Rect2(3714, 245, 13, 13)]],
}

const OMGTU_EXIT := {&"PORCH": [[TAG, Rect2(452, 226, 51, 23)], [PIN, Rect2(508, 231, 14, 13)]]}

const SECTIONS := {
	Levels.CHAPTER_ONE: CHKALOVSK,
	Levels.CHAPTER_TWO: NEFTYANIKI,
	Levels.CHAPTER_THREE: OMGTU_EXIT,
	Levels.CHAPTER_FOUR: OMGTU_EXIT,
	Levels.CHAPTER_FIVE: KIROVSK,
}


static func place_on(scenery: Node2D, chapter: String, section: StringName) -> void:
	var previous := scenery.get_node_or_null(^"JvcrDecals")
	if previous != null:
		scenery.remove_child(previous)
		previous.queue_free()
	var placements: Array = SECTIONS.get(chapter, {}).get(section, [])
	if placements.is_empty():
		return
	var layer := Node2D.new()
	layer.name = "JvcrDecals"
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scenery.add_child(layer)
	for placement: Array in placements:
		var texture: Texture2D = placement[0]
		var bounds: Rect2 = placement[1]
		var decal := Sprite2D.new()
		decal.texture = texture
		decal.centered = false
		decal.position = bounds.position
		decal.scale = bounds.size / texture.get_size()
		if texture in [PAINT, BRICK, JV, CR]:
			# Keep seams and shaded mortar visible through the paint.
			decal.modulate = Color(0.93, 0.95, 0.96, 0.85)
		if chapter == Levels.CHAPTER_FIVE:
			decal.modulate *= Color(0.83, 0.86, 0.92, 1.0)
		layer.add_child(decal)
