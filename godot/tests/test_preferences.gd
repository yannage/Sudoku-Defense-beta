extends SceneTree
## Keep these tests away from the player's settings and restore any prior run.

const Preferences = preload("res://scripts/preferences.gd")
const SETTINGS_PATH := "user://preferences-regression.json"
const RUN_PATH := "user://sudoku-defense-run.json"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func write_text(path: String, value: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(value)
	file.close()

func make_scene():
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.preferences.file_path = SETTINGS_PATH
	root.add_child(scene)
	return scene

func press_option(scene, text: String) -> void:
	for control in scene.overlay.find_children("*","Button",true,false):
		if control.text == text:
			control.pressed.emit()
			return
	check(false,"Missing visible option: " + text)

func exercise() -> void:
	root.size = Vector2i(1280,800)
	var had_run := FileAccess.file_exists(RUN_PATH)
	var old_run: PackedByteArray = FileAccess.get_file_as_bytes(RUN_PATH) if had_run else PackedByteArray()
	DirAccess.remove_absolute(SETTINGS_PATH)
	DirAccess.remove_absolute(SETTINGS_PATH + ".tmp")
	var store = Preferences.new()
	store.file_path = SETTINGS_PATH
	check(store.read_settings() == Preferences.DEFAULTS,"Missing settings use safe defaults")
	check(store.validate({"display_mode":2}).display_mode == "borderless" and store.validate({"display_mode":"bad"}).display_mode == "borderless","Invalid display mode falls back to borderless fullscreen")
	check(store.validate({"window_resolution":1600}).window_resolution == "auto" and store.validate({"window_resolution":"8000x8000"}).window_resolution == "auto","Invalid resolution retains the safe Auto default")
	check(Preferences.window_size_for("960x600",Vector2i(1920,1080),Vector2i(1280,800)) == Vector2i(960,600),"A fitting resolution applies at its exact client size")
	check(Preferences.window_size_for("1920x1080",Vector2i(1280,800),Vector2i(1280,800)) == Vector2i(1256,706),"An oversized preset fits within the working area without changing aspect ratio")
	write_text(SETTINGS_PATH,"{truncated settings")
	check(store.read_settings() == Preferences.DEFAULTS,"Malformed settings use defaults without breaking startup")
	write_text(SETTINGS_PATH,'{"muted":"false","reduced_motion":true,"board_notes":0,"unrelated":true}')
	var expected: Dictionary = Preferences.DEFAULTS.duplicate()
	expected.reduced_motion = true
	check(store.read_settings() == expected,"Legacy boolean options restore while new audio and auto-open choices default")
	write_text(SETTINGS_PATH,'{"master_volume":0.35,"music_volume":-1,"effects_volume":2,"muted":true}')
	check(store.read_settings().master_volume == 0.35 and store.read_settings().music_volume == 0.0 and store.read_settings().effects_volume == 1.0,"Numeric levels restore and clamp to safe bounds")
	check(store.validate({"master_volume":"0.2","music_volume":true,"effects_volume":NAN}) == Preferences.DEFAULTS,"Malformed and nonfinite volume values use defaults")
	write_text(SETTINGS_PATH,"[]")
	check(store.read_settings() == Preferences.DEFAULTS,"Wrong root type uses defaults")
	check(store.write_settings(Preferences.DEFAULTS),"Settings file can replace prior content")
	check(not FileAccess.file_exists(SETTINGS_PATH + ".tmp"),"Successful save leaves no temporary file")
	var scene = make_scene()
	await process_frame
	press_option(scene,"Settings")
	check(scene.overlay.get_meta("settings_root","") == "setup" and not scene.has_active_run,"New players can open settings before starting a run")
	for frame in range(5): await process_frame
	if scene._desktop_display():
		var scroll: ScrollContainer = scene.overlay.find_children("*","ScrollContainer",true,false)[0]
		check(not scroll.get_v_scroll_bar().visible,"The complete settings menu fits on a 1280 × 800 Deck screen")
		for item in scroll.find_children("*","Button",true,false):
			var control := item as Button
			if not control.has_meta("window_resolution_step"): continue
			var font := control.get_theme_font("font")
			var text_width := font.get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size")).x
			var padding := control.get_theme_stylebox("disabled").get_minimum_size().x
			check(control.disabled and control.size.x >= text_width + padding,"Disabled resolution button shows its full label: " + control.text)
			check(scroll.get_global_rect().encloses(control.get_global_rect()),"Resolution button stays inside the settings panel: " + control.text)
	press_option(scene,"Exclusive fullscreen")
	check(store.read_settings().display_mode == "fullscreen","Fullscreen is saved when chosen")
	var fullscreen_shortcut := InputEventKey.new()
	fullscreen_shortcut.keycode = KEY_F11
	fullscreen_shortcut.pressed = true
	scene._unhandled_input(fullscreen_shortcut)
	check(store.read_settings().display_mode == "windowed","Fullscreen shortcut persists the switch back to a window")
	press_option(scene,"Next")
	check(store.read_settings().window_resolution == "960x600","Resolution selection saves the new window size without starting a game")
	press_option(scene,"Borderless fullscreen")
	check(store.read_settings().display_mode == "borderless","Borderless mode ignores the saved window-size choice")
	scene._cycle_window_resolution(1)
	check(store.read_settings().window_resolution == "960x600","Fullscreen does not overwrite the prior window size")
	press_option(scene,"Windowed")
	press_option(scene,"Audio settings")
	press_option(scene,"Done")
	check(scene.overlay.get_meta("settings_root","") == "setup","Audio Done returns to the settings panel it was opened from")
	press_option(scene,"Controller mapping")
	press_option(scene,"Save and return")
	check(store.read_settings().display_mode == "windowed","Saving mappings preserves the selected display mode")
	press_option(scene,"Back")
	check(not scene.has_active_run and is_instance_valid(scene.seed_input),"Leaving settings returns to run setup")
	check(not scene.muted and not scene.reduced_motion and scene.board_notes and not scene.auto_open_chests,"First scene starts with documented defaults and opt-in automatic chests")
	scene.hud_nodes.mute.pressed.emit()
	check(scene.muted and scene.sound.muted,"Sound button immediately mutes playback")
	scene._help()
	var reduce: Button
	for control in scene.overlay.find_children("*","Button",true,false):
		if control.text.begins_with("Reduced motion:"): reduce = control
	check(is_instance_valid(reduce),"Help offers reduced-motion preference")
	if is_instance_valid(reduce): reduce.pressed.emit()
	check(scene.reduced_motion and scene.world.reduced_motion and scene.dock.reduced_motion,"Reduced motion reaches the board and loot presentation")
	scene.hud_nodes.notes.pressed.emit()
	check(not scene.board_notes and scene.hud_nodes.notes.text.ends_with("OFF"),"Notes button changes and displays its persistent state")
	expected = Preferences.DEFAULTS.duplicate()
	expected.display_mode = "windowed"
	expected.window_resolution = "960x600"
	scene._toggle_auto_open_chests()
	check(scene.auto_open_chests,"Automatic chest opening can be enabled independently of a run")
	expected.merge({"muted":true,"reduced_motion":true,"board_notes":false,"auto_open_chests":true},true)
	check(store.read_settings() == expected,"All toggles are saved immediately before quit, preserving audio defaults")
	scene.queue_free()
	await process_frame
	scene = make_scene()
	await process_frame
	check(scene.display_mode == "windowed" and scene.window_resolution == "960x600","New scene restores saved windowed mode and resolution")
	check(scene.muted and scene.sound.muted,"Fresh launch restores mute to sound playback")
	check(scene.auto_open_chests,"Fresh launch restores the player's automatic chest preference")
	check(scene.reduced_motion and scene.world.reduced_motion and scene.dock.reduced_motion,"Fresh launch applies reduced motion before interaction")
	check(not scene.board_notes and scene.hud_nodes.notes.text.ends_with("OFF"),"Fresh launch restores notes and its visible button label")
	for art in scene.overlay.find_children("*","Control",true,false):
		if art.get_script() == preload("res://scripts/menu_diorama.gd"):
			check(art.reduced_motion,"Launch menu art honors saved reduced motion")
	scene.seed_input.text = "12345"
	scene._start_run()
	scene._show_menu(false)
	press_option(scene,"Settings")
	check(scene.overlay.get_meta("settings_root","") == "pause","Players can change display settings during a campaign")
	press_option(scene,"Back")
	check(scene.has_active_run and scene.menu_open,"Leaving in-run settings keeps simulation paused")
	press_option(scene,"Resume run")
	check(scene.muted and scene.reduced_motion and not scene.board_notes and scene.auto_open_chests,"Starting a new run retains player preferences")
	check(scene.world.reduced_motion and scene.dock.reduced_motion,"Resetting the world retains reduced motion")
	var event := InputEventKey.new()
	event.keycode = KEY_M
	event.pressed = true
	scene._unhandled_input(event)
	check(not scene.muted and not scene.sound.muted and not store.read_settings().muted,"Keyboard mute shortcut saves through the same path")
	var run_file: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUN_PATH))
	check(run_file is Dictionary and not run_file.has("muted") and not run_file.has("reduced_motion") and not run_file.has("board_notes") and not run_file.has("window_resolution"),"Run save format remains independent of settings")
	scene.queue_free()
	await process_frame
	write_text(SETTINGS_PATH,"broken")
	scene = make_scene()
	await process_frame
	check(not scene.muted and not scene.reduced_motion and scene.board_notes,"Corrupt settings do not prevent a fresh game launch")
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(SETTINGS_PATH)
	DirAccess.remove_absolute(SETTINGS_PATH + ".tmp")
	if had_run:
		var restore := FileAccess.open(RUN_PATH,FileAccess.WRITE)
		restore.store_buffer(old_run)
		restore.close()
	else:
		DirAccess.remove_absolute(RUN_PATH)
	print("PREFERENCES_PASS %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)
