extends SceneTree

var game
var failures := 0
var hits := 0


func _initialize() -> void:
	exercise.call_deferred()


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func send(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)
	await process_frame
	await process_frame


func exercise() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.sound.set_muted(true)
	game.reduced_motion = true
	game.well_stage.lid_struck.connect(func(): hits += 1)
	for option in [KEY_1, KEY_2]:
		game.start_showcase("fantana")
		await send(KEY_X)
		await send(KEY_RIGHT)
		expect(game.art_only and game.run.choice_index < 0, "nu alege singur")
		for beat in 10:
			expect(game.art_only and not game.dialogue_panel.visible, "interfață ascunsă")
			expect(game.run.beat_index == beat, "pas " + str(beat))
			if beat in [0,5]:
				await send(option)
				expect(game.run.choice_index == (0 if option == KEY_1 else 1), "ramură")
			if beat == 2:
				expect(game.well_stage.shot == "cg02", "scară")
				expect(not game.copy.get_child(0).text.contains("trântește"), "fără anticipare")
				game.well_stage._sequence.custom_step(1.85)
				expect(game.copy.get_child(0).text.contains("apă"), "apă")
				game.well_stage._sequence.custom_step(0.96)
				expect(game.well_stage.shot == "cg03", "contact")
				game.well_stage._sequence.custom_step(1.0)
				expect(game.copy.get_child(0).text.contains("trântește"), "impact")
				expect(game.art.material != null, "fără fascicul")
				expect(game.well_stage.shot == "cg04", "captivitate")
			expect(not game.well_stage.is_processing(), "particule oprite")
			await send(KEY_RIGHT)
		expect(game.run.mode == "between" and not game.art_only, "ieșire")
	expect(hits == 2, "un impact pe parcurs")
	game.start_showcase("fantana")
	for i in 4:
		game.actions.get_child(0).pressed.emit()
	await create_timer(1.1).timeout
	expect(game.well_stage.shot == "cg05" and hits == 2, "fără impact întârziat după salt")
	game.queue_free()
	await create_timer(0.25).timeout
	print("FIN fără text ", failures)
	quit(1 if failures else 0)
