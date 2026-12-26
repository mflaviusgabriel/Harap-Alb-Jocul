extends SceneTree

const FINAL_TEXT := "Înfășori cele două aripi în aceeași pânză. La nevoie, vei putea chema furnicile și albinele, iar acum drumul spre Împăratul Roș intră din nou în codru."
var failures := 0


func _initialize() -> void:
	exercise.call_deferred()


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func click(button: Button) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func exercise() -> void:
	root.notify_mouse_entered()
	var launcher = load("res://launcher.tscn").instantiate()
	launcher.arguments = PackedStringArray(["--menu", "--reduced"])
	launcher.settings_path = "user://test-chapter-intro-%d.cfg" % OS.get_process_id()
	root.add_child(launcher)
	await process_frame
	launcher._on_action("start")
	var game = launcher.game
	game.sound_muted = true
	game.sound.set_muted(true)
	game.reduced_motion = true
	var store = game.player.store
	var saves := "user://test-chapter-%d" % OS.get_process_id()
	store.directory = saves
	var poiana_index: int = game.chapter.scenes.find_custom(func(scene: Dictionary) -> bool:
		return scene.id == "poiana-albine")
	var has_continuation: bool = poiana_index + 1 < game.chapter.scenes.size()
	for branch in [0, 1]:
		game.reset_run()
		game.run.mode = "scene"
		game.run.scene_index = poiana_index
		game.run.completed = game.run.scene_index
		game.run.beat_index = 1
		game.render()
		await process_frame
		await process_frame
		await click(game.actions.get_child(branch))
		var observation: String = game.run.beat().choices[branch].observation
		expect(game.run.observations.values().has(observation), "Poiana preserves the branch observation")
		for i in 3:
			await press(KEY_ENTER)
		expect(game.run.beat().id == "poiana-albine_5" and game.copy.get_child(0).text == FINAL_TEXT,
			"both branches show the approved closing passage")
		var poiana: Texture2D = game.art.texture
		await press(KEY_ENTER)
		expect(game.run.mode == "between" and game.run.completed == 10
			and game.art.texture == poiana and game.heading.text == "Capitol încheiat",
			"completion preserves the Poiana plate and signals the end")
		for dimensions in [Vector2i(1280, 800), Vector2i(960, 600), Vector2i(1280, 720)]:
			root.size = dimensions
			await process_frame
			await process_frame
			var start := game.actions.get_child(0) as Button
			print("Chapter at ", dimensions, " viewport=", root.get_visible_rect(), " panel=",
				game.dialogue_panel.get_global_rect(), " action=", start.get_global_rect(),
				" focus=", start.has_focus())
			expect(start.has_focus() and root.get_visible_rect().encloses(start.get_global_rect()),
				"recap action is visible and focused at %s" % dimensions)
		if branch == 1 and not has_continuation:
			await press(KEY_ENTER)
		else:
			await click(game.actions.get_child(1 if has_continuation else 0))
		expect(game.run.mode == "quiz" and game.run.answers.is_empty(), "one input starts recap")
		for i in game.run.quiz_limit():
			await press(KEY_ENTER)
			await press(KEY_ENTER)
		expect(game.run.mode == "results" and game.essay_input.has_focus(), "quiz opens the focused essay")
		if not is_instance_valid(game.essay_input):
			break
		var draft := "  Două aripi.\nUn argument cu diacritice: furnică.  " if branch == 0 else ""
		game.essay_input.insert_text_at_caret(draft)
		await process_frame
		await press(KEY_TAB)
		var model := root.gui_get_focus_owner() as Button
		expect(model != null and model.text == "Vezi un model de răspuns", "Tab reaches the model")
		if model != null:
			await press(KEY_ENTER)
			expect(model.text == "Ascunde modelul", "model opens")
			await press(KEY_ENTER)
		await press(KEY_TAB)
		var leave := root.gui_get_focus_owner() as Button
		if leave == null or leave.text != "Salvează și revino la meniu":
			expect(false, "Tab reaches Save and return to menu")
			continue
		var before: Dictionary = game.player.capture()
		if branch == 0:
			# A regular file in place of the save directory makes writes fail deterministically.
			var blocked := saves + "-blocked"
			var file := FileAccess.open(blocked, FileAccess.WRITE)
			file.close()
			store.directory = blocked
			await press(KEY_ENTER)
			expect(not launcher.in_menu and game.essay_input.text == draft and game.essay_input.editable
				and not game.player.notification.text.is_empty(), "write failure leaves the draft and explains retry")
			store.directory = saves
			DirAccess.remove_absolute(blocked)
		await press(KEY_ENTER)
		expect(launcher.in_menu and not game.visible, "successful save returns to The Living Book")
		var latest: Dictionary = store.latest()
		var persisted: Dictionary = latest.get("data", {}).get("player", {})
		expect(persisted == JSON.parse_string(JSON.stringify(before)),
			"exit writes results and exact draft to disk")
		expect(store.slots("auto").any(func(slot: String) -> bool:
			return store.read(slot).get("data", {}) == latest.get("data", {})), "exit uses an autosave slot")
		if launcher.in_menu:
			launcher._on_action("continue")
			await process_frame
			expect(game.run.mode == "results" and game.essay_input.text == draft, "Continue restores the essay")
			if has_continuation:
				var answers: Array = game.run.answers.duplicate()
				await click(game.actions.get_child(1))
				expect(game.run.mode == "scene" and game.run.scene_index == poiana_index + 1
					and game.run.essay == draft and game.run.answers == answers,
					"restored Poiana results continue with the same draft and answers")
				await finish_story(game, branch, draft)
	launcher.queue_free()
	await create_timer(.3).timeout
	print("Chapter end failures ", failures)
	quit(1 if failures else 0)


