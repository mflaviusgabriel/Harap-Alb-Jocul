extends SceneTree


var failures: Array[String] = []


func _initialize() -> void:
	exercise.call_deferred()


func make_game() -> Control:
	var game: Control = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	return game


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func exercise() -> void:
	var title := await make_game()
	var menu_button := title.actions.get_child(1) as Button
	menu_button.pressed.emit()
	await process_frame
	expect(title.showcase_window.visible and title.showcase_automatic.has_focus(),
		"Meniul de prezentare se deschide și focalizează Demo automat")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	title.showcase_window.window_input.emit(cancel)
	await process_frame
	expect(not title.showcase_window.visible and menu_button.has_focus(), "Escape redă focusul din titlu")
	menu_button.pressed.emit()
	title.showcase_prologue.pressed.emit()
	await process_frame
	expect(title.run.mode == "prologue" and title.showcase_nav.visible and not title.showcase_window.visible,
		"Prologul se deschide din meniu și păstrează accesul la prezentare")
	title.showcase_nav.pressed.emit()
	var bear_button := title.showcase_prologue.get_parent().get_node("Checkpoint_urs") as Button
	bear_button.pressed.emit()
	await process_frame
	expect(title.run.mode == "fight" and title.run.boss_view().get("turn") == 1,
		"Poți comuta din prolog la urs fără să refaci jocul")
	title.showcase_nav.pressed.emit()
	title.showcase_return.pressed.emit()
	await process_frame
	expect(title.run.mode == "intro" and not title.showcase_nav.visible and title.reading_history.is_empty(),
		"Revenirea din prezentare păstrează meniul obișnuit")
	title.free()

	var well := await make_game()
	expect(well.start_showcase("fantana"), "Se poate deschide fântâna")
	expect(well.run.mode == "scene" and well.run.scene().id == "fantana",
		"Fântâna pornește din scena corespunzătoare")
	expect(well.run.beat_index == 0 and well.run.choice_index == -1,
		"Prima alegere de la fântână așteaptă jucătorul")
	expect(well.run.choose(0), "Poți cerceta prima opțiune de la fântână")
	var first_observation: String = well.run.observations.get("fantana/0", "")
	var first_feedback: String = well.run.feedback
	well.reset_run()
	well.start_showcase("fantana")
	expect(well.run.choose(1), "Poți cerceta și a doua opțiune de la fântână")
	var second_observation: String = well.run.observations.get("fantana/0", "")
	expect(not first_observation.is_empty() and not second_observation.is_empty()
		and first_observation != second_observation and first_feedback != well.run.feedback,
		"Cele două perspective dau indicii și observații distincte")
	well.free()

	var bear := await make_game()
	expect(bear.start_showcase("urs"), "Se poate deschide confruntarea")
	var boss: Dictionary = bear.run.boss_view()
	expect(bear.run.mode == "fight" and boss.get("hp") == 4 and boss.get("turn") == 1,
		"Confruntarea începe înainte de prima acțiune, cu rezistență întreagă")
	bear.free()

	var invalid := await make_game()
	var original: Variant = invalid.run
	expect(not invalid.start_showcase("necunoscut") and invalid.run == original and original.mode == "intro",
		"O destinație invalidă păstrează meniul și sesiunea originală")
	expect(original.start(), "Se poate începe capitolul după o destinație invalidă")
	expect(not invalid.start_showcase("fantana") and invalid.run == original and original.mode == "prologue"
		and not invalid.showcase_active,
		"Scurtătura păstrează capitolul deja pornit")
	invalid.free()

	var automatic := await make_game()
	automatic.start_guided_demo()
	var guide: Control = automatic.guide
	guide.set_process(false)
	expect(guide.visible and guide.step_index == 0 and not guide.finished, "Demo automat pornește din prolog")
	guide.sound_button.pressed.emit()
	expect(automatic.sound_muted and guide.sound_button.text == "Sunet oprit",
		"Sunetul poate fi oprit din proiecție")
	guide.advance_by(20.0)
	expect(automatic.run.scene().id == "fantana" and automatic.run.choice_index == -1,
		"La secunda 20 se vede alegerea de la fântână")
	automatic.actions.get_child(0).pressed.emit()
	expect(automatic.run.choice_index == -1, "Butonul de joc nu poate interveni în rularea automată")
	guide.toggle_pause()
	guide.advance_by(11.0)
	expect(guide.elapsed == 20.0 and automatic.run.choice_index == -1, "Pauza fixează cadrul și timpul")
	guide.toggle_pause()
	guide.advance_by(11.0)
	expect(automatic.run.choice_index == 0, "Demo-ul arată consecința alegerii fără click")
	guide.advance_by(16.0)
	expect(automatic.run.mode == "fight" and automatic.run.boss_view().get("turn") == 3,
		"La secunda 47 confruntarea arată năvala")
	guide.advance_by(37.0)
	expect(guide.elapsed == 84.0 and guide.finished and automatic.run.scene().id == "cerb",
		"Demo-ul se încheie exact după 84 de secunde de rulare, la Cerb")
	guide.stop()
	expect(not guide.visible and automatic.run.mode == "intro", "Ieșirea din demo redeschide meniul")
	automatic.free()

	if "--live-clock" in OS.get_cmdline_user_args():
		await measure_live()
	await create_timer(0.10).timeout

	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: punctele de pornire pentru demonstrație și sesiunea normală.")
	quit(0 if failures.is_empty() else 1)


func measure_live() -> void:
	var live := await make_game()
	var started := Time.get_ticks_msec()
	live.start_guided_demo()
	while not live.guide.finished and Time.get_ticks_msec() - started < 90000:
		await process_frame
	var milliseconds := Time.get_ticks_msec() - started
	expect(live.guide.finished and live.run.scene().id == "cerb" and abs(milliseconds - 84000) < 300,
		"Demo-ul automat live depășește toleranța de 300 ms")
	print("Timp măsurat în Godot pentru demo: %d ms" % milliseconds)
	live.free()
