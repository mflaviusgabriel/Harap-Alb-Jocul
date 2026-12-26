extends SceneTree

var base := false
var directory := ""
var errors := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func draw_ready() -> void:
	await process_frame
	await process_frame

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img.save_png(directory.path_join(name + ".png")) == OK, "salvare " + name)
	print(name, " ", img.get_size())

func key(code: Key, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.shift_pressed = shift
		event.pressed = down
		root.push_input(event)
	await draw_ready()

func exercise() -> void:
	if DisplayServer.get_name() == "headless":
		root.notify_mouse_entered()
	for arg in OS.get_cmdline_user_args():
		if arg == "--baseline":
			base = true
		elif arg.begins_with("--out="):
			directory = arg.trim_prefix("--out=")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await draw_ready()
	game.sound.set_muted(true)
	for option in 2:
		check(game.start_showcase("fantana"), "checkpoint")
		await draw_ready()
		check(game.run.scene().id == "fantana" and game.run.beat_index == 0, "start identic")
		var first: Button = game.actions.get_child(0)
		var second: Button = game.actions.get_child(1)
		check(first.has_focus(), "focus inițial")
		if option == 0:
			await shot("01-alegere")
			await key(KEY_X)
			check(game.art_only and not game.choice_overlay.visible, "X ascunde")
			await key(KEY_X)
			check(game.run.choice_index == -1 and first.has_focus(), "X păstrează alegerea și focusul")
			await key(KEY_DOWN)
			check(second.has_focus(), "săgeată jos")
			if not base:
				await key(KEY_X)
				await key(KEY_X)
				check(second.has_focus() and game.run.choice_index == -1, "X revine la opțiunea a doua fără s-o consume")
			await key(KEY_UP)
			check(first.has_focus(), "săgeată sus")
		else:
			second.grab_focus()
		for beat in [0,5]:
			var selected: Dictionary = game.run.beat().choices[option]
			var count: int = game.run.observations.size()
			await key(KEY_ENTER)
			check(game.run.choice_index == option and game.run.feedback == selected.feedback, "feedback unic")
			check(not game.run.choose(option) and game.run.observations.size() == count + 1, "nicio consecință dublă")
			check(game.run.observations.get("fantana/%d" % beat) == selected.observation, "observația distinctă")
			if not base:
				var source: String = game.run.observation_sources.get("fantana/%d" % beat, "")
				var page := 15 if beat == 0 and option == 1 else 16
				var detail: String = ["trântește capacul", "o singură scară", "ia cartea", "moarte și înviere"][option + (0 if beat == 0 else 2)]
				check(source.contains("p. %d:" % page) and source.contains(detail), "dovada literară specifică")
				game.open_journal()
				await draw_ready()
				var displayed := game.journal_notes.find_child("Source_fantana_%d" % beat, false, false) as Label
				check(displayed != null and displayed.text == source, "sursa apare și în jurnalul normal")
				game.close_journal()
				await draw_ready()
			if beat == 0:
				await shot("02-feedback-" + str(option + 1))
			if not base:
				var bar: VScrollBar = game.reading_scroll.get_v_scroll_bar()
				check(not bar.visible and game.reading_scroll.get_global_rect().encloses(game.actions.get_child(0).get_global_rect()), "dialog fără derulare: beat %s, opțiune %s, panel %s, scroll %s, page %s, max %s" % [beat, option, game.dialogue_panel.size, game.reading_scroll.size, bar.page, bar.max_value])
				var shortcut := game.find_child("WellObservation", true, false) as Button
				check(shortcut != null, "Jurnal: scurtătură pentru observație")
				if shortcut != null:
					shortcut.grab_focus()
					shortcut.pressed.emit()
					await draw_ready()
					check(game.journal.visible, "jurnal deschis din feedback")
					if option == 0 and beat == 0:
						await shot("05-jurnal")
					var escape := InputEventAction.new()
					escape.action = "ui_cancel"
					escape.pressed = true
					game.journal.window_input.emit(escape)
					await draw_ready()
					check(not game.journal.visible and shortcut.has_focus(), "Esc redă focusul scurtăturii")
			game.actions.get_child(0).grab_focus()
			await key(KEY_ENTER)
			if beat == 0:
				check(game.run.beat_index == 1, "replica de după alegere")
				if not base:
					check(game.reading_scroll.get_global_rect().encloses(game.actions.get_child(0).get_global_rect()), "replica simplă și controlul încap")
				if option == 0:
					await shot("00-replica")
				for next_index in range(2, 6):
					await key(KEY_ENTER)
					check(game.run.beat_index == next_index, "pasul " + str(next_index))
				(game.actions.get_child(option) as Button).grab_focus()
		await key(KEY_ENTER)
		check(game.run.beat_index == 7 and game.run.beat().text.begins_with("Jur."), "jurământ pe ambele rute")
		await key(KEY_TAB)
		check(not game.actions.get_child(0).has_focus(), "Tab părăsește Continuă")
		await key(KEY_TAB, true)
		check(game.actions.get_child(0).has_focus(), "Shift+Tab revine")
	game.queue_free()
	await draw_ready()
	print("Fântâna: 4 opțiuni, observații, jurământ, tastatură. Erori: ", errors)
	quit(1 if errors else 0)
