extends SceneTree

var game
var failures := 0
var capture_directory := ""


func _initialize() -> void:
	exercise.call_deferred()


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func click_button(button: Button, context: String) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = center
	root.push_input(move, true)
	var hovered := root.gui_get_hovered_control()
	var catches_pointer := hovered == button or (is_instance_valid(hovered) and button.is_ancestor_of(hovered))
	expect(catches_pointer and button.is_visible_in_tree() and not button.disabled,
		"%s: %s %s at %s hovered %s enabled %s" % [
			context, button.text, button.get_global_rect(), center, hovered, not button.disabled,
		])
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func exercise() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			capture_directory = argument.trim_prefix("--capture=")
	for dimensions in [Vector2i(1152, 720), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 768)]:
		root.size = dimensions
		game = load("res://main.tscn").instantiate()
		game.player_controls = true
		root.add_child(game)
		await process_frame
		game.sound.set_muted(true)
		expect(game.start_showcase("fantana"), "Open Fântâna")
		await process_frame
		await process_frame
		var label := "%sx%s" % [dimensions.x, dimensions.y]
		if not capture_directory.is_empty():
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			expect(image.save_png(capture_directory.path_join("fantana-%s.png" % label)) == OK,
				"%s: saved rendered opening frame" % label)
		var option_index := 0 if dimensions.x in [1152, 1920] else 1
		for i in 30:
			if not game.well_reading:
				break
			game.player.next_click = 0
			var beat: int = game.run.beat_index
			var choice: int = game.run.choice_index
			var frame: int = game.well_stage.frame_index
			if frame < game.well_stage.frame_queue.size():
				if game.choice_overlay.visible:
					var option := game.actions.get_child(option_index) as Button
					await click_button(option, "%s choice before last frame" % label)
					expect(game.run.choice_index == choice and game.run.beat_index == beat,
						"%s: a pending frame must not commit a choice" % label)
				else:
					await click_button(game.frame_button, "%s beat %s frame %s" % [label, beat, frame])
			else:
				var button := game.actions.get_child(option_index if game.choice_overlay.visible else 0) as Button
				await click_button(button, "%s beat %s choice %s" % [label, beat, choice])
				if choice == -1 and game.run.choice_index >= 0:
					expect(game.run.choice_index == option_index, "%s: the clicked choice is applied" % label)
			var changed: bool = (
				not game.well_reading or game.run.beat_index != beat
				or game.run.choice_index != choice or game.well_stage.frame_index != frame
			)
			expect(changed, "%s: no progression at beat %s choice %s frame %s" % [label, beat, choice, frame])
			if not changed:
				break
		expect(game.run.mode == "between", "%s: reached the end of Fântâna using mouse input" % label)
		game.queue_free()
		await process_frame
		await process_frame
	print("Well mouse failures %s" % failures)
	quit(1 if failures else 0)
