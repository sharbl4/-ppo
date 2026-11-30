extends SceneTree

const USER_DIR_SCRIPT = preload("res://tests/support/test_user_dir.gd")
const MENU := "res://ui/menus/main_menu.tscn"
const STORY := "res://levels/story/chapter_%02d.tscn"

var music: Variant
var game: Variant
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var user_dir := USER_DIR_SCRIPT.new(self)
	game = root.get_node("GameState")
	music = root.get_node("Sfx").music
	root.get_node("UiRouter").instant = true
	check(music.held_stream_count() == 0, "Autoload starts with no story audio streams")
	for id: StringName in music.TRACKS:
		var stream: AudioStreamMP3 = music._load_track(id)
		check(stream != null, "Imported MP3: %s" % id)
		if id in [&"final_bus", &"finale", &"flight", &"lyubochka_cue", &"station_cue", &"goal"]:
			if stream != null:
				print("%s: %.2f s" % [id, stream.get_length()])
	await early_chapters()
	await lyubochka()
	await station_and_kirovsk()
	await arena_and_final()
	await rapid_switch()
	music.zone(current_scene, &"")
	await frames(70)
	# Give the headless audio thread a real buffer interval before shutdown.
	OS.delay_msec(120)
	await frames(4)
	user_dir.cleanup()
	print("Music failures: ", failures)
	quit(int(failures > 0))


func early_chapters() -> void:
	await go(MENU)
	check(bed_is(&"menu"), "Menu uses the music bus")
	var menu: Variant = music._bed
	paused = true
	await frames(3)
	check(menu.player.stream_paused, "Pause suspends the music stream")
	paused = false
	var settings: Variant = root.get_node("Settings")
	settings.set_music_volume(0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music"))
			and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "Music zero mutes only Music")
	settings.set_music_volume(1.0)
	for page: String in ["level_select", "shop", "my_levels", "credits", "copyright"]:
		await go("res://ui/menus/%s.tscn" % page)
		check(music._bed == menu and menu.player.playing, "Menu playback continues in " + page)
		await go(MENU)
		check(music._bed == menu, "Menu playback continues after returning from " + page)

	await go(STORY % 1)
	var chapter: Variant = current_scene
	chapter._set_place(chapter.Place.GARAGES, 257)
	var district: Variant = music._bed
	chapter._begin_chase()
	await frames(245)
	check(music._chase != null and music._chase.player.stream.loop, "Vityok starts a loop")
	while chapter.chase and not chapter.vityok.can_catch():
		await physics_frame
	chapter.vityok.position = chapter.player.position + Vector2(0, 12)
	chapter._update_events(0.0)
	check(music._chase == null and music._bed == district, "Being caught restores the same district playback")
	chapter._set_place(chapter.Place.CAFE, 145)
	check(music._speakers[&"coffee"].player is AudioStreamPlayer2D, "Coffee is positional")
	chapter._set_place(chapter.Place.LETOV, 388)
	chapter.interact()
	check(music.has_speaker(&"letov"), "Cassette interaction starts its speaker")
	chapter._dialogue.advance()
	var cassette: Variant = music._speakers[&"letov"]
	chapter._set_place(chapter.Place.KOSMOS, 420)
	check(not music.has_speaker(&"letov") and not cassette.player.playing, "Leaving the wall stops the cassette")
	chapter._set_place(chapter.Place.BUS, 293)
	var radio: Variant = music._bed
	await go(STORY % 2)
	chapter = current_scene
	check(bed_is(&"bus73") and radio == music._bed and radio.player is AudioStreamPlayer2D,
			"Bus 73 keeps the positional radio across the chapter handoff")
	chapter._set_place(chapter.Place.REFINERY, 472)
	check(bed_is(&"neftyaniki"), "Refinery starts the Neftyaniki loop")
	var neftyaniki: Variant = music._bed
	for place: StringName in chapter.ROUTE.LEGS:
		if place == &"COURT":
			break
		chapter._set_place(chapter.Place[place], 90)
		check(music._bed == neftyaniki, "Neftyaniki playback continues through " + place)
	chapter._set_place(chapter.Place.COURT, 175)
	check(bed_is(&"double") and music._bed.player.stream.resource_path.ends_with("/07_double.mp3"),
			"Campus courtyard plays 07_double.mp3")
	await go(STORY % 3)
	chapter = current_scene
	chapter._set_place(chapter.Place.FLOOR4, 725)
	check(music.has_speaker(&"university"), "Students have a speaker in the fourth-floor corridor")


