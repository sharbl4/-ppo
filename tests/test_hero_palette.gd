extends "res://tools/generators/make_hero_sprites.gd"

## Регрессия палитры: детали с одинаковым RGB перекрашиваются независимо.
## Наследуем генератор, но заменяем запуск: PNG в ассеты не записываются.
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
var user_dir: RefCounted
var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, claim: String) -> void:
	print("ок: " if ok else "ПРОВАЛ: ", claim)
	failures += int(not ok)


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	for skin_name: String in SKINS:
		skin = SKINS[skin_name]
		var colors: Dictionary = skin.get("colors", {})
		var sample: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		var index: int = 0
		for role: StringName in PALETTE:
			draw_rects(sample, [[index, 0, 1, 1, role]], Vector2i.ZERO)
			var expected: Color = colors.get(role, PALETTE[role])
			check(sample.get_pixel(index, 0).to_rgba32() == expected.to_rgba32(),
				"%s: цвет детали %s" % [skin_name, role])
			index += 1
		var animations: Array = [idle_frames(), run_frames(), jump_frames(), fall_frames(), glide_frames(), hurt_frames()]
		for frames: Array in animations:
			for frame: Image in frames:
				check(frame.get_size() == Vector2i(SIZE, SIZE) and frame.get_pixel(0, 0).a == 0,
					"%s: размер кадра и прозрачный фон" % skin_name)
	skin = SKINS["morzh"]
	var winter: Image = draw_hero({})
	check(winter.get_pixel(14, 18).to_rgba32() == T.DISABLED.to_rgba32()
		and winter.get_pixel(11, 23).to_rgba32() == T.BORDER.to_rgba32(),
		"швы и низ зимней куртки различаются при общем исходном RED_DARK")
	skin = SKINS["snegir"]
	var red: Image = draw_hero({})
	check(red.get_pixel(15, 4).to_rgba32() == T.GRAPHITE_LIGHT.to_rgba32()
		and red.get_pixel(18, 17).to_rgba32() == T.SNOW_SILVER.to_rgba32()
		and red.get_pixel(17, 30).to_rgba32() == T.SNOW_SILVER.to_rgba32(),
		"помпон перекрашен отдельно от молнии и белого кроссовка")
	check(red.get_pixel(11, 26).to_rgba32() == T.BLUE_DARK.to_rgba32(),
		"перекраска тени шапки не меняет джинсы")
	user_dir.cleanup()
	quit(int(failures > 0))
