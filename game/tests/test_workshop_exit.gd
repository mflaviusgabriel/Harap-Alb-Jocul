extends SceneTree

var failures := 0
var path := "user://options-%s.cfg" % OS.get_process_id()
var saves := "user://exit-%s" % OS.get_process_id()


func _initialize() -> void:
	exercise.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func launch():
	var launcher = load("res://launcher.tscn").instantiate()
	launcher.settings_path = path
	launcher.arguments = PackedStringArray(["--menu"])
	root.add_child(launcher)
	return launcher


func exercise() -> void:
	var shell = launch()
	shell._on_action("replay")
	var score = shell.film.score
	shell.film.t = 10.1
	shell.bar.find_children("*","CheckBox",true,false)[1].button_pressed = true
	check(shell.film.score == score and shell.film.t == 10.1, "Motion preference must not restart narration")
	shell.bar.find_children("*","CheckBox",true,false)[1].button_pressed = false
	shell._finish()
	shell._on_action("settings")
	shell.level.value = 35
	shell._dismiss()
	shell._load_game()
	var game = shell.game
	game.player.store.directory = saves
	shell._load_game()
	check(game.sound._muted, "A menu load dialog must not start a second soundtrack")
	shell._on_action("start")
	check(is_equal_approx(game.sound._music_level, .35), "Master volume reaches gameplay")
	var sliders: Array = game.audio_options.find_children("*","HSlider",true,false)
	sliders[-1].value = .5
	game.toggle_sound()
	game.audio_options.find_children("*","CheckButton",true,false)[0].button_pressed = true
	shell.queue_free()
	await process_frame
	shell = launch()
	shell._load_game()
	game = shell.game
	game.player.store.directory = saves
	shell._on_action("start")
	check(shell.reduced and game.reduced_motion and game.sound_muted and game.sound._muted,
		"Mute and motion survive restart")
	check(is_equal_approx(game.sound._voice_level, .175), "Voice mix survives restart")
	game.toggle_sound()
	game.run.mode = "results"
	game.run.completed = game.chapter.scenes.size()
	game.run.scene_index = game.run.completed - 1
	game.run.answers.resize(game.chapter.quiz.size())
	game.run.answers.fill(0)
	game.render()
	await process_frame
	game.essay_input.insert_text_at_caret("Ciornă nouă")
	var blocked := saves + "-blocked"
	FileAccess.open(blocked, FileAccess.WRITE).close()
	game.player.store.directory = blocked
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(not game._closing and not game.sound._muted and game.essay_input.text == "Ciornă nouă"
		and not game.player.notification.text.is_empty(), "Blocked close keeps sound and draft until retry")
	game.player.store.directory = saves
	if not game._closing:
		game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		check(game._closing and game.sound._muted, "Retry closes after saving")
		var saved: Dictionary = game.player.store.latest().data.player.state
		check(saved.essay_practice.drafts.argument == "Ciornă nouă", "Close writes the final keystroke")
		check(game.player.store.read("manual1").status == "empty", "Close preserves manual slots")
	print("Workshop exit failures ", failures)
	quit(1 if failures else 0)