func lyubochka() -> void:
	await go(STORY % 4)
	var chapter: Variant = current_scene
	chapter._set_place(chapter.Place.EAST, 107)
	var loop: Variant = music._bed
	chapter._meet_lyuba()
	await frames(45)
	check(music._cue != null and music._cue.id == &"lyubochka_cue" and music._bed == loop,
			"Lyubochka's rise plays the refrain over the original loop")
	for i in 220:
		if chapter._dialogue != null:
			break
		await process_frame
	close_dialogues(chapter)
	chapter._set_place(chapter.Place.ASCENT, chapter.LOOP_START)
	await frames(3)
	check(not music.has_speaker(&"shop"), "Lenina ascent has no separate shop track")
	chapter._repeat_plaza()
	await frames(3)
	check(music._bed == loop and not music.has_speaker(&"shop"),
			"Story return preserves the district loop without a shop speaker")
	close_dialogues(chapter)
	chapter._set_place(chapter.Place.STATION, 222)


func station_and_kirovsk() -> void:
	var station: Variant = music._bed
	await go(STORY % 5)
	var chapter: Variant = current_scene
	check(bed_is(&"station") and music._bed == station, "The station loop survives the chapter handoff")
	chapter._set_place(chapter.Place.PLATFORM, chapter.READER)
	chapter._scan_ticket()
	check(music._bed_duck_reasons.has(&"ticket_scan"), "Scanning lowers the instrumental")
	await frames(180)
	check(chapter.ticket_text == "ОМСК" and music._cue != null and music._cue.id == &"station_cue",
			"The voice cue follows the changed ticket")
	chapter._dialogue.advance()
	chapter._dialogue.advance()
	await frames(12)
	check(not music._bed_duck_reasons.has(&"ticket_scan") and music._bed == station,
			"Closing the ticket restores the original instrumental")
	music._missing[&"station_cue"] = true
	music.cancel_cue()
	chapter._scan_ticket()
	await frames(180)
	check(chapter.ticket_text == "ОМСК" and music._cue == null and music._bed == station,
			"Unavailable voice leaves the instrumental ducked during the ticket reveal")
	chapter._dialogue.advance()
	chapter._dialogue.advance()
	await frames(12)
	music._missing.erase(&"station_cue")

	chapter._set_place(chapter.Place.RIVER, 95)
	chapter._update_ball(0.0, chapter.BALL_START)
	check(music._chase != null and music._cue == null, "Derzhava starts the chase before the bridge")
	chapter._update_ball(0.0, 1846.0)
	check(music._chase == null and music._cue != null and music._cue.id == &"bridge",
			"The bridge cue starts on entering the bridge")
	chapter._set_place(chapter.Place.KIROVSK, chapter.MARAT)
	var kirovsk: Variant = music._bed
	await frames(30)
	check(bed_is(&"kirovsk") and music.has_speaker(&"tire_shop") and kirovsk.player.volume_db < -85.0,
			"Marat's speaker silences the district track at the workshop")
	chapter.player.position.x = chapter.MARAT - 350.0
	chapter._update_marat_music()
	await frames(30)
	check(music._bed == kirovsk and kirovsk.player.volume_db > -18.0,
			"Leaving the workshop restores the district playback")
	chapter.photo = chapter.Photo.STOLEN
	chapter.runner_x = chapter.THEFT
	chapter._update_yard(0.01, chapter.player.position.x)
	check(music._chase == null and music._bed == kirovsk, "The photo pursuit stays on the district track")
	chapter.photo = chapter.Photo.RECOVERED
	game.restart_level()
	await frames(14)
	chapter = current_scene
	check(chapter.place == chapter.Place.KIROVSK and bed_is(&"kirovsk") and music._cue == null,
			"The Kirovsk checkpoint restores its bed without a separate cue")

	chapter._set_place(chapter.Place.ARENA, 72)
	var entrance: Variant = music._speakers[&"arena_entry"]
	check(entrance.player is AudioStreamPlayer2D and entrance.player.max_distance < chapter.ARENA_DOOR,
			"The arena approach uses a distance-limited speaker")
	chapter._set_place(chapter.Place.FOYER, 320)
	check(bed_is(&"arena_warmup") and entrance.target == 0.0, "The outside speaker crossfades into the foyer")


