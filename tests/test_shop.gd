extends SceneTree

## Тест магазина: каталог, покупка и списание, нехватка жетонов, повторная покупка,
## скин на уровне, старое сохранение без покупок, сброс прогресса, экран магазина. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_shop.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): каталог — через load().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const LEVEL: String = "res://levels/sandbox/level_sandbox.tscn"
const TOKEN_SCENE: String = "res://objects/pickups/token.tscn"
const SHOP_SCENE: String = "res://ui/menus/shop.tscn"
const SHEETS: Array[String] = ["idle", "run", "jump", "fall", "glide", "hurt"]
const COLLAB: Array[String] = ["jvcr_black", "jvcr_ice", "jvcr_violet", "ppo_jvcr_black", "ppo_jvcr_garage"]
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var catalog: GDScript
var levels: GDScript
var save_store: Node
var progress: Node
var settings: Node
var tokens: GDScript
var sounds: Array[StringName] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	save_file = user_dir.path("save.json")
	catalog = load("res://core/shop_catalog.gd")
	levels = load("res://core/levels.gd")
	save_store = root.get_node("SaveStore")
	progress = root.get_node("Progress")
	settings = root.get_node("Settings")
	tokens = load("res://ui/design/tokens.gd")
	root.get_node("Sfx").played.connect(func(id: StringName) -> void: sounds.append(id))
	save_store.save_path = save_file
	clean()
	save_store.reload()

	test_catalog()
	test_prices()
	test_buy()
	test_not_enough()
	test_repeat()
	test_write_failure()
	test_equip()
	await test_level_skin()
	await test_collab_skins()
	test_old_save()
	test_reset()
	await test_screen()

	clean()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func clean() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(save_file + suffix)


