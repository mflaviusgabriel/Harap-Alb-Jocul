extends SceneTree

var errors := 0
var game
var out := ""


func _initialize() -> void:
	exercise.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)


func settle() -> void:
	for i in 3:
		await process_frame


func shot(tag: String) -> void:
	await settle()
	if out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(out.path_join(tag + ".png")) == OK, tag)
	print(tag, image.get_size(), " nodes ", get_node_count(), " resources ", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))


func press(index := 0) -> void:
	game.actions.get_child(index).pressed.emit()
	await settle()


func exercise() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.sound.set_muted(true)
	game.reduced_motion = true
	check(game.start_showcase("fantana"), "start")
	await settle()
	game.contents_button.grab_focus()
	game.open_contents()
	await shot("harta")
	check(not game.dialogue_panel.visible and not game.choice_overlay.visible, "lectura sub hartă")
	game.close_contents()
	await settle()
	check(game.contents_button.has_focus() and game.choice_overlay.visible, "revenire hartă")
	var ids := {}
	for beat in game.run.scene().beats:
		var id: String = beat.get("voice_id", "")
		check(not id.is_empty() and not ids.has(id), "ID vocal " + id)
		ids[id] = true
	await press(1)
	check(game.stage_listener.self_modulate == Color.WHITE, "accent pe erou")
	await press()
	check(game.speaker_name.text == "Fiul craiului", "identitate înainte de jurământ")
	await press()
	game.well_stage._sequence.custom_step(4.0)
	await shot("capac")
	check(game.art.texture.resource_path.ends_with("cg04.png") and game.art.material != null, "fără capac deschis după cădere")
	await press()
	await shot("presiune")
	await press()
	await press()
	await shot("conditie")
	await press()
	await press()
	await press()
	await shot("juramant")
	for i in 3:
		await press()
	await shot("dupa-episod")
	var link = game.find_child("Atelier", true, false)
	check(link != null and link.is_visible_in_tree(), "lipsește atelierul opțional")
	if link != null:
		await workshop(link)
	game.queue_free()
	await settle()
	print("Atelier erori ", errors)
	quit(1 if errors else 0)