func arena_and_final() -> void:
	var warmup: Variant = music._bed
	await go(STORY % 6)
	var chapter: Variant = current_scene
	chapter._set_place(chapter.Place.ICE, 175)
	check(music._bed == warmup, "Foyer, chapter handoff and ice keep the same warmup playback")
	send_puck(chapter.duel, 1)
	var riff: Variant = music._cue
	check(riff != null and riff.id == &"goal", "A confirmed goal starts the riff")
	await frames(65)
	riff.player.seek(5.0)
	await frames(4)
	send_puck(chapter.duel, 2)
	await frames(5)
	check(music._cue == riff and music._bed == warmup and riff.player.get_playback_position() < 1.0,
			"The second goal restarts the single riff player")
	check(warmup.player.volume_db < -20, "The riff ducks rink music")
	riff.player.seek(riff.player.stream.get_length() - 0.04)
	# The decoder follows the audio clock even when frames run at fixed FPS.
	for i in 40:
		await process_frame
		if music._cue == null:
			break
		OS.delay_msec(10)
	await frames(55)
	check(music._cue == null and music._bed == warmup and warmup.player.volume_db > -17,
			"The rink music recovers without restarting")
	music.duck(&"test_speech", -8)
	music.duck(&"test_bell", -10)
	await frames(10)
	music.duck(&"test_bell", 0)
	await frames(12)
	check(is_equal_approx(music._duck_db, -8.0), "Removing one reason keeps the other duck active")
	music.duck(&"test_speech", 0)

	chapter._fly()
	await frames(5)
	check(chapter.flight_progress > 0.0 and music._cue != null and music._cue.id == &"flight", "Music starts on takeoff")
	await frames(470)
	chapter._enter_platform()
	check(bed_is(&"metro_platform"), "Metro platform loop")
	chapter._ride()
	await frames(45)
	check(chapter.place == chapter.Place.TRAIN and music._bed == null and chapter._ambient.playing,
			"Music fades when the train departs and train ambience remains")
	await frames(285)
	chapter._board_bus()
	await frames(70)
	check(bed_is(&"final_bus"), "Boarding the final bus starts its track")
	var first_pass: Variant = music._bed
	first_pass.player.seek(first_pass.player.stream.get_length() - 0.3)
	await frames(12)
	check(music._bed != first_pass and bed_is(&"final_bus"), "A long ride repeats with a crossfade")
	chapter._dialogue.advance()
	chapter._dialogue.advance()
	await frames(12)

	chapter._set_place(chapter.Place.HOME, 86)
	var finale: Variant = music._bed
	check(bed_is(&"finale"), "Home starts the finale")
	chapter._end_campaign()
	chapter._dialogue.advance()
	chapter._dialogue.advance()
	await frames(12)
	check(music._bed == finale, "Credits keep the home playback")
	chapter._dialogue.advance()
	await frames(65)
	check(scene_path() == MENU and bed_is(&"menu"), "Finishing the credits fades out and returns to menu")


func rapid_switch() -> void:
	music.zone(current_scene, &"chkalovsk")
	var first: Variant = music._bed
	music.zone(current_scene, &"double")
	music.zone(current_scene, &"neftyaniki")
	check(first.player.stream == null, "Rapid changes free the superseded fade immediately")
	check(music.held_stream_count() == 2, "Only the current and fading beds are held")
	music.prepare(&"bridge")
	music.prepare(&"bridge")
	check(music._pending.size() == 1, "Repeated preparation has one pending load")
	await go(STORY % 1)
	for i: int in 100:
		if music._pending.is_empty():
			break
		OS.delay_msec(1)
		await process_frame
	check(music._prepared == null and music._prepare_id == &"", "An old chapter cannot populate the music slot")
	current_scene._set_place(current_scene.Place.COURT, 175)
	await frames(60)
	check(music.held_stream_count() == 1, "The fading bed releases its stream")


func close_dialogues(chapter: Variant) -> void:
	for i in 12:
		if chapter._dialogue == null:
			break
		chapter._dialogue.advance()


func send_puck(duel: Variant, phase: int) -> void:
	duel.reset(phase)
	duel.released = true
	duel.owner = "gena"
	duel.puck = Vector2(duel.GOAL_LINE - 3, duel.goal_y)
	duel.puck_velocity = Vector2(700, 0)
	duel.step(0.08, 0.0, false)


func scene_path() -> String:
	return current_scene.scene_file_path if current_scene != null else ""


func go(path: String) -> void:
	if scene_path() != path:
		game.go_to_scene(path)
		for i in 70:
			await process_frame
			if scene_path() == path:
				break
	check(scene_path() == path, "Scene loaded: " + path)
	await frames(3)


func frames(count: int) -> void:
	for i in count:
		await process_frame


func bed_is(id: StringName) -> bool:
	return music._bed != null and music._bed.id == id and music._bed.player.bus == &"Music"


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("OK " if ok else "FAIL ", label)
