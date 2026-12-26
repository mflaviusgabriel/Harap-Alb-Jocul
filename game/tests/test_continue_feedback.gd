extends SceneTree

var failures := 0


func _initialize() -> void:
	exercise.call_deferred()


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func click(control: Button) -> bool:
	var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	var hit := root.gui_get_hovered_control() == control
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	return hit


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)


func exercise() -> void:
	root.notify_mouse_entered()
	var game = load("res://main.tscn").instantiate()
	game.player_controls = true
	root.add_child(game)
	await process_frame
	game.sound.set_muted(true)
	game.reduced_motion = true
	game.player.store.directory = "user://test-feedback-%d" % OS.get_process_id()

	for sample in [
		["codru", "codru_3", "codru_4", Vector2i(771, 511)],
		["cerb", "cerb_4", "cerb_5", Vector2i(1280, 800)],
		["pod-furnici", "pod-furnici_2", "pod-furnici_3", Vector2i(1280, 800)],
	]:
		root.size = sample[3]
		for keyboard in [false, true]:
			game.reset_run()
			game.run.mode = "scene"
			game.run.scene_index = game.chapter.scenes.find_custom(
				func(scene: Dictionary) -> bool: return scene.id == sample[0])
			game.run.completed = game.run.scene_index
			game.run.beat_index = game.run.scene().beats.find_custom(
				func(beat: Dictionary) -> bool: return beat.id == sample[1])
			game.render()
			await process_frame
			await process_frame
			expect(click(game.actions.get_child(0)), "%s choice receives mouse input" % sample[1])
			await process_frame
			await process_frame
			expect(game.run.choice_index == 0 and not game.run.feedback.is_empty(),
				"%s shows choice feedback" % sample[1])
			var forward := game.actions.get_child(0) as Button
			expect(forward.text.begins_with("Continuă"), "%s shows Continue" % sample[1])
			expect(forward.has_focus(), "%s Continue receives focus" % sample[1])
			if keyboard:
				press(KEY_LEFT)
				await process_frame
				expect(not forward.is_visible_in_tree(), "%s live action is hidden in review" % sample[1])
				expect(click(game.inline_continue), "%s review Continue receives mouse input" % sample[1])
				await process_frame
				expect(forward.has_focus() and game.run.beat().id == sample[1],
					"%s review restores focus and preserves feedback" % sample[1])
				press(KEY_ENTER)
			else:
				var button_rect := forward.get_global_rect()
				var scroll_rect: Rect2 = game.reading_scroll.get_global_rect()
				var copy_rect: Rect2 = game.copy.get_global_rect()
				var hit := click(forward)
				print(sample[1], " window=", root.size, " button=", button_rect,
					" text=", copy_rect, " scroll=", scroll_rect, " hit=", hit)
				expect(copy_rect.position.y >= scroll_rect.position.y and copy_rect.end.y <= scroll_rect.end.y,
					"%s shows the full passage and feedback at the reported size" % sample[1])
				expect(hit, "%s Continue receives mouse input" % sample[1])
			expect(game.run.beat().id == sample[2], "%s advances with %s" % [
				sample[1], "Enter" if keyboard else "a click",
			])
	game.queue_free()
	await process_frame
	await process_frame
	print("Continue feedback failures ", failures)
	quit(1 if failures else 0)
