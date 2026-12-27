extends SceneTree

const ESSAY_SAMPLE := "  „Jurământul” este impus prin amenințare.\nDovadă: «scara» și \"capacul\".  "

var game
var player
var failures := 0
var folder := ""
var frames: Array[float] = []


func _initialize() -> void:
	exercise.call_deferred()


func expect(ok: bool, tag: String) -> void:
	if not ok:
		failures += 1
		push_error(tag)


func press(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event)
	await process_frame


func shot(name: String, window: Window = null) -> void:
	if folder.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var viewport: Viewport = window if window else root
	var image := viewport.get_texture().get_image()
	expect(image != null and not image.is_empty(), name)
	if image:
		expect(image.save_png(folder.path_join(name+".png")) == OK, "capture " + name)
		print(name," ",image.get_size())


func click(index := 0) -> void:
	game.actions.get_child(index).pressed.emit()
	await process_frame


func next_frame() -> void:
	player.next_click = 0
	game.advance_frame()
	await process_frame


func autosave_files() -> Dictionary:
	var files := {}
	for file in DirAccess.get_files_at(player.store.directory):
		if file.begins_with("auto"):
			files[file] = FileAccess.get_sha256(player.store.directory.path_join(file))
	return files


func exercise_inline_review() -> void:
	var live: Dictionary = player.capture()
	var autosaves := autosave_files()
	var auto_marker: String = player.previous_auto
	var index: int = player.trail.size()-2
	var previous: Dictionary = player.trail[index]
	var live_texture: Texture2D = game.art.texture
	var back: Button = game.back_button
	var forward: Button = game.inline_continue
	expect(back.is_visible_in_tree() and not back.disabled, "Back is enabled in the dialogue")
	var point := back.get_global_transform_with_canvas() * (back.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	expect(player.inline_cursor == index and not player.review_window.visible, "click Back opens inline review")
	expect(root.gui_get_focus_owner() == back, "Back takes keyboard focus")
	if player.inline_cursor < 0:
		return
	expect(game.inline_copy.get_child(game.inline_copy.get_child_count()-1).text == previous.text,
		"previous passage appears in the dialogue")
	expect(game.inline_well.frame_index == int(previous.frame) and game.inline_well.shot == previous.shot
		and previous.pos.beat == live.history.back().pos.beat, "previous visual frame within the same beat")
	var size_before := root.size
	for dimensions in [Vector2i(1280,800), Vector2i(1024,768)]:
		root.size = dimensions
		await process_frame
		await process_frame
		expect(root.get_visible_rect().encloses(back.get_global_rect())
			and root.get_visible_rect().encloses(forward.get_global_rect()), "review controls fit %s" % dimensions)
	root.size = size_before
	await process_frame
	await press(KEY_TAB)
	expect(root.gui_get_focus_owner() == forward, "Tab goes from Back to Continue")
	await press(KEY_ENTER)
	expect(player.inline_cursor == -1 and not game.inline_stage.visible
		and game.art.texture == live_texture and game.well_stage.shot == "cg03", "Continue restores the live stage at the tip")
	await press(KEY_LEFT)
	for i in live.history.size():
		if player.inline_cursor <= 0 or not player.trail[player.inline_cursor].checkpoint.is_empty():
			break
		await press(KEY_LEFT)
	expect(player.inline_cursor >= 0 and not player.review_window.visible, "keyboard Back crosses beats without a popup")
	var disabled_options := 0
	for control in game.inline_copy.get_children():
		if control is Button and control.disabled:
			control.pressed.emit()
			disabled_options += 1
	expect(disabled_options == 2 and not game.choice_overlay.visible, "historical choices are inert")
	expect(player.capture() == live and autosave_files() == autosaves, "review does not change run, trail or autosaves")
	for i in range(player.inline_cursor, live.history.size()-1):
		forward.pressed.emit()
		await process_frame
		expect(player.inline_cursor == (-1 if i+1 == live.history.size()-1 else i+1),
			"Continue advances exactly one displayed frame")
	expect(player.inline_cursor == -1 and player.capture() == live and autosave_files() == autosaves
		and player.previous_auto == auto_marker, "Continue traverses the trail without consuming live input")
	player.next_click = 0
	await click()
	expect(game.well_stage.shot == "cg04", "live Continue advances normally after review")
	var breath: Tween = game.well_stage._breath
	if breath == null:
		expect(false, "impact schedules its live audio cue")
		return
	await press(KEY_LEFT)
	expect(not breath.is_running(), "review pauses the pending stage audio cue")
	forward.pressed.emit()
	expect(breath.is_running(), "returning to the tip resumes the pending stage audio cue")


func exercise() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].begins_with("--capture="):
		folder = args[0].trim_prefix("--capture=")
	if "--fullhd" in args:
		root.borderless = true
		root.size = Vector2i(1920,1080)
		await process_frame
	game = load("res://main.tscn").instantiate()
	game.player_controls = true
	root.add_child(game)
	await process_frame
	player = game.player
	player.store.directory = "user://test-player-%d" % OS.get_process_id()
	game.sound.set_muted(true)
	game.reduced_motion = true
	if "--essay-write" in args or "--essay-read" in args:
		player.store.directory = "user://essay-restart-qa"
		if "--essay-write" in args:
			await save_essay()
		else:
			await load_essay()
		game.queue_free()
		await create_timer(.3).timeout
		print("Essay restart failures ", failures)
		quit(1 if failures else 0)
		return
	if "--restart-write" in args or "--restart-read" in args:
		restart_probe("--restart-write" in args)
		await create_timer(.3).timeout
		quit(1 if failures else 0)
		return
	var fixture := FileAccess.get_file_as_string("res://tests/save-v1.json")
	expect(player.restore(JSON.parse_string(fixture).player) and game.run.mode == "prologue",
		"restore fixture")
	expect(game.start_showcase("fantana") == false, "showcase during session")
	game.reset_run()
	expect(game.start_showcase("fantana"), "well checkpoint")
	game.showcase_active = false
	player.autosave()
	expect(player.store.read("auto1").status == "ok", "auto before decision")
	var before := player.capture() as Dictionary
	var first := game.run.beat_index as int
	await click(1)
	expect(game.run.choice_index == -1 and game.well_stage.frame_index == 1, "frame before choice")
	await click(1)
	expect(game.run.choice_index == -1, "rapid input cannot choose")
	player.next_click = 0
	await click(1)
	expect(game.run.choice_index == 1 and game.run.observations.size() == 1, "confirmed branch")
	await next_frame()
	await shot("cadre")
	player.next_click = 0
	await click()
	expect(game.run.beat_index == first+1, "next beat")
	await next_frame()
	await next_frame()
	player.next_click = 0
	await click()
	expect(game.well_stage.shot == "cg02", "lid sequence")
	await next_frame()
	await next_frame()
	await press(KEY_F5)
	expect(player.store.read("quick").status == "ok", "F5")
	var saved: Dictionary = player.store.read("quick").data.player
	expect(saved.frame == 2, "frame saved")
	await next_frame()
	expect(game.well_stage.shot == "cg04", "impact last frame")
	await press(KEY_F9)
	expect(game.well_stage.shot == "cg03" and game.run.observations.size() == 1, "F9 exact frame")
	await press(KEY_F5)
	expect(player.pending_slot == "quick" and player.slot_window.visible, "confirm quick overwrite")
	player.close_slots()
	await process_frame
	await process_frame
	if not folder.is_empty():
		var thumb: String = player.grab_thumbnail()
		expect(not thumb.is_empty(), "miniatură randată")
		expect(player.store.write("manual2",player.capture(),"Fântâna",thumb) == OK,"miniatură salvată")
	game.player.open_slots(true)
	await shot("salvari",player.slot_window)
	player.close_slots()
	await process_frame
	await press(KEY_H)
	expect(player.review_window.visible, "H history")
	await shot("istoric",player.review_window)
	player.close_review()
	await process_frame
	await exercise_inline_review()
	var index: int = player.trail.find_custom(func(e: Dictionary): return not e.checkpoint.is_empty())
	expect(index >= 0,"branch marker")
	player.open_review(false)
	player._open_entry(index)
	await shot("recitire",player.review_window)
	var unchanged: Dictionary = player.capture()
	var replay: Button
	for control in player.review_view.find_children("*", "Button", true, false):
		if control.text == "Reia alegerea de aici…":
			replay = control
	if replay:
		replay.pressed.emit()
	expect(replay != null and player.review_window.visible and player.capture() == unchanged,
		"replaying a choice waits for separate confirmation")
	var confirm: Button
	for control in player.review_view.find_children("*", "Button", true, false):
		if control.text == "Reia alegerea":
			confirm = control
	if confirm:
		confirm.pressed.emit()
	expect(confirm != null, "branch confirmation offers an explicit action")
	expect(game.run.choice_index == -1 and game.run.observations.is_empty(), "branch rewinds consequences")
	if game.well_stage.frame_index < 1:
		await next_frame()
	player.next_click = 0
	await click(0)
	expect(game.run.choice_index == 0 and game.run.observations.size() == 1,"replaced branch")
	var current: Dictionary = player.capture()
	expect(player.store.write("manual1", before, "Prima", "") == OK, "manual slot")
	expect(player.store.write("manual1", current, "A doua", "") == OK, "replacement")
	var path: String = player.store._path("manual1")
	file_text(path,"{")
	expect(player.store.read("manual1").status == "recovered", "recover primary")
	expect(player.load_slot("manual1") and game.run.observations.is_empty(), "backup restored")
	file_text(path + ".bak","{")
	expect(player.store.read("manual1").status == "corrupt", "both corrupted")
	file_text(path,JSON.stringify({"schema_version":99}))
	expect(player.store.read("manual1").status == "future", "future refused")
	expect(player.store.write("manual1", current, "Protejat", "") != OK, "future protected")
	for i in 4:
		expect(player.store.write(player.store.rotate(), current, str(i), "") == OK, "auto rotation")
	expect(player.store.read("auto1").has("data") and player.store.read("auto2").has("data")
		and player.store.read("auto3").has("data") and player.store.latest().data.title == "3","3 rotative")
	load_mid_choice(current)
	await next_frame()
	player.next_click = 0
	await click()
	var control := InputEventKey.new()
	control.keycode = KEY_CTRL
	control.pressed = true
	root.push_input(control)
	await create_timer(.71).timeout
	expect(game.well_stage.frame_index == game.well_stage.frame_queue.size() and game.run.beat_index == 1,
		"hold skips frames only")
	control.pressed = false
	root.push_input(control)
	expect(game.sound.interval_at([{"at_ms":0,"end_ms":8},{"at_ms":8,"end_ms":22}],8) == 1,"timestamp")
	if not folder.is_empty():
		await measure()
	var launcher = load("res://launcher.tscn").instantiate()
	launcher.settings_path = player.store.directory.path_join("prefs.cfg")
	launcher.arguments = PackedStringArray(["--menu"])
	root.add_child(launcher)
	launcher._load_game()
	launcher.game.player.store.directory = player.store.directory
	launcher._on_action("continue")
	expect(not launcher.in_menu and launcher.game.run.observations.size() == 1, "Continue through title")
	launcher.game.sound.set_muted(true)
	launcher.queue_free()
	await process_frame
	DirAccess.remove_absolute(player.store._path("quick"))
	await save_essay()
	game.reset_run()
	await load_essay()
	var legacy_path: String = player.store._path("manual6")
	var old: Dictionary = player.store.read("quick").data
	old.schema_version = 3
	old.player.state.essay = ESSAY_SAMPLE
	old.player.state.essay_practice = {"prompt":"relatie", "mode":"free", "submitted":["personaj"]}
	var original := JSON.stringify(old)
	file_text(legacy_path, original)
	expect(player.load_slot("manual6") and game.run.essay == "", "Unknown v3 answer isn't assigned by selector")
	var practice: Dictionary = player.capture().state.essay_practice
	expect(practice.get("recovered") == ESSAY_SAMPLE and practice.get("drafts") == {}
		and practice.get("attempts") == {"personaj":null}, "Keep ambiguous text and old submission flags separately")
	expect(FileAccess.get_file_as_string(legacy_path) == original, "No destructive migration on read")
	var legacy_button := game.find_child("LegacyDraft", true, false) as Button
	if legacy_button:
		legacy_button.grab_focus()
		await press(KEY_ENTER)
		var legacy_text := game.find_child("LegacyText", true, false) as TextEdit
		expect(legacy_text != null and legacy_text.is_visible_in_tree() and not legacy_text.editable
			and legacy_text.text == ESSAY_SAMPLE, "Recovered v3 text is visible and selectable")
	else:
		expect(false, "Recovered v3 draft is accessible")
	expect(player.store.write("manual6",player.capture(),"Migrat","") == OK and
		FileAccess.get_file_as_string(legacy_path + ".bak") == original, "First v4 write preserves v3 backup")
	old.schema_version = 2
	old.player.state.erase("essay_practice")
	file_text(legacy_path, JSON.stringify(old))
	expect(player.load_slot("manual6") and game.run.essay == ESSAY_SAMPLE, "v2 had only the argument")
	file_text(legacy_path, fixture)
	var migrated: Dictionary = player.store.read("manual6")
	expect(migrated.get("data", {}).get("schema_version") == 4, "migrate v1 to v2 to v3 to v4 in memory")
	expect(player.load_slot("manual6") and game.run.mode == "prologue" and game.run.essay == "",
		"load a v1 slot with an empty argument")
	expect(FileAccess.get_file_as_string(legacy_path) == fixture, "loading preserves the v1 file")
	file_text(legacy_path + ".bak", fixture)
	file_text(legacy_path, "{")
	expect(player.store.read("manual6").status == "recovered" and player.load_slot("manual6"),
		"recover a v1 backup")
	var invalid: Dictionary = player.capture()
	invalid.state.essay_practice.drafts.argument = 7
	expect(player.store.write("manual6", invalid, "Invalid", "") != OK
		and player.store.read("manual6").status == "recovered", "reject a non-text argument and preserve the backup")
	for file in DirAccess.get_files_at(player.store.directory):
		DirAccess.remove_absolute(player.store.directory.path_join(file))
	DirAccess.remove_absolute(player.store.directory)
	game.queue_free()
	await create_timer(.3).timeout
	print("Player failures ",failures)
	quit(1 if failures else 0)


