extends SceneTree

const LAUNCHER := preload("res://launcher.tscn")
var failures := 0
var path := "user://intro_test_%s.cfg" % OS.get_process_id()


class ControlsOnly extends "res://launcher.gd":
	func _ready() -> void:
		_build_controls()
		_reveal()


func _initialize() -> void:
	_exercise.call_deferred()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _launch(args: PackedStringArray) -> Control:
	var shell := LAUNCHER.instantiate()
	shell.arguments = args
	shell.settings_path = path
	root.add_child(shell)
	return shell


func _exercise() -> void:
	if "--menu-only" in OS.get_cmdline_user_args():
		var menu := _launch(["--menu"])
		await process_frame
		await process_frame
		_expect(menu.in_menu and menu.game == null, "Meniu direct")
		_expect(menu.film.buttons[0].visible, "Opțiunile meniului")
		await create_timer(0.3).timeout
		menu.queue_free()
		await process_frame
		quit(1 if failures else 0)
		return
	if "--controls-only" in OS.get_cmdline_user_args():
		var ui := ControlsOnly.new()
		root.add_child(ui)
		ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await process_frame
		await process_frame
		print("Toolbar ", ui.bar.get_global_rect(), " inside ", root.get_visible_rect())
		_expect(root.get_visible_rect().encloses(ui.bar.get_global_rect()), "Margini")
		var tab := InputEventKey.new()
		tab.keycode = KEY_TAB
		tab.pressed = true
		root.push_input(tab)
		await process_frame
		_expect(root.gui_get_focus_owner() is HSlider, "Tab spre volum")
		ui.queue_free()
		await process_frame
		quit(1 if failures else 0)
		return
	var legacy := ConfigFile.new()
	legacy.set_value("intro","seen",true)
	legacy.set_value("intro","volume",0.6)
	legacy.save(path)
	var shell := _launch([])
	await process_frame
	await process_frame
	_expect(shell.film != null and shell.voice == "V9" and shell.seen, "Preferințe vechi fără politică")
	_expect(is_equal_approx(shell.volume, .6), "Volumul vechi rămâne")
	_expect(root.get_visible_rect().encloses(shell.bar.get_global_rect()), "Margini")
	var row: HBoxContainer = shell.bar.get_child(0)
	row.get_child(1).value = 34
	row.get_child(2).button_pressed = false
	row.get_child(3).button_pressed = true
	await process_frame
	row.get_child(4).button_pressed = true
	await process_frame
	_expect(shell.reduced and shell.lite and not shell.film.subtitles, "Preferințe")
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	root.push_input(esc)
	await process_frame
	_expect(shell.in_menu and shell.game == null and not shell.bar.visible, "Esc")
	var menu: Control = shell.film
	menu.buttons[3].pressed.emit()
	await process_frame
	_expect(shell.bar.visible and shell.level.has_focus(), "Setări")
	row.get_child(3).button_pressed = false
	row.get_child(3).button_pressed = true
	root.push_input(esc)
	await process_frame
	_expect(shell.film == menu and not shell.bar.visible, "Închidere setări")
	_expect(menu.buttons[3].has_focus(), "Focus pe Setări")
	# Force the local visual clock only. The real audio timeline is checked in captures.
	for seconds in [0.4, 2.4, 4.5, 7.0, 10.5, 14.0, 16.5, 17.5]:
		shell.film.buttons[2].pressed.emit()
		var scene: Control = shell.film
		var score: Node = scene.score
		shell.film.t = seconds
		await process_frame
		_expect(not shell.in_menu and shell.game == null, "Reluare")
		var skip: Button = shell.close
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = skip.get_global_rect().get_center()
			root.push_input(click, true)
		await process_frame
		_expect(shell.in_menu and shell.film == scene, "Același cadru la %s" % seconds)
		_expect(shell.film.score == score, "Aceeași coloană sonoră")
	shell.film.buttons[2].pressed.emit()
	var final_scene: Control = shell.film
	var final_score: Node = final_scene.score
	final_scene.t = final_scene.end_line + 4.5
	await process_frame
	await process_frame
	_expect(shell.in_menu and shell.film == final_scene, "Final fără înlocuirea scenei")
	_expect(shell.film.score == final_score, "Continuitatea sunetului la final")
	current_scene = shell
	shell.film.buttons[1].pressed.emit()
	await process_frame
	await process_frame
	var game: Control = shell.game
	_expect(game.showcase_window.visible and not game.visible, "Prezentare")
	game.close_showcase()
	await process_frame
	await process_frame
	_expect(shell.in_menu and not game.visible, "Anularea prezentării")
	shell.film.buttons[0].pressed.emit()
	await process_frame
	_expect(shell.film == null and game.visible and game.run.mode == "prologue", "Joc")
	_expect(not auto_accept_quit, "În joc, închiderea trece prin salvare")
	game.reset_run()
	await process_frame
	await process_frame
	_expect(shell.in_menu and not game.visible and not game.can_process(), "Revenire")
	_expect(auto_accept_quit, "Meniul trebuie să se poată închide după revenire")
	shell.film.buttons[1].pressed.emit()
	await process_frame
	game.select_showcase("fantana")
	await process_frame
	await process_frame
	_expect(game.visible and shell.film == null, "Acces la fântână")
	game.sound.set_muted(true)
	current_scene = null
	await create_timer(0.3).timeout
	shell.queue_free()
	await process_frame
	shell = _launch([])
	_expect(shell.game == null and not shell.in_menu, "Politica implicită redă din nou")
	shell.intro_options.select(1)
	shell.intro_options.item_selected.emit(1)
	shell._finish()
	await process_frame
	shell.queue_free()
	await process_frame
	shell = _launch([])
	_expect(shell.game == null and shell.in_menu, "Doar prima pornire")
	_expect(shell.lite and shell.reduced and not shell.subtitles, "Opțiuni salvate")
	_expect(is_equal_approx(shell.volume, 0.34), "Volum salvat")
	shell.intro_options.select(2)
	shell.intro_options.item_selected.emit(2)
	await process_frame
	shell.queue_free()
	await process_frame
	shell = _launch([])
	_expect(shell.in_menu and shell.intro_policy == 2, "Introducere dezactivată")
	shell.fullscreen_check.button_pressed = true
	_expect(shell.fullscreen, "Fullscreen din setări")
	shell.queue_free()
	await process_frame
	shell = _launch([])
	_expect(shell.fullscreen and shell.fullscreen_check.button_pressed, "Fullscreen persistă după relansare")
	var f11 := InputEventKey.new()
	f11.keycode = KEY_F11
	f11.pressed = true
	root.push_input(f11)
	_expect(not shell.fullscreen and not shell.fullscreen_check.button_pressed, "F11 revine în fereastră")
	shell._on_action("start")
	_expect(not shell.game.fullscreen_check.button_pressed, "Setările jocului afișează starea curentă")
	shell.game.fullscreen_check.button_pressed = true
	_expect(shell.fullscreen, "Setările jocului activează fullscreen")
	root.push_input(f11)
	_expect(not shell.fullscreen and not shell.game.fullscreen_check.button_pressed, "F11 sincronizează setările jocului")
	shell._return_to_menu()
	shell._on_action("replay")
	_expect(not shell.in_menu, "Replay rămâne disponibil")

	await create_timer(0.3).timeout
	shell.queue_free()
	await process_frame
	for voice in ["V9", "OFF"]:
		shell = _launch(["--intro=" + voice, "--lite", "--reduced"])
		await process_frame
		_expect(shell.film != null and shell.voice == voice and shell.subtitles, voice)
		shell.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(0.3).timeout
	print("Launcher failures = ", failures)
	quit(1 if failures else 0)