func write_save(data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(save_file, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func fresh(wallet: int) -> void:
	progress.reset()
	progress.wallet_tokens = wallet


func test_catalog() -> void:
	print("Каталог")
	var ids: Dictionary = {}
	var main_paths: Array = []
	for level: Dictionary in levels.LIST:
		if level["kind"] == "main":
			main_paths.append(level["path"])
	for item: Dictionary in catalog.ITEMS:
		check(not ids.has(item["id"]), "id без повторов: " + item["id"])
		ids[item["id"]] = true
		check(item["type"] in [catalog.SKIN, catalog.LOCATION, catalog.BONUS_LEVEL], "вид товара: " + item["id"])
		check(item.has("name") and item.has("price") and item.has("preview") and item.has("unlocks"),
				"все поля: " + item["id"])
		check(not item["unlocks"] in main_paths, "основной уровень не продаётся: " + item["id"])
		check(catalog.preview_texture(item) != null, "превью есть: " + item["id"])
		if item["type"] == catalog.SKIN:
			for sheet: String in SHEETS:
				check(ResourceLoader.exists(item["unlocks"] + sheet + ".png"),
						"кадры %s: %s" % [item["id"], sheet])
	var default: Dictionary = catalog.find(catalog.DEFAULT_SKIN)
	check(default["name"] == "Студент" and default["price"] == 0, "«Студент» бесплатный")
	check(catalog.find("central")["price"] == 0 and not catalog.find("central").get("soon", false),
			"«Центральный» открыт")
	for id: String in ["soviet", "kirov"]:
		check(not catalog.find(id).get("soon", false) and catalog.find(id)["price"] > 0,
				"локация редактора доступна для покупки: " + id)
	check(catalog.find("metro").get("soon", false), "бонусный уровень ещё скоро")
	check(catalog.items_of(catalog.SKIN).size() == 10, "пять исходных скинов и пять скинов JVCR")


# Первый платный скин — за 2–3 забега по песочнице, следующие дороже
func test_prices() -> void:
	print("Цены")
	var level: Node = load(LEVEL).instantiate()
	var per_run: int = 0
	for node: Node in level.find_children("*", "", true, false):
		if node.scene_file_path == TOKEN_SCENE:
			per_run += node.value
	level.free()
	print("  жетонов в песочнице: ", per_run)
	var skins: Array[Dictionary] = catalog.items_of(catalog.SKIN)
	var first: int = skins[1]["price"]
	check(first >= per_run * 2 and first <= per_run * 3, "первый скин — 2–3 забега (%d)" % first)
	for i: int in range(2, skins.size()):
		var item: Dictionary = skins[i]
		check(item["price"] in [15, 25, 40, 60], "существующая ступень цены: " + item["id"])


func test_buy() -> void:
	print("Покупка")
	fresh(20)
	check(progress.can_buy("snegir"), "жетонов хватает")
	check(progress.buy("snegir"), "куплено")
	check(progress.wallet_tokens == 5, "списано 15")
	check(progress.is_owned("snegir"), "скин в покупках")
	save_store.reload()
	check(progress.is_owned("snegir") and progress.wallet_tokens == 5, "после перезапуска — тоже")


func test_not_enough() -> void:
	print("Не хватает жетонов")
	fresh(5)
	check(not progress.can_buy("partizan"), "купить нельзя")
	check(not progress.buy("partizan"), "покупка не прошла")
	check(progress.wallet_tokens == 5 and not progress.is_owned("partizan"), "кошелёк не тронут")


func test_repeat() -> void:
	print("Повторная покупка")
	fresh(40)
	progress.buy("snegir")
	check(not progress.buy("snegir"), "второй раз не покупается")
	check(progress.wallet_tokens == 25, "второй раз не списано")
	check(not progress.buy(catalog.DEFAULT_SKIN), "бесплатный не покупается")
	progress.wallet_tokens = 1000
	check(not progress.buy("soviet") and not progress.is_owned("soviet"), "округ не продаётся")
	check(not progress.buy("nothing"), "несуществующий товар не покупается")
	check(progress.wallet_tokens == 1000, "жетоны за округ не списаны")


func test_write_failure() -> void:
	fresh(40)
	check(progress.buy("snegir"), "покупка для проверки сбоя сохранена")
	var old_path: String = save_store.save_path
	var blocked_path: String = old_path + ".blocked"
	DirAccess.make_dir_absolute(blocked_path)
	save_store.save_path = blocked_path
	check(not progress.buy("partizan") and progress.wallet_tokens == 25
			and not progress.is_owned("partizan"), "сбой записи не списывает жетоны")
	check(not progress.equip_skin("snegir") and progress.equipped_skin == catalog.DEFAULT_SKIN,
			"сбой записи сохраняет прежний скин")
	check(not FileAccess.file_exists(blocked_path + ".tmp"), "неудачная запись не оставляет покупку для восстановления")
	DirAccess.remove_absolute(blocked_path)
	save_store.save_path = old_path
	save_store.reload()
	check(progress.wallet_tokens == 25 and progress.is_owned("snegir")
			and not progress.is_owned("partizan"), "исходное сохранение не изменилось")


func test_equip() -> void:
	print("Надеть скин")
	fresh(20)
	check(progress.equipped_skin == catalog.DEFAULT_SKIN, "по умолчанию — «Студент»")
	check(not progress.equip_skin("partizan"), "не купленный не надевается")
	check(not progress.equip_skin("central"), "округ — не скин")
	progress.buy("snegir")
	check(progress.equip_skin("snegir") and progress.equipped_skin == "snegir", "купленный надет")
	save_store.reload()
	check(progress.equipped_skin == "snegir", "после перезапуска — тоже")


func test_level_skin() -> void:
	print("Скин на уровне")
	for skin: String in [catalog.DEFAULT_SKIN, "snegir"]:
		fresh(20)
		if skin != catalog.DEFAULT_SKIN:
			progress.buy(skin)
			progress.equip_skin(skin)
		var level: Node = load(LEVEL).instantiate()
		root.add_child(level)
		await process_frame
		var sprite: AnimatedSprite2D = level.find_child("Player", true, false).get_node("Body/Pose/Sprite")
		var ok: bool = true
		for anim: StringName in sprite.sprite_frames.get_animation_names():
			for i: int in sprite.sprite_frames.get_frame_count(anim):
				var atlas: Texture2D = sprite.sprite_frames.get_frame_texture(anim, i).atlas
				ok = ok and atlas.resource_path == catalog.skin_dir(skin) + anim + ".png"
		check(ok, "все кадры героя — из папки " + skin)
		check(sprite.is_playing(), "анимация идёт")
		level.free()
		await process_frame


func test_collab_skins() -> void:
	fresh(200)
	check(progress.buy("snegir") and progress.equip_skin("snegir"), "исходная покупка для миграции")
	for id: String in COLLAB:
		var price: int = catalog.find(id)["price"]
		var before: int = progress.wallet_tokens
		check(progress.buy(id) and progress.equip_skin(id), "куплен и экипирован " + id)
		save_store.reload()
		check(progress.equipped_skin == id and progress.is_owned("snegir"), "покупки и выбор загружены")
		check(not progress.buy(id) and progress.wallet_tokens == before - price, "однократное списание")
		var level: Node = load(levels.CHAPTER_FOUR).instantiate()
		root.add_child(level)
		await process_frame
		var body: Node2D = level.player.get_node("Body")
		var pose: Node = body.get_node("Pose")
		var sprite: AnimatedSprite2D = pose.get_node("Sprite")
		for animation: StringName in [&"idle", &"run", &"jump", &"fall", &"glide", &"hurt", &"crouch"]:
			var right: AtlasTexture = pose.frame_texture(animation, 1.0)
			var left: AtlasTexture = pose.frame_texture(animation, -1.0)
			var filename: String = catalog.skin_dir(id) + String(animation) + ".png"
			check(right != null and left != null and right.atlas.resource_path == filename
					and left.atlas == right.atlas and left.region.position.y == 32.0,
					"%s · %s в обе стороны" % [id, animation])
		check(not level.find_children("JvcrDecals", "", true, false).is_empty(),
				"крыльцо ОмГТУ остаётся в Нефтяниках при смене главы")
		level._set_place(level.Place.EAST, 320)
		check(level.find_children("JvcrDecals", "", true, false).is_empty(),
				"после переезда на Любинский декор скрыт")
		pose.play(&"run")
		sprite.set_frame_and_progress(2, 0.4)
		body.scale.x = -1.0
		pose.play(&"run")
		check(sprite.animation == &"run_left" and sprite.frame == 2
				and is_equal_approx(sprite.frame_progress, 0.4), "поворот сохраняет фазу бега")
		pose.play(&"jump")
		check(sprite.animation == &"jump_left", "переход из бега в прыжок")
		level.free()
		await process_frame


func test_old_save() -> void:
	print("Старое сохранение без покупок")
	write_save({"wallet_tokens": 7})
	save_store.reload()
	check(progress.purchases.is_empty() and progress.wallet_tokens == 7, "покупок нет, кошелёк на месте")
	check(progress.equipped_skin == catalog.DEFAULT_SKIN, "надет «Студент»")
	check(progress.is_owned(catalog.DEFAULT_SKIN) and progress.is_owned("central"), "бесплатное — есть")
	write_save({"version": 3, "skin": "chetkiy"})
	save_store.reload()
	check(progress.equipped_skin == catalog.DEFAULT_SKIN, "не купленный скин из файла не надевается")
	write_save({"version": 3, "skin": 5, "purchases": "сломано"})
	save_store.reload()
	check(progress.equipped_skin == catalog.DEFAULT_SKIN and progress.purchases.is_empty(),
			"испорченные поля — по умолчанию")


func test_reset() -> void:
	print("Сброс прогресса")
	fresh(100)
	progress.buy("snegir")
	progress.buy("partizan")
	progress.equip_skin("partizan")
	progress.reset()
	check(progress.purchases.is_empty() and progress.equipped_skin == catalog.DEFAULT_SKIN,
			"покупки стёрты, надет «Студент»")
	save_store.reload()
	check(progress.purchases.is_empty() and progress.equipped_skin == catalog.DEFAULT_SKIN, "и на диске тоже")


func test_screen() -> void:
	print("Экран магазина")
	fresh(20)
	var shop: Control = load(SHOP_SCENE).instantiate()
	root.add_child(shop)
	await process_frame
	var pages: Control = shop.get_node("%Pages")
	check(pages.get_child_count() == 1 and pages.has_node("Skins"), "в магазине только скины")
	var cards: Node = pages.get_node("Skins/Scroll/Cards")
	check(cards.get_child_count() == catalog.items_of(catalog.SKIN).size(), "на экране весь каталог скинов")
	var collab_preview: Control = shop.preview_of("jvcr_black")
	var collab_card: Control = shop.card_of("jvcr_black")
	for child_name: String in ["Price", "Button"]:
		var element: Control = collab_card.find_child(child_name, true, false)
		check(not collab_preview.get_global_rect().intersects(element.get_global_rect()),
			"превью JVCR не перекрывает " + child_name)
	check(not cards.has_node("Soviet") and not cards.has_node("Metro"), "округов и уровней нет")
	check(shop.get_node("%Wallet").get_text() == "20", "кошелёк наверху")
	check(shop.card_of("student").selected and not shop.card_of("snegir").selected,
			"надетый скин — выбранная карточка")
	check(card_button(shop, 0, "Student").text == "Надето", "«Студент» надет")
	var buy: Button = card_button(shop, 0, "Snegir")
	check(buy.text == "Купить" and not buy.disabled, "«Снегирь» можно купить")
	var poor: Button = card_button(shop, 0, "Partizan")
	check(poor.disabled, "не хватает — кнопка серая")
	check(card(shop, 0, "Partizan").find_child("Hint", true, false).text == "Не хватает: 5", "подсказка, сколько не хватает")

	buy.pressed.emit()
	var dialog: Control = shop._buy_dialog
	buy.pressed.emit()
	check(shop._buy_dialog == dialog, "двойное нажатие не открывает второй диалог")
	check(dialog != null and dialog.visible, "покупка — с подтверждением")
	check(progress.wallet_tokens == 20, "до подтверждения не списано")
	settings.reduce_motion = false
	settings.reduce_flashes = false
	sounds.clear()
	dialog.get_ok_button().pressed.emit()
	dialog.get_ok_button().pressed.emit()
	await process_frame
	check(progress.is_owned("snegir") and progress.wallet_tokens == 5, "подтвердили — куплено")
	check(shop.get_node("%Wallet").target == 5, "кошелёк обновился")
	check(tokens.SOUND_PURCHASE in sounds, "звук покупки")
	var toasts: Array[Node] = get_nodes_in_group(&"ui_toast")
	check(toasts.size() == 1 and toasts[0].get_text() == "Куплено!", "тост «Куплено!»")
	check(shop.get_node("%Effects").get_child_count() == tokens.COIN_FLY_COUNT, "жетоны летят из кошелька")
	await wait(tokens.COIN_FLY_TIME + tokens.STAGGER * 2.0 * tokens.COIN_FLY_COUNT + 0.05)
	check(shop.card_of("snegir").modulate.r > 1.0, "долетели — карточка вспыхнула")
	await wait(tokens.SPRING_DURATION + 0.1)
	check(shop.get_node("%Effects").get_child_count() == 0, "жетоны убраны")
	check(shop.card_of("snegir").modulate.is_equal_approx(Color.WHITE), "вспышка погасла")
	var equip: Button = card_button(shop, 0, "Snegir")
	check(equip.text == "Надеть", "купленный — «Надеть»")
	equip.pressed.emit()
	await wait(0.1)
	check(progress.equipped_skin == "snegir", "надет")
	check(card_button(shop, 0, "Snegir").text == "Надето" and card_button(shop, 0, "Student").text == "Надеть",
			"кнопки поменялись")
	check(shop.card_of("snegir").selected and not shop.card_of("student").selected, "выделение переехало")
	check(shop.preview_of("snegir").position.y < 0.0, "герой на карточке подпрыгнул")
	await wait(tokens.DURATION_NORMAL * 2.0 + 0.1)
	check(is_zero_approx(shop.preview_of("snegir").position.y), "и приземлился")
	check(not shop.preview_of("snegir").scale.is_equal_approx(Vector2.ONE)
			or not shop.preview_of("student").scale.is_equal_approx(Vector2.ONE), "превью героев дышат")

	# «Меньше вспышек» — без вспышки; «меньше анимаций» — без полёта, дыхания и прыжка
	progress.wallet_tokens = 100
	settings.reduce_flashes = true
	settings.reduce_motion = true
	shop.refresh()
	card_button(shop, 0, "Partizan").pressed.emit()
	shop._buy_dialog.get_ok_button().pressed.emit()
	await process_frame
	check(progress.is_owned("partizan"), "куплено и без анимаций")
	check(shop.get_node("%Effects").get_child_count() == 0, "«меньше анимаций» — жетоны не летят")
	await wait(0.1)
	check(shop.card_of("partizan").modulate.is_equal_approx(Color.WHITE), "«меньше вспышек» — без вспышки")
	card_button(shop, 0, "Partizan").pressed.emit()
	await wait(0.1)
	check(is_zero_approx(shop.preview_of("partizan").position.y)
			and shop.preview_of("partizan").scale.is_equal_approx(Vector2.ONE), "«меньше анимаций» — герой стоит")
	settings.reduce_flashes = false
	settings.reduce_motion = false
	shop.free()
	await process_frame


func card(shop: Node, tab: int, card_name: String) -> Node:
	return shop.get_node("%Pages").get_child(tab).get_node("Scroll/Cards/" + card_name)


func card_button(shop: Node, tab: int, card_name: String) -> Button:
	return card(shop, tab, card_name).find_child("Button", true, false)
