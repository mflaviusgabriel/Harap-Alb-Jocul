extends Control

const VOICES := ["V9", "OFF"]

var arguments := OS.get_cmdline_user_args()
var settings_path := "user://living_book_093.cfg"
var game: Control
var film: Control
var in_menu := false
var close: Button
var level: HSlider
var bar: PanelContainer
var idle: Timer
var voice := "V9"
var recording := false
var private_run := false
var reduced := false
var lite := false
var subtitles := true
var volume := 1.0
var muted := false
var mix := {"music":1.0, "effects":1.0, "voice":1.0}
var motion: CheckBox
var fullscreen_check: CheckBox
var fullscreen := false
var intro_input := false
var seen := false
var intro_policy := 0
var intro_options: OptionButton


func _ready() -> void:
	for arg in arguments:
		if arg == "--prezentare-automata" or arg.begins_with("--demo="):
			_load_game(false)
			return
		if arg.begins_with("--intro="):
			var choice := arg.trim_prefix("--intro=").to_upper()
			voice = choice if choice in VOICES else "OFF"
			private_run = true
	recording = "--film" in arguments
	private_run = private_run or recording
	var prefs := ConfigFile.new()
	if not private_run and prefs.load(settings_path) == OK:
		seen = prefs.get_value("intro", "seen", false) == true
		var setting: Variant = prefs.get_value("intro", "policy", 0)
		if setting is int and setting in [0,1,2]:
			intro_policy = setting
		reduced = prefs.get_value("intro", "reduced", false) == true
		lite = prefs.get_value("intro", "lite", false) == true
		fullscreen = prefs.get_value("display", "fullscreen", false) == true
		subtitles = prefs.get_value("intro", "subtitles", true) == true
		volume = _level(prefs.get_value("intro", "volume", 1.0))
		muted = prefs.get_value("audio", "muted", false) == true
		for key in mix:
			mix[key] = _level(prefs.get_value("audio", key, 1.0))
	reduced = reduced or "--reduced" in arguments
	lite = lite or "--lite" in arguments
	_build_controls()
	_apply_fullscreen(fullscreen)
	_play(not private_run and (intro_policy == 2 or (intro_policy == 1 and seen) or "--menu" in arguments))


func _level(value: Variant) -> float:
	return clampf(value, 0.0, 1.0) if (value is float or value is int) and is_finite(value) else 1.0


func _save() -> void:
	if private_run:
		return
	var prefs := ConfigFile.new()
	prefs.set_value("intro", "seen", seen)
	prefs.set_value("intro", "policy", intro_policy)
	prefs.set_value("intro", "reduced", reduced)
	prefs.set_value("intro", "lite", lite)
	prefs.set_value("intro", "subtitles", subtitles)
	prefs.set_value("intro", "volume", volume)
	prefs.set_value("display", "fullscreen", fullscreen)
	prefs.set_value("audio", "muted", muted)
	for key in mix:
		prefs.set_value("audio", key, mix[key])
	if prefs.save(settings_path) != OK:
		push_warning("Preferințele introducerii nu au putut fi salvate.")


func _sync_game() -> void:
	var levels := mix.duplicate()
	levels.master = volume
	game.apply_preferences(levels, muted, reduced)


func _apply_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	var window := get_tree().root
	var mode := Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED
	if window.mode != mode:
		window.mode = mode
	if fullscreen_check:
		fullscreen_check.set_pressed_no_signal(enabled)
	if game and game.fullscreen_check:
		game.fullscreen_check.set_pressed_no_signal(enabled)


func _set_fullscreen(enabled: bool) -> void:
	_apply_fullscreen(enabled)
	_save()


