extends SceneTree

var failed := false


func _initialize() -> void:
	exercise.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func exercise() -> void:
	var game = load("res://main.tscn").instantiate()
	game.player_controls = true
	root.add_child(game)
	await process_frame
	game.sound.set_muted(true)
	game.run.completed = 19
	game.run.scene_index = 19
	game.run.mode = "scene"
	game.run.beat_index = 1
	game.render()
	await process_frame
	var last: Texture2D = game.art.texture
	await press(KEY_ENTER)
	check(game.run.beat().id == "straja-ros_3" and game.art.texture != last, "Advance shows the chase")
	var outgoing := game.get_node_or_null("OutgoingPlate") as TextureRect
	check(outgoing != null and outgoing.texture == last and outgoing.visible
		and outgoing.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Dissolve retains the outgoing painting")
	check(game.sound._context == "night", "Night context during the watch")
	await press(KEY_ENTER)
	check(game.run.beat().id == "straja-ros_4", "Rapid Enter advances during dissolve")
	await create_timer(0.35).timeout
	check(outgoing != null and not outgoing.visible and outgoing.texture == null, "Dissolve releases old texture")
	game.reduced_motion = true
	await press(KEY_ENTER)
	check(game.run.beat().id == "straja-ros_5" and outgoing != null and not outgoing.visible,
		"Reduced motion cuts directly to the new painting")
	game.queue_free()
	await create_timer(0.3).timeout
	print("Direction failures ", int(failed))
	quit(1 if failed else 0)
