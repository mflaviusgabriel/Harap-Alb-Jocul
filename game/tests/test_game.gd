extends SceneTree

const StageChecks = preload("res://tests/stage_checks.gd")

var failures := 0


func _initialize() -> void:
	exercise.call_deferred()


func expect(condition: bool, detail: String) -> void:
	if not condition:
		failures += 1
		push_error(detail)


func click(game: Control, index := 0) -> void:
	if game.actions.get_child_count() <= index:
		expect(false, "Acțiunea cerută lipsește: %d" % index)
		return
	game.actions.get_child(index).pressed.emit()
	await process_frame


func capture(tag: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--captures="):
			await RenderingServer.frame_post_draw
			var path := argument.trim_prefix("--captures=").path_join("godot-" + tag + ".png")
			expect(root.get_texture().get_image().save_png(path) == OK, "Nu se poate scrie captura " + tag)


func keyboard_action(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await process_frame


func keyboard_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)
	await process_frame


func click_dialogue_text(game: Control) -> void:
	var text := game.copy.get_child(0) as Label
	var location := text.get_global_transform_with_canvas() * (text.size / 2.0)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = location
		event.global_position = location
		root.push_input(event, true)
	await process_frame


func boss_action(game: Control, id: String) -> void:
	var options: Array = game.run.boss_view().actions
	for index in options.size():
		if options[index].id == id:
			await click(game, index)
			if id == "observe":
				expect(game.battle_busy, "Animația blochează a doua comandă până la contact")
				game.take_battle_turn(index)
			while game.battle_busy:
				await process_frame
			return
	expect(false, "Acțiunea de confruntare lipsește: " + id)


func exercise() -> void:
	if DisplayServer.get_name() == "headless":
		root.notify_mouse_entered()
	var game: Control = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var content: Dictionary = game.chapter
	expect(!content.is_empty(), "Povestea se încarcă")
	expect(game.art.texture != null and game.map_buttons.size() == content.scenes.size(), "Se încarcă ilustrația și harta")
	expect(game.map_buttons[0].disabled and not game.run.visit(3), "Locurile rămân blocate în prolog")
	expect(game.actions.get_child(0).has_focus(), "Butonul de start primește focus")
	expect(game.actions.get_child(0).size.x >= 120 and game.reading_scroll.scroll_vertical == 0,
		"Meniul arată simultan titlul și butonul de start")
	await capture("titlu")
	game.actions.get_child(1).pressed.emit()
	await process_frame
	expect(game.showcase_window.visible, "Modul de prezentare se poate deschide din titlu")
	await capture("prezentare")
	game.showcase_automatic.pressed.emit()
	game.guide.set_process(false)
	game.guide.advance_by(47.0)
	await process_frame
	await capture("demo-urs")
	game.guide.stop()
	await process_frame
	game.actions.get_child(0).grab_focus()
	await keyboard_action("ui_accept")
	expect(game.run.mode == "prologue", "Startul prin tastatură")
	expect(game.art.texture.resource_path.ends_with("/prolog-scrisoare.webp"), "Primul cadru este scrisoarea")
	expect(game.reading_scroll.scroll_vertical == 0, "Primul pasaj încape în caseta prologului")
	await capture("prolog-scrisoare")
	await click_dialogue_text(game)
	expect(game.run.beat_index == 1, "Clickul pe narațiune înaintează o singură replică")
	if failures > 0:
		quit(1)
		return
	for _step in range(1, content.prologue.size()):
		var prologue_art: String = content.prologue[_step].art
		expect(game.art.texture.resource_path.ends_with("/" + prologue_art + ".webp"),
			"Artă pentru etapa de prolog " + prologue_art)
		expect(game.reading_scroll.scroll_vertical == 0, "Pasajul prologului încape la " + prologue_art)
		await capture(prologue_art)
		await click(game)
	expect(not game.map_buttons[0].disabled and game.map_buttons[4].disabled, "Ordinea deblocării hărții")
	game.contents_button.pressed.emit()
	await process_frame
	expect(game.contents.visible, "Cuprinsul se deschide din pagina de lectură")
	await capture("cuprins")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	game.contents.window_input.emit(cancel)
	await process_frame
	expect(not game.contents.visible and game.contents_button.has_focus(), "Escape închide cuprinsul și redă focusul")
	for scene_index in range(5):
		if scene_index > 0:
			game.map_buttons[scene_index].pressed.emit()
			await process_frame
		if scene_index == 1:
			var bounds := Rect2(Vector2.ZERO, game.size)
			var problems := StageChecks.layout_errors(bounds, game.art.get_global_rect(),
				game.dialogue_panel.get_global_rect(), game.actions.get_global_rect())
			expect(problems.is_empty(), "Așezarea la fântână: " + str(problems))
			expect(game.stage_sprite.visible and game.stage_sprite.texture != null,
				"Spânul apare pe scenă, în fața fântânii")
			await capture("fantana")
			expect(game.nameplate.visible and game.quick_menu.visible
				and game.nameplate.position.y < game.dialogue_panel.position.y,
				"Numele plutește deasupra dialogului, iar comenzile sunt vizibile")
			await keyboard_key(KEY_X)
			expect(game.art_only and not game.dialogue_panel.visible and not game.choice_overlay.visible
				and not game.quick_menu.visible and game.art.visible, "X ascunde doar interfața")
			await capture("fantana-ilustratie")
			var restore_click := InputEventMouseButton.new()
			restore_click.button_index = MOUSE_BUTTON_LEFT
			restore_click.position = Vector2(110, 110)
			root.push_input(restore_click)
			await process_frame
			expect(not game.art_only and game.choice_overlay.visible and game.run.choice_index == -1
				and game.actions.get_child(0).has_focus(), "Clickul readuce alegerea și focusul fără să avanseze")
			game.hide_button.pressed.emit()
			await keyboard_key(KEY_X)
			expect(not game.art_only and game.nameplate.visible, "X readuce și plăcuța vorbitorului")
		for beat in content.scenes[scene_index].beats:
			if beat.get("speaker") == "Sfânta Duminică":
				await capture("dialog")
			if scene_index == 1 and beat.has("speaker"):
				expect(game.speaker_name.text == beat.speaker and game.reading_scroll.scroll_vertical == 0,
					"Numele și replica rămân vizibile deasupra butonului Continuă")
				await capture("span")
			if beat.has("choices"):
				expect(not game.run.next(), "Alegere obligatorie înainte de continuare")
				if scene_index == 1:
					if game.run.beat_index == 0:
						await click_dialogue_text(game)
						expect(game.run.choice_index == -1 and game.run.beat_index == 0,
							"Clickul pe replică păstrează o alegere în așteptare")
					await keyboard_action("ui_up")
					expect(game.actions.get_child(1).has_focus(), "Săgeata urcă circular la ultima alegere")
					await keyboard_action("ui_down")
					expect(game.actions.get_child(0).has_focus(), "Săgeata coboară circular la prima alegere")
					await keyboard_action("ui_down")
					await keyboard_action("ui_accept")
				else:
					await click(game, 1)
				expect(not game.run.feedback.is_empty(), "Alegerea afișează feedback")
			await click(game)
		if scene_index == 1:
			expect(game.run.notes == ["fantana", "spanul"], "Două fișe după fântână")
	expect(game.run.mode == "fight" and game.run.completed == 4, "Intrare în confruntare")
	expect(game.art.texture.resource_path.ends_with("/urs-arena.webp") and game.battle_stage.visible,
		"Confruntarea începe în arenă")
	await boss_action(game, "observe")
	expect(game.run.boss_view().turn == 2, "Două apăsări rapide rezolvă o singură tură")
	await boss_action(game, "gather")
	var before_reading: Dictionary = game.run.boss_view()
	expect(before_reading.awake and before_reading.hp == 4, "Ursul s-a trezit, cu rezistență întreagă")
	expect(game.art.texture.resource_path.ends_with("/urs-arena.webp") and game.battle_stage.visible,
		"Năvala păstrează arena și actorii separați")
	var pages: int = game.reading_history.size()
	game.history_button.pressed.emit()
	await process_frame
	expect(game.history_window.visible and game.history_pages.get_child_count() == pages * 3, "Recitește afișează doar paginile văzute")
	await capture("reciteste")
	game.history_window.window_input.emit(cancel)
	await process_frame
	expect(not game.history_window.visible and game.history_button.has_focus(), "Escape redă focusul după Recitește")
	expect(game.run.boss_view() == before_reading, "Istoricul păstrează tura și rezistența")
	game.map_buttons[0].pressed.emit()
	await process_frame
	expect(game.run.mode == "revisit", "Scenă anterioară deschisă")
	await click(game)
	expect(game.run.boss_view() == before_reading and game.reading_history.size() == pages, "Recitirea scenei păstrează tura și istoricul")
	await capture("urs")
	await boss_action(game, "guard")
	expect(game.run.boss_view().hp == 4, "Garda protejează rezistența")
	expect(game.run.boss_view().phase_id == "opening", "Garda deschide răgazul în arenă")
	await capture("gard")
	await boss_action(game, "throw_hide")
	expect(game.run.boss_view().stagger == 1, "Pielea acordă o singură tură de scăpare")
	expect(game.run.boss_view().phase_id == "stagger", "Distragerea schimbă postura ursului")
	await capture("recul")
	await boss_action(game, "escape")
	expect(game.run.mode == "ending", "Epilog înainte de recapitulare")
	expect(game.art.texture.resource_path.ends_with("/ostrov.webp"), "Primul cadru din epilog revine la Ostrov")
	for _step in content.ending:
		await click(game)
	expect(game.run.completed == 5 and game.run.notes.size() == 4 and not game.run.start_quiz(),
		"Prima probă deblochează continuarea înainte de quiz")
	for scene_index in range(5, content.scenes.size()):
		await click(game)
		expect(game.run.scene().id == content.scenes[scene_index].id, "Ordinea scenelor noi este păstrată")
		if scene_index >= 7:
			var plate: String = game.run.beat().get("art", game.run.scene().art)
			expect(game.art.texture != null and game.art.texture.resource_path.ends_with("/" + plate + ".webp"),
				"Scena nouă are decorul ei")
			await capture(String(game.run.scene().id))
		for beat in content.scenes[scene_index].beats:
			if beat.has("listener"):
				expect(game.stage_listener.visible, "Ascultătorul apare în stratul său")
				if scene_index < 7 or beat.has("actor"):
					expect(game.stage_sprite.visible, "Vorbitorul uman apare în stratul său")
				expect(game.speaker_name.text == beat.speaker and game.reading_scroll.scroll_vertical == 0,
					"Numele rămâne vizibil în dialog după mutarea focusului")
				await capture("replica-" + String(game.run.scene().id))
			if beat.id == "cerb_4":
				expect(game.art.texture.resource_path.ends_with("/ascunzatoare.webp"),
					"Ascunzătoarea este afișată în timpul alegerii")
				await capture("cerb-alegere")
			if beat.has("choices"):
				if scene_index >= 7:
					await capture("alegere-" + String(game.run.scene().id))
				await click(game, 1)
				expect(not game.run.feedback.is_empty(), "Alegerea din continuare oferă feedback")
			await click(game)
	expect(game.run.completed == content.scenes.size() and game.run.notes.has("putere") and game.run.notes.has("rabdare")
		and game.run.notes.has("furnici") and game.run.notes.has("albine"),
		"Evaluarea se deschide după ultima scenă, cu fișele obținute")
	game.journal_button.pressed.emit()
	await process_frame
	expect(game.journal.visible and game.run.notes.size() >= 8 and game.run.observations.size() >= 4
		and game.journal_notes.find_child("Source_fantana_0", false, false) != null,
		"Jurnalul afișează toate fișele și 4 observații")
	game.journal.window_input.emit(cancel)
	await process_frame
	expect(not game.journal.visible and game.journal_button.has_focus(), "Escape închide jurnalul și redă focusul")
	await click(game)
	for index in content.quiz.size():
		var correct := int(content.quiz[index].answer)
		await click(game, (correct + 1) % 3 if index == 1 else correct)
		expect(not game.run.answer(correct), "Un singur răspuns înregistrat pentru fiecare întrebare")
		await click(game)
	expect(game.run.mode == "results" and game.run.score() == content.quiz.size() - 1, "Scorul include doar răspunsurile corecte")
	await capture("eseu")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	game.essay_input.gui_input.emit(tab)
	await process_frame
	expect(not game.essay_input.has_focus(), "Tab poate părăsi câmpul de eseu")
	game.run.essay = "Un argument de test."
	game.map_buttons[3].pressed.emit()
	await click(game)
	expect(game.run.mode == "results" and game.run.essay == "Un argument de test.", "Exercițiul persistă la recitire")
	game.reset_run()
	expect(game.run.mode == "intro" and game.run.notes.is_empty() and game.run.answers.is_empty(), "Reluarea golește sesiunea")
	expect(game.reading_history.is_empty() and game.history_button.disabled, "Reluarea golește istoricul")
	game.sound.set_muted(true)
	await create_timer(0.10).timeout
	game.free()
	await create_timer(0.10).timeout
	if failures == 0:
		print("PASS: harta, tastatura, scenele, confruntarea, jurnalul, quizul, eseul și reluarea.")
	quit(1 if failures else 0)