func finish_story(game, branch: int, draft: String) -> void:
	var encounters: Array[String] = []
	var twins := ""
	var intermediate_pauses := 0
	for step in 120:
		if game.run.mode == "between":
			if game.run.completed == 26:
				break
			intermediate_pauses += 1
			await press(KEY_ENTER)
			continue
		var beat: Dictionary = game.run.beat()
		var plate: String = game.art.texture.resource_path
		if game.run.beat_index == 0 and game.run.scene_index < 15:
			encounters.append(plate)
		match beat.id:
			"naframa-ros_1":
				twins = plate
			"naframa-ros_5":
				expect(plate != twins, "The handkerchief gesture must be visible at the choice")
				expect(game.actions.get_parent() == game.dialogue_footer
					and game.actions.get_global_rect().position.y > 580.0 and not game.choice_shade.visible,
					"Choices leave the handkerchief and faces clear")
			"invierea_3":
				expect(plate.ends_with("/juramant.webp"), "Mutual oath precedes the wedding")
		if beat.has("choices"):
			await click(game.actions.get_child(branch))
			expect(game.run.choice_index == branch and game.art.texture.resource_path == plate,
				"Choice and illustration survive feedback at " + beat.id)
		await press(KEY_ENTER)
		if game.run.mode == "between":
			expect(game.art.texture.resource_path == plate, "No visual rewind after " + beat.id)
	expect(encounters.size() == 5 and not encounters.has("res://assets/codru.webp")
		and encounters.all(func(path: String): return encounters.count(path) == 1), "Five distinct encounters after Poiana")
	expect(intermediate_pauses == 0, "After Poiana, the next episode opens without a second click")
	expect(game.run.mode == "between" and game.run.scene().id == "nunta"
		and game.heading.text == "Basm încheiat", "Only the wedding ends the tale")
	await press(KEY_ENTER)
	expect(game.run.answers.size() == 6 and game.run.quiz_limit() == 12, "Carry six answers forward")
	for i in 6:
		await press(KEY_ENTER)
		await press(KEY_ENTER)
	expect(game.run.mode == "results" and game.run.answers.size() == 12
		and game.essay_input.text == draft, "The final exercise keeps the earlier argument")
	for down in [true, false]:
		var period := InputEventKey.new()
		period.keycode = KEY_PERIOD
		period.unicode = 46
		period.pressed = down
		root.push_input(period, true)
	await process_frame
	expect(game.run.essay.count(".") == draft.count(".") + 1, "TextEdit accepts a typed period")
