extends SceneTree

var game
var out := ""
var movie := false
var baseline := false
var failures := 0


func _initialize() -> void:
	exercise.call_deferred()


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func hold(seconds: float) -> void:
	if movie:
		for i in roundi(seconds * 24):
			await process_frame
	else:
		for i in 4:
			await process_frame


func shot(tag: String) -> void:
	if out == "" or movie or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print(tag, " ", img.get_size())
	expect(img.save_png(out.path_join(tag + ".png")) == OK, "salvare")


func exercise() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		movie = movie or a == "--film"
		baseline = baseline or a == "--before"
	if "--fullhd" in OS.get_cmdline_user_args():
		root.borderless = true
		root.size = Vector2i(1920,1080)
		await process_frame
	print("Window ", root.size)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.reduced_motion = not movie
	if not movie:
		game.sound.set_muted(true)
	for route in (1 if movie or baseline else 4):
		var first := 1 if movie else route % 2
		var second := 1 if movie else int(route / 2)
		expect(game.start_showcase("fantana"), "checkpoint")
		for beat in 10:
			expect(game.run.beat_index == beat, "ordine")
			await hold([5.0, 5.5, 7.0, 4.5, 5.0, 6.0, 3.0, 4.0, 6.0, 6.0][beat])
			if not movie and not baseline:
				if route == 0 and beat in [0,1,2,4]:
					await shot("start" + str(beat))
				if game.well_stage._sequence.is_valid():
					game.well_stage._sequence.custom_step(8)
				await hold(0)
			if game.reading_scroll.get_v_scroll_bar().visible:
				expect(false, "derulare " + str(beat))
			if route == 0:
				await shot("b%02d" % beat)
			if not baseline:
				if beat in [1, 2, 3, 7, 8]:
					var expected := {1:"cg02", 2:"cg04", 3:"cg05", 7:"cg06", 8:"cg07"}
					expect(game.art.texture.resource_path.ends_with(expected[beat] + ".png"), "cadru " + str(beat))
				if beat == 0:
					expect(game.stage_sprite.texture.resource_path.ends_with("s2.png"), "invitație")
				if not movie:
					game.toggle_art_view()
					await hold(0)
					expect(not game.dialogue_panel.visible and not game.quick_menu.visible, "art only")
					if route == 0:
						await shot("x%02d" % beat)
					game.toggle_art_view()
					await hold(0)
			if beat in [0,5]:
				var option := first if beat == 0 else second
				game.actions.get_child(option).grab_focus()
				await hold(0.9)
				game.actions.get_child(option).pressed.emit()
				await hold(5.5)
				expect(game.run.choice_index == option, "opțiune")
				if not baseline and beat == 0:
					if not movie:
						await shot("reaction" + str(option))
						game.well_stage._sequence.custom_step(8)
						await hold(0)
					expect(game.well_stage.shot == ("cg08" if option == 0 else "cg01"), "detaliu distinct")
				if route < 2 or beat == 5 and route == 2:
					await shot("f%d-%d" % [beat, option])
			game.actions.get_child(0).pressed.emit()
		await hold(2.5)
		expect(game.run.mode == "between" and game.run.observations.size() == 2, "convergență")
		if route == 0:
			await shot("final")
			var link: Button = game.find_child("Atelier", true, false)
			link.grab_focus()
			await hold(1)
			link.pressed.emit()
			await hold(4)
			await shot("atelier")
			game.workshop.options[0].grab_focus()
			game.workshop.options[0].pressed.emit()
			await hold(3)
			await shot("selected")
			game.workshop.forward.pressed.emit()
			await hold(8)
			await shot("compared")
			if not movie:
				game.workshop.finish()
				await hold(0.1)
		if not movie:
			game.actions.get_child(0).pressed.emit()
			await hold(0)
			expect(game.run.scene().id == "curte", "revenire")
	game.sound.set_muted(true)
	game.queue_free()
	await create_timer(0.3).timeout
	print("FIN verificări ", failures)
	quit(1 if failures else 0)