func workshop(link: Button) -> void:
	var snapshot: Dictionary = game.run.observations.duplicate()
	link.pressed.emit()
	await settle()
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	game.workshop.window_input.emit(cancel)
	await settle()
	check(not game.workshop.visible and link.has_focus(), "Esc redă focusul atelierului")
	for i in 3:
		link.pressed.emit()
		await settle()
		var w = game.workshop
		w._draft_path = "user://test-draft-%s.txt" % OS.get_process_id()
		check(w.visible and w.step == 0 and not game.dialogue_panel.visible, "reluare")
		if i == 2:
			w._large.button_pressed = true
			await shot("marit")
			w._large.button_pressed = false
		if i == 0:
			await shot("dovada")
		w.options[i].pressed.emit()
		await settle()
		check(w.options[i].text.contains("Alegerea ta"), "selecție vizibilă")
		check(not w.comment.text.contains("indirectă"), "fără verdict prematur")
		check(w.comment.text.length() > 60 and w.step == 0, "explicație")
		if i == 1:
			await shot("argument")
		w.forward.pressed.emit()
		await settle()
		check(w.step == 1 and w.forward.disabled, "interpretare")
		if i != 2:
			w.options[i].pressed.emit()
		await settle()
		check(w.forward.disabled, "justificare necesară")
		w.input.grab_focus()
		var key := InputEventKey.new()
		key.keycode = KEY_X
		key.unicode = 120
		key.pressed = true
		w.push_input(key)
		await settle()
		check(w.input.text == "x" and not game.art_only, "X se scrie în răspuns")
		key = InputEventKey.new()
		key.keycode = KEY_TAB
		key.pressed = true
		w.push_input(key)
		await settle()
		check(not w.input.has_focus(), "Tab părăsește răspunsul")
		w.input.text = "Pozițiile se inversează."
		w.input.text_changed.emit()
		if i == 0:
			await shot("comparatie")
		check(not w.forward.disabled, "interpretare proprie")
		if w.forward.disabled:
			w.options[0].pressed.emit()
		w.forward.pressed.emit()
		await settle()
		check(w.step == 2 and w.forward.disabled and w.comment.text.is_empty(), "model ascuns")
		w.input.text = "   "
		w.input.text_changed.emit()
		check(w.forward.disabled, "spații")
		w.input.text = "Fiul craiului se încrede în Spân. Prins sub capac, jură ca să scape."
		w.input.text_changed.emit()
		check(not FileAccess.file_exists(w._draft_path), "ciornă privată implicit")
		if i == 0:
			var written: String = w.input.text
			w._save.pressed.emit()
			await shot("saved")
			w.finish()
			await settle()
			link.pressed.emit()
			await settle()
			w.options[1].pressed.emit()
			w.forward.pressed.emit()
			await settle()
			w.input.text = "Altă lectură"
			w.input.text_changed.emit()
			w.forward.pressed.emit()
			await settle()
			check(w.input.text == written and w._erase.visible, "restaurare locală")
			w._erase.pressed.emit()
			check(not FileAccess.file_exists(w._draft_path), "copie ștearsă")
		w.forward.pressed.emit()
		await settle()
		check(w.step == 3 and w.comment.text.contains("Explicație"), "autoevaluare")
		if i == 0:
			await shot("model")
		w.forward.pressed.emit()
		await settle()
		check(w.step == 4 and not game.journal.visible and w.comment.text.is_empty(), "transfer")
		w.input.text = "Glasul se schimbă, oferta se repetă."
		w.input.text_changed.emit()
		w.forward.pressed.emit()
		await settle()
		check(w.step == 5 and not w.comment.text.is_empty(), "reper")
		if i == 0:
			await shot("transfer")
		w.forward.pressed.emit()
		await settle()
		check(not w.visible and link.has_focus() and game.run.observations == snapshot, "revenire")
	game.sound.set_muted(false)
	check(not game.sound.speak("absent"), "fișier absent")
	game.sound.set_voice_volume(0.5)
	check(game.sound._effects_level == 1.0, "volum separat")
	game.sound.play_voice(load("res://assets/audio/page.wav"))
	check(game.sound.voice.playing, "probă WAV")
	await press()
	check(game.run.scene().id == "curte" and not game.sound.voice.playing, "poveste fără suprapunere")
	game.run.visit(1)
	game.render()
	await settle()
	check(game.find_child("Atelier", true, false).is_visible_in_tree(), "reluare hartă")
	check(game.meta.text.contains("Adaptare"), "marcaj adaptare")
	await press()
	check(game.run.scene().id == "curte" and game.run.beat_index == 0, "progres păstrat")
	check(game.start_showcase("fantana"), "reluare cu sunet")
	var fixture := "--wav-test" in OS.get_cmdline_user_args()
	if fixture:
		check(game.sound.voice.playing, "încărcare WAV prin ID")
	var choice: Button = game.actions.get_child(0)
	choice.pressed.emit()
	check(game.sound.voice.stream == null, "alegerea oprește vocea")
	await create_timer(0.03).timeout
	check(not game.run.choose(1) and game.run.choice_index == 0, "a doua alegere la 30 ms")
	for index in [1, 2, 3]:
		game.actions.get_child(0).pressed.emit()
		check(game.run.beat_index == index, "avans rapid")
		if fixture and index <= 2:
			var id: String = game.run.beat().voice_id
			check(game.sound.voice.playing and game.sound.voice.stream.resource_path.ends_with(id + ".wav"), "înlocuire " + id)
		elif not ResourceLoader.exists("res://assets/voice/" + game.run.beat().voice_id + ".wav"):
			check(game.sound.voice.stream == null, "fără rest audio")
	game.sound.set_muted(true)
	check(not game.sound.play_voice(load("res://assets/audio/page.wav")), "mute")
	await create_timer(0.25).timeout