func _fullscreen_key(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		if not event.echo:
			_set_fullscreen(not fullscreen)
		get_viewport().set_input_as_handled()
		return true
	return false


func _update_options() -> void:
	volume = game.levels.master
	muted = game.sound_muted
	reduced = game.reduced_motion
	for key in mix:
		mix[key] = game.levels[key]
	if bar:
		level.set_value_no_signal(0.0 if muted else volume * 100)
		motion.set_pressed_no_signal(reduced)
	_save()


func _load_game(interactive := true) -> void:
	if game:
		_sync_game()
		return
	game = load("res://main.tscn").instantiate()
	game.player_controls = not "--prezentare-automata" in arguments
	add_child(game)
	if interactive:
		_sync_game()
		game.preferences_changed.connect(_update_options)
		game.fullscreen_check.set_pressed_no_signal(fullscreen)
		game.fullscreen_check.toggled.connect(_set_fullscreen)
		game.audio_options.window_input.connect(_fullscreen_key)
	if game.player_controls:
		game.return_to_menu_requested.connect(_return_to_menu)
		game.player.loaded.connect(_enter_game)
		game.player.slot_window.visibility_changed.connect(func():
			if in_menu and film and not game.player.slot_window.visible:
				film.set_menu_enabled(true)
				film.buttons[7].grab_focus.call_deferred()
		)
	if not interactive:
		if get_tree().current_scene == self:
			get_tree().auto_accept_quit = false
		return
	game.hide()
	game.sound.set_muted(true)
	game.actions.child_order_changed.connect(_refresh_menu, CONNECT_DEFERRED)
	game.showcase_window.visibility_changed.connect(_refresh_menu, CONNECT_DEFERRED)
	game.guide.visibility_changed.connect(_refresh_menu, CONNECT_DEFERRED)


func _refresh_menu() -> void:
	if not game or game.showcase_window.visible:
		return
	if game.run.mode != "intro" or game.guide.visible:
		if film:
			_enter_game()
	elif not film:
		game.hide()
		game.sound.set_muted(true)
		game.process_mode = Node.PROCESS_MODE_DISABLED
		_play(true)
	elif game.can_process():
		game.process_mode = Node.PROCESS_MODE_DISABLED
		film.set_menu_enabled(true)
		film.buttons[1].grab_focus.call_deferred()


func _return_to_menu() -> void:
	if not bar:
		_build_controls()
	game.reset_run()
	_refresh_menu()


func _enter_game() -> void:
	if get_tree().current_scene == self:
		get_tree().auto_accept_quit = false
	in_menu = false
	_retire_film()
	game.show()
	game.sound.set_muted(game.sound_muted)
	game.focus_first_action.call_deferred()


func _on_action(id: String) -> void:
	if not in_menu or bar.visible:
		return
	match id:
		"start", "guide":
			film.set_menu_enabled(false)
			_load_game()
			game.process_mode = Node.PROCESS_MODE_INHERIT
			if id == "start":
				_enter_game()
				game.actions.get_child(0).pressed.emit()
			else:
				game.actions.get_child(1).pressed.emit()
		"continue", "load":
			_load_game()
			game.process_mode = Node.PROCESS_MODE_INHERIT
			if id == "continue":
				if not game.player.resume_latest():
					film.set_menu_enabled(false)
					game.player.open_slots(false)
			else:
				film.set_menu_enabled(false)
				game.player.open_slots(false)
		"settings":
			film.set_menu_enabled(false)
			intro_options.show()
			close.text = "Închide   ·   Esc"
			bar.show()
			level.grab_focus()
			intro_input = true
		"replay":
			_play()
		"exit":
			_retire_film()
			await get_tree().create_timer(0.25).timeout
			get_tree().quit()


func _retire_film() -> void:
	if film:
		film.hide()
		film.queue_free()
		film = null


func _play(direct := false) -> void:
	if get_tree().current_scene == self:
		get_tree().auto_accept_quit = true
	in_menu = direct
	_start_film()
	intro_input = not direct
	if not direct and not recording:
		close.text = "Sari peste   ·   Esc"
		_reveal()


func _start_film() -> void:
	_retire_film()
	film = load("res://book/film.gd").new()
	add_child(film)
	move_child(bar, -1)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film.finished.connect(_finish.bind(false), CONNECT_ONE_SHOT)
	film.action.connect(_on_action)
	film.subtitles = subtitles
	if in_menu:
		film.start_menu(reduced, lite)
	else:
		film.start(voice, reduced, lite)
	film.set_volume(0.0 if muted else volume)
	film.score.set_mix(mix)


func _finish(instant := true) -> void:
	if not film or in_menu:
		return
	in_menu = true
	intro_input = false
	idle.stop()
	bar.hide()
	seen = true
	_save()
	film.enter_menu(instant)


func _dismiss() -> void:
	if not in_menu:
		_finish()
		return
	intro_input = false
	bar.hide()
	_save()
	film.set_menu_enabled(true)
	film.buttons[3].grab_focus()


func _apply_options() -> void:
	film.apply_options(reduced, lite)
	if not in_menu:
		# The illustration still needs the ink transition until the menu appears.
		film.portal.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func _input(event: InputEvent) -> void:
	if _fullscreen_key(event) or not intro_input:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_dismiss()
			return
		if in_menu or recording:
			return
		_reveal()
	elif not in_menu and not recording and (event is InputEventMouseMotion or event is InputEventMouseButton):
		_reveal()


func _unhandled_input(event: InputEvent) -> void:
	if not in_menu or bar.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F9:
		get_viewport().set_input_as_handled()
		_load_game()
		game.process_mode = Node.PROCESS_MODE_INHERIT
		if not game.player.load_slot("quick"):
			_on_action("load")


func _reveal() -> void:
	intro_options.hide()
	bar.show()
	idle.start()


func _build_controls() -> void:
	bar = PanelContainer.new()
	bar.hide()
	bar.z_index = 100
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.offset_top = 18
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("191410eb")
	panel.border_color = Color("957c54")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(5)
	panel.set_content_margin_all(8)
	bar.add_theme_stylebox_override("panel", panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(row)
	var skin := Theme.new()
	skin.default_font_size = 18
	for kind in ["Button", "CheckBox", "Label"]:
		skin.set_color("font_color", kind, Color("f5e4bd"))
		var focus := StyleBoxFlat.new()
		focus.draw_center = false
		focus.border_color = Color("ffdc91")
		focus.set_border_width_all(2)
		skin.set_stylebox("focus", kind, focus)
	bar.theme = skin
	var label := Label.new()
	label.text = "Volum"
	row.add_child(label)
	level = HSlider.new()
	level.custom_minimum_size.x = 130
	level.max_value = 100
	level.value = 0.0 if muted else volume * 100
	level.value_changed.connect(func(value: float):
		muted = false
		volume = value / 100.0
		film.set_volume(volume)
		_save()
	)
	row.add_child(level)
	_check(row, "Subtitrări", subtitles, func(value: bool):
		subtitles = value
		film.subtitles = value
		_save()
	)
	motion = _check(row, "Mișcare redusă", reduced, func(value: bool):
		reduced = value
		_save()
		_apply_options()
	)
	motion.tooltip_text = "Reduce animațiile în introducere și în joc"
	_check(row, "Mod simplificat", lite, func(value: bool):
		lite = value
		_save()
		_apply_options()
	).tooltip_text = "Reduce detaliile introducerii și ale meniului"
	fullscreen_check = _check(row, "Fullscreen", fullscreen, _set_fullscreen)
	fullscreen_check.tooltip_text = "Comută între ecran complet și fereastră · F11"
	intro_options = OptionButton.new()
	intro_options.tooltip_text = "Când se redă introducerea"
	for setting in ["Întotdeauna", "Doar la prima pornire", "Dezactivată"]:
		intro_options.add_item(setting)
	intro_options.select(intro_policy)
	intro_options.item_selected.connect(func(index: int):
		intro_policy = index
		_save()
	)
	intro_options.hide()
	row.add_child(intro_options)
	close = Button.new()
	close.text = "Sari peste   ·   Esc"
	close.custom_minimum_size = Vector2(189, 40)
	close.pressed.connect(_dismiss)
	row.add_child(close)
	idle = Timer.new()
	idle.wait_time = 3.2
	idle.one_shot = true
	bar.add_child(idle)
	idle.timeout.connect(func():
		if not bar.get_global_rect().has_point(get_global_mouse_position()):
			bar.hide()
	)


func _check(row: HBoxContainer, title: String, on: bool, action: Callable) -> CheckBox:
	var check := CheckBox.new()
	check.text = title
	check.button_pressed = on
	check.toggled.connect(action)
	row.add_child(check)
	return check