func save_essay() -> void:
	game.run.mode = "results"
	game.run.completed = game.chapter.scenes.size()
	game.run.scene_index = game.run.completed - 1
	game.run.answers.resize(game.chapter.quiz.size())
	game.run.answers.fill(0)
	game.render()
	await process_frame
	game.essay_input.grab_focus()
	game.essay_input.insert_text_at_caret(ESSAY_SAMPLE)
	await process_frame
	expect(game.run.essay == ESSAY_SAMPLE, "editor updates the live argument")
	await press(KEY_F5)
	expect(player.store.read("quick").status == "ok", "F5 writes the results slot")


func load_essay() -> void:
	game.run.start()
	game.render()
	await process_frame
	await press(KEY_F9)
	expect(game.run.mode == "results", "F9 restores results")
	expect(is_instance_valid(game.essay_input) and game.essay_input.text == ESSAY_SAMPLE,
		"F9 restores the argument exactly in the editor")


func restart_probe(write: bool) -> void:
	player.store.directory = "user://restart-qa"
	if write:
		game.start_showcase("fantana")
		game.run.choose(1)
		game.render()
		while game.run.mode == "scene":
			if game.run.beat().has("choices") and game.run.choice_index < 0:
				game.run.choose(0)
			game.run.next()
		game.render()
		expect(player.store.write("quick", player.capture(),"Fântâna","") == OK,"persist")
	else:
		expect(player.load_slot("quick"),"fresh process reads quick")
		expect(game.run.mode == "between" and game.run.notes.size() > 0
			and game.run.observations.size() == 2 and not player.trail.is_empty(),"fresh state")
		for file in DirAccess.get_files_at(player.store.directory):
			DirAccess.remove_absolute(player.store.directory.path_join(file))
	game.queue_free()
	print("Restart ", "write" if write else "read", " failures ", failures)


func measure() -> void:
	var begin := Time.get_ticks_usec()
	var samples: Array[float] = []
	for i in 121:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i > 0:
			samples.append((now-begin)/1000.0)
		begin = now
	samples.sort()
	var average := float(samples.reduce(func(a,b): return a+b, 0.0))/samples.size()
	print("Iris QA ",root.size," FPS ",1000.0/average," p95 ms ",samples[114]," max ms ",samples[-1])


func load_mid_choice(data: Dictionary) -> void:
	expect(player.restore(data), "test checkpoint restored")


func file_text(path: String, value: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(value)
	file.close()

