extends Control

signal return_to_menu_requested

const Rules = preload("res://game_state.gd")
const ChoiceNavigation = preload("res://choice_navigation.gd")
const ShowcaseRoute = preload("res://showcase_route.gd")
const Guide = preload("res://guided_demo.gd")
const Soundtrack = preload("res://audio.gd")
const BattleStage = preload("res://battle_stage.gd")
const SceneContract = preload("res://scene_contract.gd")
# Hallmark v2.0.0 | ADV stage, foreground sprites, bronze-and-charcoal dialogue
const BG := Color("#233731")
const PAPER := Color("#f1e8d8")
const PAGE := Color("#fcf6e9")
const HOVER := Color("#f4dfc4")
const EDGE := Color("#c4af97")
const INK := Color("#252e26")
const MUTED := Color("#53594a")
const ACCENT := Color("#853c28")
const SUCCESS := Color("#305d49")
const LIGHT_INK := Color("#fcf5e8")
const CHAPTER_INK := Color("#F2FAFC")
const DOCK := Color("#141d22f7")
const DOCK_HOVER := Color("#33424b")
const DOCK_EDGE := Color("#ad8d58")
const DOCK_MUTED := Color("#d3c8b3")
const DOCK_ACCENT := Color("#efd199")
const DOCK_POSITIVE := Color("#b7e3c2")
const DOCK_NEGATIVE := Color("#ffb8a4")
const CHOICE_SHADE := Color("#10151970")
const STAGE_SCRIM := Color("#101519d1")
const NAV_DISABLED := Color("#a3acb9")
const LISTENER_TINT := Color("#d0d5d0")

const Workshop = preload("res://well_workshop.gd")
var workshop: Workshop
var _closing := false
var chapter: Dictionary
var run: Rules
var art: TextureRect
var outgoing_plate: TextureRect
var plate_dissolve: Tween
var stage_sprite: TextureRect
var stage_listener: TextureRect
var battle_stage: BattleStage
var battle_busy := false
var reduced_motion := false
var vn_reading := false
var art_only := false
var stage_shade: TextureRect
var dialogue_fade: TextureRect
var dialogue_style: StyleBoxFlat
var vn_style: StyleBoxFlat
var nameplate: PanelContainer
var well_reading := false
var well_stage := preload("res://well_stage.gd").new()
var well_art_origin: Control
var well_style: StyleBoxFlat
var well_name_style: StyleBoxFlat
var standard_name_style: StyleBoxFlat
var well_footer: HBoxContainer
var well_observation: Button
var journal_origin: Button
var quick_menu: HBoxContainer
var hide_button: Button
var speaker_row: HBoxContainer
var speaker_portrait: TextureRect
var audio_page := ""
var audio_options: Window
var caption: Label
var meta: Label
var heading: Label
var speaker_name: Label
var dialogue_panel: PanelContainer
var dialogue_footer: VBoxContainer
var footer_choices := false
var chapter_style: StyleBoxFlat
var choice_shade: ColorRect
var choice_overlay: CenterContainer
var dock_actions: VBoxContainer
var copy: VBoxContainer
var actions: BoxContainer
var map_buttons: Array[Button] = []
var status: Label
var meter: ProgressBar
var journal_button: Button
var history_button: Button
var reading_scroll: ScrollContainer
var journal: Window
var history_window: Window
var history_pages: VBoxContainer
var history_scroll: ScrollContainer
var history_close: Button
var contents: Window
var contents_button: Button
var contents_close: Button
var essay_input: TextEdit
var journal_notes: VBoxContainer
var reset_dialog: ConfirmationDialog
var showcase_window: Window
var showcase_prologue: Button
var showcase_automatic: Button
var showcase_return: Button
var showcase_nav: Button
var showcase_origin: Button
var showcase_active := false
var reading_header: HBoxContainer
var guide: Guide
var sound: Soundtrack
var sound_button: Button
var sound_muted := false
signal preferences_changed
var fullscreen_check: CheckButton
var levels := {"master":1.0, "music":1.0, "effects":1.0, "voice":1.0}
var volume_controls := {}
var motion: CheckButton
var serif := SystemFont.new()
var reading_history: Array[Dictionary] = []
var read_pages: Dictionary = {}
var player_controls := false
const Experience = preload("res://player/experience.gd")
var player: Experience
var frame_button: Button
var back_button: Button
var inline_continue: Button
var inline_nav: HBoxContainer
var inline_scroll: ScrollContainer
var inline_copy: VBoxContainer
var inline_stage: Control
var inline_art: TextureRect
var inline_actor: TextureRect
var inline_listener: TextureRect
var inline_well: Control


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://story/chapter-one.json"))
	if not parsed is Dictionary or not parsed.get("scenes") is Array:
		push_error("Fișierul cu povestea nu a putut fi citit.")
		add_child(label("Povestea nu s-a putut încărca.", 28))
		return
	var scene_errors := SceneContract.validate(parsed.scenes)
	if not scene_errors.is_empty():
		push_error("\n".join(scene_errors))
		add_child(label("Povestea conține o scenă care nu s-a putut încărca.", 28))
		return
	chapter = parsed
	run = Rules.new(chapter)
	sound = Soundtrack.new()
	add_child(sound)
	serif.font_names = PackedStringArray(["Palatino Linotype", "Georgia", "Times New Roman"])
	theme = studio_theme()
	build_layout()
	workshop = Workshop.new()
	workshop.visible = false
	workshop.theme = theme
	add_child(workshop)
	workshop.setup(serif)
	if player_controls:
		player = Experience.new()
		add_child(player)
		player.setup(self)
	workshop.visibility_changed.connect(apply_reading_visibility)
	if get_tree().current_scene == self:
		get_tree().auto_accept_quit = false
	for argument in OS.get_cmdline_user_args():
		if argument == "--prezentare-automata":
			start_guided_demo()
			return
		if argument.begins_with("--demo=") and start_showcase(argument.trim_prefix("--demo=")):
			return
	render()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _closing and is_instance_valid(sound):
		if player_controls and is_instance_valid(player) and visible:
			if is_instance_valid(essay_input):
				run.essay = essay_input.text
			if not player.save_on_exit():
				return
		_closing = true
		get_tree().paused = true
		sound.set_muted(true)
		# Let the audio mixer retire the stopped streams before SceneTree teardown.
		await get_tree().create_timer(0.25, true, false, true).timeout
		get_tree().quit()


func start_showcase(stop: String) -> bool:
	if run.mode != "intro" and not showcase_active:
		return false
	var prepared := Rules.new(chapter)
	if not ShowcaseRoute.reach(prepared, stop):
		return false
	audio_page = ""
	run = prepared
	showcase_active = true
	reading_history.clear()
	read_pages.clear()
	if player_controls:
		player.reset()
	render()
	return true


func build_layout() -> void:
	art = texture("codru")
	art.name = "StageBackground"
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outgoing_plate = art.duplicate(0) as TextureRect
	outgoing_plate.name = "OutgoingPlate"
	add_child(outgoing_plate)
	_settle_plate()

	stage_listener = texture("sprite-harap")
	stage_listener.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage_listener.self_modulate = LISTENER_TINT
	stage_listener.hide()
	add_child(stage_listener)
	place(stage_listener, Vector2(0.28, 1), Vector2(0.28, 1), Rect2(-210, -694, 420, 608))

	stage_sprite = TextureRect.new()
	stage_sprite.name = "StageCharacter"
	stage_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage_sprite)

	add_child(well_stage)
	well_stage.setup(art, stage_sprite, stage_listener)
	well_stage.foley.connect(sound.cue)
	well_stage.frame_changed.connect(func():
		if player_controls:
			player.remember()
			back_button.disabled = player.trail.size() < 2
			update_frame_controls()
	)
	well_stage.lid_struck.connect(func():
		sound.set_context("silent")
		sound.cue("slam")
	)
	well_stage.passage.connect(func(index: int):
		copy.get_child(0).text = run.beat().passages[index]
		if index == 2 and not player_controls:
			remember_reading()
	)
	if player_controls:
		inline_stage = Control.new()
		inline_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(inline_stage)
		inline_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inline_art = art.duplicate(0)
		inline_actor = stage_sprite.duplicate(0)
		inline_listener = stage_listener.duplicate(0)
		inline_stage.add_child(inline_art)
		inline_stage.add_child(inline_listener)
		inline_stage.add_child(inline_actor)
		inline_well = well_stage.get_script().new()
		inline_stage.add_child(inline_well)
		inline_well.setup(inline_art, inline_actor, inline_listener)
		inline_well.manual = true
		inline_well.silent_seek = true
		inline_stage.hide()
	battle_stage = BattleStage.new()
	battle_stage.hide()
	add_child(battle_stage)

	stage_shade = add_gradient(STAGE_SCRIM, Color.TRANSPARENT)
	place(stage_shade, Vector2.ZERO, Vector2(1, 0), Rect2(0, 0, 0, 110))

	var header := HBoxContainer.new()
	reading_header = header
	header.add_theme_constant_override("separation", 7)
	add_child(header)
	place(header, Vector2.ZERO, Vector2(1, 0), Rect2(40, 16, -80, 38))
	caption = label("", 21, LIGHT_INK, true)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(caption)

	dialogue_fade = add_gradient(Color("#090f1500"), Color("#090f15f5"))
	place(dialogue_fade, Vector2(0, 1), Vector2(1, 1), Rect2(0, -315, 0, 315))
	quick_menu = HBoxContainer.new()
	quick_menu.alignment = BoxContainer.ALIGNMENT_END
	quick_menu.add_theme_constant_override("separation", 6)
	add_child(quick_menu)

	contents_button = header_button("Hartă")
	contents_button.pressed.connect(open_contents)
	quick_menu.add_child(contents_button)
	history_button = header_button("Istoric")
	history_button.pressed.connect(open_history)
	quick_menu.add_child(history_button)
	if player_controls:
		var bookmarks := header_button("Salvări")
		bookmarks.pressed.connect(func(): player.open_slots(true, bookmarks))
		quick_menu.add_child(bookmarks)
		frame_button = header_button("◆")
		frame_button.add_theme_color_override("font_color", DOCK_ACCENT)
		frame_button.add_theme_color_override("font_disabled_color", DOCK_ACCENT)
		frame_button.tooltip_text = "Vezi următorul cadru. Ține Ctrl apăsat pentru a parcurge cadrele rămase."
		frame_button.pressed.connect(advance_frame)
		quick_menu.add_child(frame_button)
	journal_button = header_button("Jurnal")
	journal_button.pressed.connect(open_journal)
	quick_menu.add_child(journal_button)
	sound_button = header_button("Sunet pornit")
	sound_button.pressed.connect(open_audio_options)
	quick_menu.add_child(sound_button)
	hide_button = header_button("Ascunde")
	hide_button.tooltip_text = "X ascunde sau revine. La Fântână, fără text, alege cu 1 sau 2 și continuă cu →."
	hide_button.pressed.connect(toggle_art_view)
	quick_menu.add_child(hide_button)
	var reset := header_button("Reia jocul")
	reset.pressed.connect(func():
		if not battle_busy:
			reset_dialog.popup_centered(Vector2i(490, 190))
	)
	quick_menu.add_child(reset)
	showcase_nav = header_button("Prezentare")
	showcase_nav.pressed.connect(open_showcase.bind(showcase_nav))
	quick_menu.add_child(showcase_nav)

	choice_shade = ColorRect.new()
	choice_shade.color = CHOICE_SHADE
	choice_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(choice_shade)
	choice_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	dialogue_panel = PanelContainer.new()
	dialogue_panel.name = "DialogueBox"
	dialogue_style = box(DOCK, DOCK_EDGE, 8, 24, 14)
	dialogue_style.border_width_top = 2
	chapter_style = box(Color("#0B3C49"), DOCK_EDGE, 8, 24, 24)
	vn_style = box(Color("#111b24e8"), Color("#8f7551"), 5, 28, 17)
	dialogue_panel.add_theme_stylebox_override("panel", dialogue_style)
	add_child(dialogue_panel)

	reading_scroll = ScrollContainer.new()
	reading_scroll.name = "Reading"
	reading_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	reading_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reading_scroll.follow_focus = true
	var dialogue_content := column(dialogue_panel, 4)
	dialogue_content.add_child(reading_scroll)
	dialogue_footer = column(dialogue_content, 4)
	dialogue_footer.hide()
	if player_controls:
		inline_scroll = ScrollContainer.new()
		inline_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		inline_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dialogue_content.add_child(inline_scroll)
		inline_copy = column(inline_scroll, 6)
		inline_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inline_scroll.hide()
		inline_nav = HBoxContainer.new()
		dialogue_content.add_child(inline_nav)
		back_button = header_button("Înapoi")
		back_button.name = "DialogueBack"
		back_button.pressed.connect(func(): player.step_back())
		inline_nav.add_child(back_button)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inline_nav.add_child(spacer)
		inline_continue = header_button("Continuă   ▸")
		inline_continue.pressed.connect(func(): player.continue_inline())
		inline_nav.add_child(inline_continue)
		inline_continue.hide()

	var reading := column(reading_scroll, 7)
	reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta = label("", 15, DOCK_MUTED)
	reading.add_child(meta)
	heading = label("", 32, LIGHT_INK, true)
	heading.name = "SceneTitle"
	reading.add_child(heading)
	nameplate = PanelContainer.new()
	nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	standard_name_style = box(Color("#19252efb"), DOCK_EDGE, 4, 12, 4)
	well_style = box(Color("#101e20f5"), Color("#906b40"), 6, 26, 10)
	well_style.border_width_top = 2
	well_style.shadow_size = 8
	well_style.shadow_color = Color("#070c0e69")
	well_name_style = box(Color("#51271efd"), Color("#dcb77b"), 5, 19, 4)
	nameplate.draw.connect(_draw_embroidery)
	nameplate.add_theme_stylebox_override("panel", standard_name_style)
	add_child(nameplate)
	speaker_row = HBoxContainer.new()
	speaker_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker_row.add_theme_constant_override("separation", 10)
	nameplate.add_child(speaker_row)
	speaker_portrait = TextureRect.new()
	speaker_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	speaker_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	speaker_portrait.custom_minimum_size = Vector2(36, 36)
	speaker_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speaker_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker_row.add_child(speaker_portrait)
	speaker_name = label("", 21, DOCK_ACCENT, true)
	speaker_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	speaker_row.add_child(speaker_name)
	copy = VBoxContainer.new()
	copy.add_theme_constant_override("separation", 8)
	reading.add_child(copy)

	dock_actions = column(reading, 4)
	well_footer = HBoxContainer.new()
	well_footer.add_theme_constant_override("separation", 14)
	dock_actions.add_child(well_footer)
	well_observation = header_button("Vezi observația")
	well_observation.add_theme_font_size_override("font_size", 20)
	well_observation.add_theme_stylebox_override("normal", box(DOCK_HOVER, DOCK_EDGE, 4, 12, 6))
	well_observation.name = "WellObservation"
	well_observation.pressed.connect(open_well_observation)
	well_footer.add_child(well_observation)
	actions = BoxContainer.new()
	actions.vertical = true
	actions.name = "SceneActions"
	actions.add_theme_constant_override("separation", 6)
	dock_actions.add_child(actions)
	choice_overlay = CenterContainer.new()
	choice_overlay.name = "ChoiceOverlay"
	choice_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(choice_overlay)
	place(choice_overlay, Vector2(0, 0.18), Vector2(1, 0.66), Rect2())
	move_child(quick_menu, -1)
	build_contents()
	build_dialogs()
	build_history()
	build_showcase()
	build_audio_options()
	guide = Guide.new()
	guide.apply_step = apply_guided_step
	guide.closed.connect(reset_run)
	guide.sound_requested.connect(toggle_sound)
	guide.add_theme_stylebox_override("panel", box(DOCK, DOCK_EDGE, 8, 24, 13))
	add_child(guide)
	place(guide, Vector2.ZERO, Vector2(1, 0), Rect2(62, 18, -124, 92))


func add_gradient(top: Color, bottom: Color) -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([top, bottom])
	var fill := GradientTexture2D.new()
	fill.gradient = gradient
	fill.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.texture = fill
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	return shade


func place(control: Control, anchor_start: Vector2, anchor_end: Vector2, offsets: Rect2) -> void:
	control.anchor_left = anchor_start.x
	control.anchor_top = anchor_start.y
	control.anchor_right = anchor_end.x
	control.anchor_bottom = anchor_end.y
	control.offset_left = offsets.position.x
	control.offset_top = offsets.position.y
	control.offset_right = offsets.end.x
	control.offset_bottom = offsets.end.y


func _draw_embroidery() -> void:
	if not well_reading:
		return
	var edge := nameplate.size.x - 26.0
	for i in 3:
		var x := edge - 12 * i
		var y := 0.5 * nameplate.size.y
		var r := 6 if i == 1 else 3
		var path := PackedVector2Array([Vector2(x-r,y), Vector2(x,y-r), Vector2(x+r,y),
			Vector2(x,y+r), Vector2(x-r,y)])
		nameplate.draw_polyline(path, DOCK_ACCENT, 1.65, true)


func build_contents() -> void:
	contents = Window.new()
	contents.title = "Harta drumului"
	contents.unresizable = true
	contents.transient = true
	contents.exclusive = true
	contents.visible = false
	contents.theme = theme
	contents.close_requested.connect(close_contents)
	contents.window_input.connect(close_on_escape.bind(close_contents))
	add_child(contents)

	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", box(PAGE, PAGE, 1, 24, 18))
	contents.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inner := column(sheet, 12)
	inner.add_child(label("Drumul prin poveste", 33, INK, true))
	inner.add_child(separator(EDGE))
	var spread := HBoxContainer.new()
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spread.add_theme_constant_override("separation", 24)
	inner.add_child(spread)
	var map := texture("harta")
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spread.add_child(map)
	var routes := column(spread, 8)
	routes.custom_minimum_size.x = 307
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	routes.add_child(scroll)
	var places := column(scroll, 6)
	places.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index in chapter.scenes.size():
		var marker := button(chapter.scenes[index].title)
		marker.alignment = HORIZONTAL_ALIGNMENT_LEFT
		marker.pressed.connect(visit_place.bind(index))
		places.add_child(marker)
		map_buttons.append(marker)
	status = label("", 15, MUTED)
	routes.add_child(status)
	meter = ProgressBar.new()
	meter.max_value = chapter.scenes.size()
	meter.show_percentage = false
	meter.custom_minimum_size.y = 4
	meter.add_theme_stylebox_override("background", box(EDGE, EDGE, 0))
	meter.add_theme_stylebox_override("fill", box(ACCENT, ACCENT, 0))
	routes.add_child(meter)
	contents_close = button("Înapoi la lectură")
	contents_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	contents_close.pressed.connect(close_contents)
	inner.add_child(contents_close)


func open_contents() -> void:
	if battle_busy:
		return
	contents.popup_centered(Vector2i(820, 650))
	apply_reading_visibility()
	contents_close.grab_focus.call_deferred()


func close_contents() -> void:
	contents.hide()
	apply_reading_visibility()
	contents_button.grab_focus.call_deferred()


func close_on_escape(event: InputEvent, close: Callable) -> void:
	if event.is_action_pressed("ui_cancel"):
		close.call()


func separator(color: Color) -> ColorRect:
	var rule := ColorRect.new()
	rule.color = color
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func header_button(value: String) -> Button:
	var control := button(value)
	control.add_theme_font_size_override("font_size", 15)
	control.add_theme_stylebox_override("normal", box(Color.TRANSPARENT, Color.TRANSPARENT, 4, 9, 5))
	control.add_theme_stylebox_override("hover", box(DOCK_HOVER, DOCK_EDGE, 4, 9, 5))
	control.add_theme_stylebox_override("pressed", box(DOCK_HOVER, LIGHT_INK, 4, 9, 5))
	control.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, LIGHT_INK, 4))
	control.add_theme_stylebox_override("disabled", box(Color.TRANSPARENT, Color.TRANSPARENT, 4, 9, 5))
	for state_name in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		control.add_theme_color_override(state_name, LIGHT_INK)
	control.add_theme_color_override("font_disabled_color", NAV_DISABLED)
	return control

func build_dialogs() -> void:
	reset_dialog = ConfirmationDialog.new()
	reset_dialog.title = "Reiei jocul?"
	reset_dialog.dialog_text = "Vei reveni la prolog. Progresul, fișele și răspunsurile din sesiune se golesc."
	reset_dialog.ok_button_text = "Reia de la început"
	reset_dialog.cancel_button_text = "Păstrează progresul"
	reset_dialog.confirmed.connect(reset_run)
	add_child(reset_dialog)

	journal = Window.new()
	journal.title = "Jurnal de lectură"
	journal.unresizable = true
	journal.transient = true
	journal.exclusive = true
	journal.theme = theme
	journal.visible = false
	journal.close_requested.connect(close_journal)
	journal.window_input.connect(close_on_escape.bind(close_journal))
	add_child(journal)
	journal.visibility_changed.connect(apply_reading_visibility)
	var panel := PanelContainer.new()
	journal.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inner := column(panel, 12)
	var close := button("Închide jurnalul")
	close.pressed.connect(close_journal)
	inner.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(scroll)
	journal_notes = column(scroll, 8)
	journal_notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func build_showcase() -> void:
	showcase_window = Window.new()
	showcase_window.title = "Mod prezentare"
	showcase_window.unresizable = true
	showcase_window.transient = true
	showcase_window.exclusive = true
	showcase_window.theme = theme
	showcase_window.visible = false
	showcase_window.close_requested.connect(close_showcase)
	showcase_window.window_input.connect(close_on_escape.bind(close_showcase))
	add_child(showcase_window)

	var sheet := PanelContainer.new()
	showcase_window.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var options := column(sheet, 8)
	showcase_automatic = button("Demo automat (1:24)")
	showcase_automatic.pressed.connect(start_guided_demo)
	options.add_child(showcase_automatic)
	for checkpoint in [["Prolog", "prolog"], ["Fântână", "fantana"], ["Grădina Ursului", "urs"], ["Pădurea Cerbului", "cerb"], ["Ospățul de la curte", "ospat"]]:
		var entry := button(checkpoint[0])
		entry.name = "Checkpoint_" + checkpoint[1]
		entry.pressed.connect(select_showcase.bind(checkpoint[1]))
		options.add_child(entry)
		if checkpoint[1] == "prolog":
			showcase_prologue = entry
	showcase_return = button("Meniu principal")
	showcase_return.pressed.connect(func():
		showcase_window.hide()
		reset_run()
	)
	options.add_child(showcase_return)
	var back := button("Închide")
	back.pressed.connect(close_showcase)
	options.add_child(back)


func open_showcase(origin: Button) -> void:
	if battle_busy:
		return
	showcase_origin = origin
	showcase_return.visible = showcase_active
	showcase_window.popup_centered(Vector2i(408, 386))
	showcase_automatic.grab_focus.call_deferred()


func close_showcase() -> void:
	showcase_window.hide()
	if is_instance_valid(showcase_origin):
		showcase_origin.grab_focus.call_deferred()


func select_showcase(stop: String) -> void:
	if start_showcase(stop):
		showcase_window.hide()


func start_guided_demo() -> void:
	showcase_window.hide()
	guide.start()


func apply_guided_step(step: Dictionary) -> bool:
	var advanced := false
	var cue := ""
	var before: Dictionary = {}
	var command := ""
	match step.kind:
		"checkpoint":
			advanced = start_showcase(step.value)
			if advanced:
				sound.cue("page")
			return advanced
		"next":
			advanced = run.next()
		"choice":
			advanced = run.choose(int(step.value))
		"battle":
			command = step.value.back()
			before = run.boss_view()
			cue = battle_cue(command, before)
			advanced = ShowcaseRoute.fight(run, step.value)
	if advanced:
		if step.kind == "next":
			sound.cue("page")
		elif step.kind == "choice":
			sound.cue("page" if well_reading else "select")
		render()
		if not command.is_empty():
			if guide.is_processing() and run.mode == "fight":
				preview_guided_turn(command, before, cue)
			else:
				sound.cue(cue)
	return advanced


func preview_guided_turn(command: String, before: Dictionary, cue: String) -> void:
	var session := run
	battle_stage.present(before.phase_id, before.art)
	await battle_stage.resolve(command, reduced_motion, func():
		if guide.visible and run == session:
			sound.cue(cue)
	)
	if guide.visible and run == session and run.mode == "fight":
		var current := run.boss_view()
		battle_stage.present(current.phase_id, current.art)


func toggle_sound() -> void:
	sound_muted = not sound_muted
	_apply_audio()
	preferences_changed.emit()


func _apply_audio() -> void:
	sound.set_music_volume(levels.master * levels.music)
	sound.set_effects_volume(levels.master * levels.effects)
	sound.set_voice_volume(levels.master * levels.voice)
	sound.set_muted(sound_muted or not visible)
	sound_button.text = "Sunet oprit" if sound_muted else "Sunet pornit"
	guide.sound_button.text = sound_button.text


func apply_preferences(mix: Dictionary, muted: bool, reduced: bool) -> void:
	levels = mix.duplicate()
	for key in levels:
		volume_controls[key].set_value_no_signal(levels[key])
	sound_muted = muted
	_apply_audio()
	motion.set_pressed_no_signal(reduced)
	_apply_motion(reduced)


func _apply_motion(enabled: bool) -> void:
	reduced_motion = enabled
	if enabled:
		_settle_plate()
	battle_stage.set_reduced_motion(enabled)
	well_stage.set_reduced(enabled)


func _change_volume(value: float, key: String) -> void:
	levels[key] = value
	if key == "master":
		sound_muted = false
	_apply_audio()
	preferences_changed.emit()


func build_audio_options() -> void:
	audio_options = Window.new()
	audio_options.title = "Sunet și mișcare"
	audio_options.visible = false
	audio_options.transient = true
	audio_options.exclusive = true
	audio_options.unresizable = true
	audio_options.theme = theme
	add_child(audio_options)
	audio_options.close_requested.connect(close_audio_options)
	audio_options.window_input.connect(close_on_escape.bind(close_audio_options))
	var card := PanelContainer.new()
	audio_options.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var options := column(card, 8)
	for setting in [["Volum general", "master"], ["Muzică", "music"], ["Efecte și ambianță", "effects"], ["Voce în scene · dacă există", "voice"]]:
		options.add_child(label(setting[0], 18, INK))
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = 1.0
		slider.custom_minimum_size.y = 24
		volume_controls[setting[1]] = slider
		slider.value_changed.connect(_change_volume.bind(setting[1]))
		options.add_child(slider)
	motion = CheckButton.new()
	motion.text = "Mișcare redusă"
	motion.toggled.connect(func(enabled: bool):
		_apply_motion(enabled)
		preferences_changed.emit()
	)
	options.add_child(motion)
	if get_parent().has_method("_set_fullscreen"):
		fullscreen_check = CheckButton.new()
		fullscreen_check.text = "Fullscreen · F11"
		options.add_child(fullscreen_check)
	var mute := button("Comută sunetul")
	mute.pressed.connect(toggle_sound)
	options.add_child(mute)
	var close := button("Înapoi la joc")
	close.pressed.connect(close_audio_options)
	options.add_child(close)


func open_audio_options() -> void:
	if not battle_busy:
		audio_options.popup_centered(Vector2i(450, 500 if fullscreen_check else 465))


func close_audio_options() -> void:
	audio_options.hide()
	sound_button.grab_focus.call_deferred()


func build_history() -> void:
	history_window = Window.new()
	history_window.title = "Recitește"
	history_window.unresizable = true
	history_window.transient = true
	history_window.exclusive = true
	history_window.visible = false
	history_window.theme = theme
	history_window.close_requested.connect(close_history)
	history_window.window_input.connect(close_on_escape.bind(close_history))
	add_child(history_window)
	var paper := PanelContainer.new()
	history_window.add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet := column(paper, 10)
	sheet.add_child(label("Pagini citite", 31, INK, true))
	sheet.add_child(separator(EDGE))
	history_scroll = ScrollContainer.new()
	history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	history_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(history_scroll)
	history_pages = column(history_scroll, 10)
	history_pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_close = button("Înapoi la lectură")
	history_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	history_close.pressed.connect(close_history)
	sheet.add_child(history_close)


func remember_reading() -> void:
	if well_reading and well_stage._pending:
		return
	var current: Dictionary
	match run.mode:
		"prologue":
			current = chapter.prologue[run.beat_index]
		"scene":
			current = run.beat()
		"ending":
			current = {"text": chapter.ending[run.beat_index]}
		_:
			return
	var page := "%s/%d/%d" % [run.mode, run.scene_index, run.beat_index]
	if read_pages.has(page):
		return
	read_pages[page] = true
	reading_history.append({"place": heading.text, "who": current.get("speaker", ""), "text": current.text})


func open_history() -> void:
	if player_controls:
		if player.free_to_read():
			player.open_review(false)
		return
	if battle_busy or reading_history.is_empty():
		return
	clear(history_pages)
	for entry in reading_history:
		var attribution: String = entry.place
		if not entry.who.is_empty():
			attribution += " / " + entry.who
		history_pages.add_child(label(attribution, 16, ACCENT))
		history_pages.add_child(label(entry.text, 22, INK, true))
		history_pages.add_child(separator(EDGE))
	history_window.popup_centered(Vector2i(700, 530))
	history_close.grab_focus.call_deferred()
	focus_recent_reading.call_deferred()


func focus_recent_reading() -> void:
	history_scroll.scroll_vertical = int(history_scroll.get_v_scroll_bar().max_value)


func close_history() -> void:
	history_window.hide()
	history_button.grab_focus.call_deferred()


func reset_run() -> void:
	run = Rules.new(chapter)
	showcase_active = false
	reading_history.clear()
	read_pages.clear()
	audio_page = ""
	art_only = false
	if player_controls:
		player.reset()
	render()


func visit_place(index: int) -> void:
	if run.visit(index):
		contents.hide()
		render()


func open_well_observation() -> void:
	open_journal("fantana/%d" % run.beat_index, well_observation)


func open_journal(observation_key := "", origin: Button = null) -> void:
	if battle_busy or essay_journal_locked():
		return
	journal_origin = origin if origin != null else journal_button
	var target: Control
	clear(journal_notes)
	if run.notes.is_empty():
		journal_notes.add_child(label("Fișele apar pe măsură ce închei scenele.", 21))
	for note_id in run.notes:
		var note: Dictionary = chapter.notes[note_id]
		journal_notes.add_child(label(note.title, 24, ACCENT, true))
		for pair in [["Idee", note.idea], ["Exemplu", note.example], ["Explicație", note.explanation]]:
			journal_notes.add_child(label(pair[0] + " — " + pair[1], 19))
		journal_notes.add_child(label("Textul lui Creangă, pp. " + note.pages + " din PDF", 15, MUTED))
		journal_notes.add_child(HSeparator.new())
	if run.completed == chapter.scenes.size() or (run.mode == "scene" and run.beat().id == "nunta_2"):
		var voice_card := label(chapter.narrator_note.title, 24, ACCENT, true)
		journal_notes.add_child(voice_card)
		if run.mode == "scene":
			target = voice_card
		for passage in chapter.narrator_note.passages:
			journal_notes.add_child(label(passage.source, 16, MUTED))
			journal_notes.add_child(label(passage.text, 19))
		journal_notes.add_child(HSeparator.new())
	for scene in chapter.scenes:
		for beat_index in scene.beats.size():
			var key := "%s/%d" % [scene.id, beat_index]
			if run.observations.has(key):
				journal_notes.add_child(label("Observația ta · " + scene.title, 22, ACCENT, true))
				var observation := label(run.observations[key], 19)
				journal_notes.add_child(observation)
				if key == observation_key:
					target = observation
				if run.observation_sources.has(key):
					var source := label(run.observation_sources[key], 17, MUTED)
					source.name = "Source_" + key.replace("/", "_")
					journal_notes.add_child(source)
					if key == observation_key:
						target = source
	journal.popup_centered(Vector2i(690, 540))
	if target != null:
		var scroller := journal_notes.get_parent() as ScrollContainer
		scroller.ensure_control_visible.call_deferred(target)


func close_journal() -> void:
	journal.hide()
	var origin := journal_origin if is_instance_valid(journal_origin) and journal_origin.is_visible_in_tree() else journal_button
	origin.grab_focus.call_deferred()


func run_action(action: Callable, cue: String) -> void:
	if player_controls and player.inline_cursor >= 0:
		return
	if player_controls and well_stage.manual and well_reading:
		if Time.get_ticks_msec() < player.next_click:
			return
		if well_stage.frame_index < well_stage.frame_queue.size():
			advance_frame()
			return
	var previous: Texture2D
	if not reduced_motion and not well_reading and not stage_sprite.visible and not stage_listener.visible:
		previous = art.texture
	if not guide.visible and not battle_busy and not art_only and action.call():
		if run.mode != "scene" or not run.beat().has("cue") or not run.feedback.is_empty():
			sound.cue(cue)
		render(previous)


func toggle_art_view() -> void:
	_settle_plate()
	if not vn_reading or guide.visible or (player_controls and player.inline_cursor >= 0):
		return
	if well_reading and not art_only:
		well_art_origin = get_viewport().gui_get_focus_owner()
	art_only = not art_only
	apply_reading_visibility()
	if not art_only:
		if well_reading and is_instance_valid(well_art_origin) and well_art_origin.is_visible_in_tree():
			well_art_origin.grab_focus.call_deferred()
		else:
			focus_first_action.call_deferred()
		well_art_origin = null


func advance_frame() -> void:
	if not player_controls or player.inline_cursor >= 0 or not well_reading or not well_stage.manual:
		return
	if Time.get_ticks_msec() < player.next_click:
		return
	if well_stage.step_frame():
		player.next_click = Time.get_ticks_msec() + 180


func update_frame_controls() -> void:
	if not player_controls:
		return
	var count := well_stage.frame_queue.size() + 1
	var visible_frames := well_reading and well_stage.manual and count > 1 and player.inline_cursor < 0
	frame_button.visible = visible_frames
	if not visible_frames:
		return
	var current := well_stage.frame_index + 1
	var waiting := current < count
	frame_button.text = ("Cadru următor  %d/%d" if waiting else "Cadru  %d/%d") % [current,count]
	var frame_had_focus := frame_button.has_focus()
	frame_button.disabled = not waiting
	if choice_overlay.visible:
		for control in actions.get_children():
			# run_action shows the remaining frames before it can commit a choice.
			control.tooltip_text = "Click pentru următorul cadru. Alegerea rămâne deschisă." if waiting else ""
		if not waiting and frame_had_focus:
			focus_first_action.call_deferred()


func _input(event: InputEvent) -> void:
	if not player_controls or not is_instance_valid(workshop):
		return
	if event is InputEventKey and event.keycode == KEY_CTRL and not event.echo:
		if event.pressed and player.inline_cursor < 0 and player.free_to_read() and well_reading and well_stage.manual:
			player.skip_timer.start()
		elif not event.pressed:
			player.skip_timer.stop()
	if not player.free_to_read() or run.mode == "intro":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F5, KEY_F9, KEY_H, KEY_LEFT:
				var focused := get_viewport().gui_get_focus_owner()
				if focused is TextEdit and event.keycode in [KEY_H,KEY_LEFT]:
					return
				if event.keycode == KEY_LEFT and (not vn_reading or art_only or player.trail.size() < 2):
					return
				if event.keycode == KEY_LEFT and footer_choices and focused \
						and actions.is_ancestor_of(focused):
					return
				get_viewport().set_input_as_handled()
				match event.keycode:
					KEY_F5: player.open_slots(true, null, true)
					KEY_F9: player.load_slot("quick")
					KEY_H: player.open_review(false)
					KEY_LEFT: player.step_back()
	elif vn_reading and not art_only and player.inline_cursor < 0 and player.trail.size() >= 2 \
			and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		if reading_scroll.get_global_rect().has_point(event.position) and reading_scroll.scroll_vertical > 0:
			return
		get_viewport().set_input_as_handled()
		player.step_back()


func _unhandled_input(event: InputEvent) -> void:
	if well_reading and art_only and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_RIGHT, KEY_1, KEY_2]:
			get_viewport().set_input_as_handled()
			var count := actions.get_child_count()
			if player_controls and well_stage.manual and well_stage.frame_index < well_stage.frame_queue.size():
				advance_frame()
				return
			if count == 2 and event.keycode == KEY_RIGHT:
				return
			var index := 1 if event.keycode == KEY_2 and count == 2 else 0
			art_only = false
			actions.get_child(index).pressed.emit()
			art_only = well_reading
			apply_reading_visibility()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X:
		if vn_reading and not guide.visible:
			get_viewport().set_input_as_handled()
			toggle_art_view()
	elif art_only:
		var click_back: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
		if click_back or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			toggle_art_view()


func apply_reading_visibility() -> void:
	var reading := not art_only and not contents.visible and not workshop.visible and not journal.visible
	mouse_filter = Control.MOUSE_FILTER_STOP if reading else Control.MOUSE_FILTER_IGNORE
	var inline_review := player_controls and player.inline_cursor >= 0
	stage_shade.visible = reading and not well_reading
	reading_header.visible = reading and not guide.visible
	quick_menu.visible = reading and not guide.visible and run.mode != "intro"
	dialogue_fade.visible = reading and vn_reading
	dialogue_panel.visible = reading
	dialogue_footer.visible = not inline_review and actions.get_parent() == dialogue_footer
	nameplate.visible = reading and not inline_review and not speaker_name.text.is_empty()
	choice_overlay.visible = reading and not inline_review and choice_pending() and not footer_choices
	choice_shade.visible = choice_overlay.visible and not well_reading


func show_inline_frame(entry: Dictionary) -> void:
	_settle_plate()
	var at := Experience.Snapshot.locate(entry.pos, chapter)
	var scene: Dictionary = chapter.scenes[at.scene]
	var beat: Dictionary = scene.beats[at.beat] if at.mode == "scene" else {}
	inline_well.stop()
	var plate := player.history_texture(entry.art)
	inline_art.texture = plate if plate else art.texture
	if scene.id == "fantana" and not beat.is_empty():
		inline_well.present(beat.voice_id, at.choice, true)
		for i in int(entry.frame):
			inline_well.step_frame()
	else:
		place_stage_characters(scene, beat, at.beat, inline_actor, inline_listener)
	inline_stage.show()
	reading_scroll.hide()
	clear(inline_copy)
	if not entry.who.is_empty():
		inline_copy.add_child(label(entry.who, 21, DOCK_ACCENT, true))
	inline_copy.add_child(label(entry.text, 23, LIGHT_INK, well_reading))
	if at.choice < 0:
		for option in beat.get("choices", []):
			var historical_choice := button(option.label)
			historical_choice.disabled = true
			historical_choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			inline_copy.add_child(historical_choice)
	inline_scroll.show()
	inline_scroll.set_deferred("scroll_vertical", 0)
	inline_continue.show()
	if player.inline_cursor == 0:
		inline_continue.grab_focus()
	back_button.disabled = player.inline_cursor == 0
	update_frame_controls()
	apply_reading_visibility()


func clear_inline_frame() -> void:
	inline_well.stop()
	inline_stage.hide()
	clear(inline_copy)
	inline_scroll.hide()
	inline_continue.hide()
	back_button.disabled = player.trail.size() < 2
	reading_scroll.show()
	apply_reading_visibility()
	update_frame_controls()


func choice_pending() -> bool:
	return run.mode == "scene" and run.beat().has("choices") and run.choice_index < 0


func _settle_plate() -> void:
	if plate_dissolve:
		plate_dissolve.kill()
		plate_dissolve = null
	outgoing_plate.hide()
	outgoing_plate.texture = null


func render(previous: Texture2D = null) -> void:
	_settle_plate()
	if player_controls:
		player.end_inline_review()
	var scene := run.scene()
	var review: bool = run.mode in ["quiz", "quiz-feedback", "results"]
	var returning_to_island: bool = run.mode == "ending" and run.beat_index == 0
	var chapter_done: bool = run.mode == "between" and run.completed == chapter.scenes.size()
	var court: bool = (review and run.at_poiana_checkpoint()) or (run.mode == "ending" and not returning_to_island)
	var menu: bool = run.mode == "intro"
	var prologue: bool = run.mode == "prologue"
	var fighting: bool = run.mode == "fight"
	var story_scene: bool = run.mode == "scene"
	well_reading = story_scene and scene.id == "fantana"
	vn_reading = story_scene or prologue or run.mode == "ending"
	if not vn_reading:
		art_only = false
	var pending_choice := choice_pending()
	footer_choices = pending_choice and run.beat().get("choice_in_footer", false)
	var battle: Dictionary = run.boss_view() if fighting else {}
	var plate_name: String = "curte" if court else scene.art
	if prologue:
		plate_name = chapter.prologue[run.beat_index].art
	elif fighting:
		plate_name = battle.art
	elif story_scene:
		plate_name = run.beat().get("art", plate_name)
	elif run.mode == "between" and scene.id != "gradina":
		plate_name = scene.beats.back().get("art", plate_name)
	elif returning_to_island:
		plate_name = "ostrov"
	if fighting:
		plate_name = "urs-arena"
	art.texture = load("res://assets/" + plate_name + ".webp")
	art.self_modulate = Color.WHITE
	well_stage.stop()
	caption.visible = not well_reading
	caption.text = "Filament Studios" if menu else ("Curtea Împăratului Verde" if court else scene.title)
	if prologue:
		caption.text = chapter.prologue[run.beat_index].title
	elif well_reading:
		caption.text = "Fântâna   ·   Adaptare după Ion Creangă"
	elif returning_to_island:
		caption.text = "Ostrov"
	showcase_nav.visible = showcase_active and not menu
	speaker_name.text = String(run.beat().get("speaker", "")) if story_scene else ""
	speaker_name.visible = not speaker_name.text.is_empty()
	speaker_row.visible = speaker_name.visible
	if well_reading:
		speaker_portrait.hide()
		well_stage.manual = player_controls and not guide.visible
		well_stage.silent_seek = player_controls and player.restoring
		well_stage.present(run.beat().voice_id, run.choice_index, reduced_motion)
	else:
		stage_character(scene, story_scene)
	battle_stage.visible = fighting
	if fighting and not battle_busy:
		battle_stage.present(battle.phase_id, battle.art)
	update_audio(scene, story_scene, fighting)
	var well_feedback := well_reading and not run.feedback.is_empty()
	well_footer.visible = well_feedback
	well_observation.visible = well_feedback and not guide.visible
	var next_parent: Control = dock_actions
	if pending_choice:
		next_parent = dialogue_footer if footer_choices else choice_overlay
	elif well_feedback:
		next_parent = well_footer
	elif (story_scene and not run.feedback.is_empty()) or (player_controls and run.mode == "results"):
		next_parent = dialogue_footer
	if well_reading:
		place(choice_overlay, Vector2(0, 1), Vector2(0, 1), Rect2(60, -366, 446, 148))
	else:
		place(choice_overlay, Vector2(0, 0.18), Vector2(1, 0.66), Rect2())
	if actions.get_parent() != next_parent:
		actions.reparent(next_parent, false)
	actions.custom_minimum_size.x = (440 if well_reading else 592) if pending_choice and not footer_choices else 0
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL if well_feedback else Control.SIZE_FILL
	actions.vertical = not fighting and not footer_choices
	dock_actions.visible = not pending_choice and next_parent != dialogue_footer
	reading_scroll.follow_focus = review or run.mode == "revisit"
	reading_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	if well_reading:
		reading_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if player_controls else ScrollContainer.SCROLL_MODE_DISABLED

	var desk_height := 206
	if vn_reading:
		desk_height = 168 if run.feedback.is_empty() else 200
		if next_parent == dialogue_footer:
			desk_height += 58 if footer_choices else 42
		if well_reading:
			desk_height = (108 if pending_choice else 140) if not well_feedback else 200
		if player_controls and not guide.visible:
			desk_height += 40
	elif fighting:
		desk_height = 310
	elif review or run.mode == "revisit":
		desk_height = 388
		if run.mode == "results" and not run.at_poiana_checkpoint():
			desk_height = 542
	elif run.mode == "between" and scene.id == "fantana":
		desk_height = 262
	if menu:
		place(dialogue_panel, Vector2(0, 0.53), Vector2(0, 0.53), Rect2(68, -169, 510, 350))
	elif chapter_done:
		place(dialogue_panel, Vector2.ONE, Vector2.ONE, Rect2(-576, -240, 512, 176))
	elif vn_reading:
		place(dialogue_panel, Vector2(0, 1), Vector2(1, 1), Rect2(76, -desk_height - 45, -152, desk_height))
		place(nameplate, Vector2(0, 1), Vector2(0, 1), Rect2(94, -desk_height - 84, 220, 42))
	else:
		place(dialogue_panel, Vector2(0, 1), Vector2(1, 1), Rect2(62, -desk_height - 25, -124, desk_height))
	if vn_reading:
		place(quick_menu, Vector2(0, 1), Vector2(1, 1), Rect2(76, -41, -152, 34))
	else:
		place(quick_menu, Vector2(0, 0), Vector2(1, 0), Rect2(40, 16, -80, 38))
	hide_button.visible = vn_reading
	var panel_style := chapter_style if chapter_done else dialogue_style
	if vn_reading:
		panel_style = well_style if well_reading else vn_style
	dialogue_panel.add_theme_stylebox_override("panel", panel_style)
	nameplate.add_theme_stylebox_override("panel", well_name_style if well_reading else standard_name_style)
	nameplate.queue_redraw()
	apply_reading_visibility()

	meta.text = "Ion Creangă, pp. " + scene.pages + " din PDF"
	meta.visible = not vn_reading and not chapter_done
	heading.text = scene.title
	heading.visible = not vn_reading
	heading.add_theme_font_size_override("font_size", 65 if menu else 32)
	heading.add_theme_color_override("font_color", CHAPTER_INK if chapter_done else LIGHT_INK)
	copy.add_theme_constant_override("separation", 5 if fighting else 8)
	essay_input = null
	clear(copy)
	clear(actions)
	reading_scroll.set_deferred("scroll_vertical", 0)

	match run.mode:
		"intro":
			meta.text = "După basmul lui Ion Creangă"
			heading.text = "Harap-Alb"
			copy.add_child(label("Drumul încercărilor", 29, DOCK_ACCENT, true))
			line("Un fiu de crai, un drum prin codru și o fântână care schimbă povestea.")
			action("Începe povestea", run.start, true)
			var presentation := button("Mod prezentare")
			presentation.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			presentation.pressed.connect(open_showcase.bind(presentation))
			actions.add_child(presentation)
		"prologue":
			meta.text = "Adaptarea jocului · după Ion Creangă, PDF pp. 3–12"
			heading.text = chapter.prologue[run.beat_index].title
			var page: Dictionary = chapter.prologue[run.beat_index]
			line(("Adaptarea jocului\n" if page.has("original") else "") + page.text)
			if page.has("original"):
				line(page.original, DOCK_ACCENT)
			action("Intră în codru" if run.beat_index + 1 == chapter.prologue.size() else "Continuă", run.next, true)
		"scene":
			line(run.beat().passages[0] if well_reading and well_stage._pending else run.beat().text)
			if run.beat().has("original"):
				line(run.beat().original, DOCK_ACCENT)
			if not run.feedback.is_empty():
				line(run.feedback, DOCK_POSITIVE)
			if pending_choice:
				for index in run.beat().choices.size():
					action(run.beat().choices[index].label, run.choose.bind(index))
			else:
				var last: bool = run.beat_index + 1 == scene.beats.size()
				var title := "Continuă"
				if last:
					var poiana: int = chapter.scenes.find_custom(func(episode: Dictionary):
						return episode.id == "poiana-albine")
					var opens_next: bool = player_controls and not showcase_active and poiana >= 0 \
						and run.scene_index > poiana and run.scene_index + 1 < chapter.scenes.size()
					if opens_next:
						action(title, func(): return run.next() and run.visit(run.completed), true)
					else:
						title = "Începe confruntarea" if scene.id == "gradina" else "Încheie scena"
						action(title, run.next, true)
				else:
					action(title, run.next, true)
		"revisit":
			meta.text = "Scenă parcursă · Adaptare după Ion Creangă, pp. " + scene.pages + " din PDF"
			for beat in scene.beats:
				line(beat.text if not beat.has("speaker") else beat.speaker + "  „" + beat.text + "”")
			action("Înapoi la progres", run.return_to_progress, true)
		"between":
			if run.completed < chapter.scenes.size():
				if run.at_poiana_checkpoint():
					heading.text = "Capitol încheiat"
				line("Următorul loc pe hartă este " + chapter.scenes[run.completed].title + ".")
				action("Mergi mai departe", run.visit.bind(run.completed), true)
				if run.at_poiana_checkpoint():
					action("Recapitulează capitolul", run.start_quiz, true)
			else:
				heading.text = "Capitol încheiat" if run.at_poiana_checkpoint() else "Basm încheiat"
				action("Începe recapitularea", run.start_quiz)
				var recap := actions.get_child(0) as Button
				recap.autowrap_mode = TextServer.AUTOWRAP_OFF
				recap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
					recap.add_theme_color_override(state, CHAPTER_INK)
		"fight":
			show_boss(battle)
		"ending":
			meta.text = "Epilog. Ion Creangă, p. 22 din PDF"
			heading.text = "Înapoi la Sfânta Duminică" if returning_to_island else "Înapoi la curte"
			line(chapter.ending[run.beat_index])
			action("Încheie prima probă" if run.beat_index + 1 == chapter.ending.size() else "Continuă", run.next, true)
		"quiz", "quiz-feedback":
			show_question()
		"results":
			show_results()
	if scene.id == "fantana" and run.mode in ["between", "revisit"] and not guide.visible:
		var link := button("Atelier de lectură   ·   Fântâna")
		link.name = "Atelier"
		link.size_flags_horizontal = Control.SIZE_SHRINK_END
		link.pressed.connect(_open_workshop.bind(link))
		actions.add_child(link)
	if player_controls:
		if player.restoring and well_reading:
			for i in player.restore_frame:
				well_stage.step_frame()
			well_stage.silent_seek = false
			if well_stage.shot == "cg04":
				sound.set_context("silent")
		player.restored_voice = {}
		player.remember()
		player.autosave()
		update_frame_controls()
		inline_nav.visible = vn_reading and not guide.visible
		back_button.disabled = player.trail.size() < 2
		history_button.disabled = player.trail.is_empty()
	else:
		remember_reading()
		history_button.disabled = reading_history.is_empty()
	update_map()
	focus_first_action.call_deferred()
	if previous and previous != art.texture and not reduced_motion and (story_scene or prologue) \
			and not well_reading and not stage_sprite.visible and not stage_listener.visible:
		outgoing_plate.texture = previous
		outgoing_plate.modulate.a = 1.0
		outgoing_plate.show()
		plate_dissolve = create_tween().set_trans(Tween.TRANS_SINE)
		plate_dissolve.tween_property(outgoing_plate, "modulate:a", 0.0, 0.24)
		plate_dissolve.finished.connect(_settle_plate)


func _open_workshop(origin: Button) -> void:
	workshop.begin(origin, run.observations.get("fantana/0", "Capacul și scara"))


func stage_character(scene: Dictionary, story_scene: bool) -> void:
	place_stage_characters(scene, run.beat() if story_scene else {}, run.beat_index, stage_sprite, stage_listener)
	speaker_portrait.texture = null
	speaker_portrait.visible = speaker_row.visible and stage_sprite.texture != null and stage_sprite.visible
	if speaker_portrait.visible:
		var head := AtlasTexture.new()
		head.atlas = stage_sprite.texture
		var source := head.atlas.get_size()
		var edge := minf(source.x, source.y) * 0.62
		head.region = Rect2(source.x * 0.5 - edge * 0.5, 0, edge, edge)
		speaker_portrait.texture = head


func place_stage_characters(scene: Dictionary, beat: Dictionary, index: int, actor: TextureRect, listener: TextureRect) -> void:
	var sprite_name := ""
	var listener_name := ""
	var left := false
	if not beat.is_empty():
		listener_name = beat.get("listener", "")
		match scene.id:
			"codru":
				sprite_name = "harap" if index == 0 else "span"
			"curte":
				if not String(beat.get("speaker", "")).is_empty():
					sprite_name = "span"
			"ostrov", "ostrov-cerb":
				if beat.get("art", scene.art) == "ostrov":
					sprite_name = "sfanta"
		sprite_name = beat.get("actor", sprite_name)
		left = beat.get("side", "right") == "left"

	listener.self_modulate = LISTENER_TINT
	actor.self_modulate = Color.WHITE
	listener.visible = not listener_name.is_empty()
	if listener.visible:
		var listener_x := 0.72 if left else 0.26
		place(listener, Vector2(listener_x, 1), Vector2(listener_x, 1), Rect2(-210, -694, 420, 608))
		listener.texture = pose_texture(listener_name, beat.get("listener_expression", ""))
	actor.visible = not sprite_name.is_empty()
	if actor.visible:
		var anchor_x := 0.33 if left else 0.67
		place(actor, Vector2(anchor_x, 1), Vector2(anchor_x, 1), Rect2(-248, -733, 496, 650))
		actor.texture = pose_texture(sprite_name, beat.get("expression", ""))


func pose_texture(actor: String, expression: String) -> Texture2D:
	var base := "res://assets/sprite-" + actor
	var variant := base + "-" + expression + ".webp"
	if not expression.is_empty() and ResourceLoader.exists(variant):
		return load(variant)
	return load(base + ".webp")


func update_audio(scene: Dictionary, story_scene: bool, fighting: bool) -> void:
	var context := "road"
	if fighting:
		context = "battle"
	elif story_scene and scene.id == "fantana":
		context = "forest" if run.beat_index in [0, 3, 5, 6, 8, 9] else "well"
		if run.beat_index == 5 and run.choice_index == 1:
			context = "well"
	elif story_scene and scene.id in ["ostrov", "pod-furnici"]:
		context = "water"
	elif story_scene and scene.id in ["curte", "ospat"]:
		context = "interior"
	elif story_scene and scene.id in ["codru", "cerb", "gradina"]:
		context = "forest"
	if story_scene:
		context = run.beat().get("soundscape", scene.get("soundscape", context))
	elif run.mode == "between":
		context = scene.beats.back().get("soundscape", scene.get("soundscape", context))
	sound.set_context(context)
	if story_scene:
		var key := "%s/%d" % [scene.id, run.beat_index]
		if not run.feedback.is_empty() or guide.visible:
			sound.stop_voice()
		elif audio_page != key:
			sound.speak(run.beat().get("voice_id", ""), player.restored_voice if player_controls else {})
		if audio_page != key and not (player_controls and player.restoring) and run.beat().has("cue") and not (well_reading and run.beat().cue == "wood"):
			sound.cue(run.beat().cue)
		audio_page = key
	else:
		sound.stop_voice()
		audio_page = ""


func battle_cue(command: String, battle: Dictionary) -> String:
	match command:
		"guard":
			return "guard"
		"gather":
			return "danger"
		"throw_hide":
			return "throw"
		"escape":
			return "escape" if battle.get("stagger") == 1 else "danger"
		_:
			return "select"


func show_boss(battle: Dictionary) -> void:
	meta.text = "Confruntare. Tura %d" % battle.turn
	heading.text = battle.title
	var resistance := HBoxContainer.new()
	resistance.add_theme_constant_override("separation", 14)
	var health_text := label("Harap-Alb   %d/%d rezistență" % [battle.hp, battle.max_hp], 16, LIGHT_INK)
	health_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	resistance.add_child(health_text)
	var bar := ProgressBar.new()
	bar.max_value = battle.max_hp
	bar.value = battle.hp
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(130, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", box(DOCK_HOVER, DOCK_HOVER, 2))
	var health_ink := DOCK_NEGATIVE if battle.hp <= 2 else DOCK_POSITIVE
	bar.add_theme_stylebox_override("fill", box(health_ink, health_ink, 0))
	resistance.add_child(bar)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resistance.add_child(space)
	var intent := label(battle.enemy_intent, 17, DOCK_ACCENT)
	intent.custom_minimum_size.x = 475
	resistance.add_child(intent)
	copy.add_child(resistance)
	copy.add_child(label(battle.objective, 16, DOCK_MUTED))
	copy.add_child(label(battle.phase, 21, DOCK_ACCENT))
	if not run.feedback.is_empty():
		copy.add_child(label(run.feedback, 18, DOCK_POSITIVE if run.feedback_tone == "good" else DOCK_NEGATIVE))
	elif not battle.hint.is_empty():
		copy.add_child(label(battle.hint, 17, DOCK_MUTED))
	for index in battle.actions.size():
		var option: Dictionary = battle.actions[index]
		action(option.label, take_battle_turn.bind(index), battle.failed, option.get("description", ""), "", true)


func take_battle_turn(index: int) -> void:
	if battle_busy or guide.visible or run.mode != "fight":
		return
	var battle := run.boss_view()
	if index < 0 or index >= battle.actions.size():
		return
	battle_busy = true
	for control in actions.get_children():
		control.disabled = true
	var command: String = battle.actions[index].id
	var cue := battle_cue(command, battle)
	await battle_stage.resolve(command, reduced_motion, func():
		if run.fight(index):
			sound.cue(cue)
			if run.mode == "fight":
				render()
	)
	battle_busy = false
	render()


func focus_first_action() -> void:
	if guide.visible or battle_busy or art_only:
		return
	if player_controls and player.inline_cursor >= 0:
		inline_continue.grab_focus()
		return
	if player_controls and choice_overlay.visible and frame_button.visible and not frame_button.disabled:
		frame_button.grab_focus()
		return
	if choice_overlay.visible or footer_choices:
		var options: Array[Button] = []
		for control in actions.get_children():
			options.append(control as Button)
		ChoiceNavigation.wire(options, footer_choices)
	if is_instance_valid(essay_input):
		essay_input.grab_focus()
	elif actions.get_child_count() > 0:
		actions.get_child(0).grab_focus()


func show_question() -> void:
	var answered: bool = run.mode == "quiz-feedback"
	var question := run.question()
	meta.text = "Recapitulare BAC. Întrebarea %d din %d" % [run.answers.size() + (0 if answered else 1), run.quiz_limit()]
	heading.text = question.question
	if answered:
		line("Răspuns corect." if run.feedback_tone == "good" else "Răspunsul corect: " + question.options[int(question.answer)])
		line(run.feedback, DOCK_POSITIVE if run.feedback_tone == "good" else DOCK_NEGATIVE)
		action("Vezi rezultatul" if run.answers.size() == run.quiz_limit() else "Următoarea întrebare", run.quiz_next, true)
	else:
		for index in question.options.size():
			action(question.options[index], run.answer.bind(index))


func show_results() -> void:
	var final_evaluation: bool = not run.at_poiana_checkpoint()
	meta.text = "Recapitulare BAC · Scor %d/%d" % [run.score(), run.quiz_limit()]
	heading.text = "Din poveste în eseu"
	if not final_evaluation:
		line("Formulează un răspuns în trei pași.")
		line("De ce acceptă fiul craiului să jure la fântână? Susține explicația cu un detaliu din text.")
	var essay := TextEdit.new()
	essay_input = essay
	essay.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	essay.custom_minimum_size.y = 90
	essay.placeholder_text = "Idee → exemplu → explicație"
	essay.text = run.essay
	essay.text_changed.connect(func():
		if essay == essay_input:
			run.essay = essay.text
	)
	essay.gui_input.connect(leave_essay_with_tab.bind(essay))
	if final_evaluation:
		show_essay_practice(essay)
	else:
		copy.add_child(essay)
		var model_text: String = chapter.notes.fantana.idea + " " + chapter.notes.fantana.example + " " + chapter.notes.fantana.explanation
		var model := label(model_text, 19, DOCK_MUTED)
		model.hide()
		var show_model := button("Vezi un model de răspuns")
		show_model.toggle_mode = true
		show_model.toggled.connect(func(open: bool):
			model.visible = open
			show_model.text = "Ascunde modelul" if open else "Vezi un model de răspuns"
		)
		copy.add_child(show_model)
		copy.add_child(model)
	if player_controls:
		var leave := button("Salvează și revino la meniu")
		leave.size_flags_horizontal = Control.SIZE_SHRINK_END
		leave.pressed.connect(func():
			run.essay = essay.text
			if player.save_results():
				return_to_menu_requested.emit()
		)
		actions.add_child(leave)
	if run.at_poiana_checkpoint() and run.completed < chapter.scenes.size():
		action("Continuă povestea", run.visit.bind(run.completed), true)


func essay_journal_locked() -> bool:
	return run.mode == "results" and not run.at_poiana_checkpoint() \
		and run.essay_mode == "simulation" and run.essay_prompt not in run.attempts


func show_essay_practice(essay: TextEdit) -> void:
	var prompts: Dictionary = chapter.essay_practice
	var keys := prompts.keys()
	var selectors := HBoxContainer.new()
	selectors.add_theme_constant_override("separation", 14)
	copy.add_child(selectors)
	var prompt_label := label("Cerință", 19, LIGHT_INK)
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	selectors.add_child(prompt_label)
	var prompt := OptionButton.new()
	prompt.name = "EssayPrompt"
	for key in keys:
		prompt.add_item(prompts[key].title)
	prompt.select(keys.find(run.essay_prompt))
	selectors.add_child(prompt)
	var mode_label := label("Mod", 19, LIGHT_INK)
	mode_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	selectors.add_child(mode_label)
	var mode := OptionButton.new()
	mode.name = "EssayMode"
	mode.add_item("Simulare")
	mode.add_item("Studiu liber")
	mode.select(0 if run.essay_mode == "simulation" else 1)
	selectors.add_child(mode)

	var question := label("", 23, LIGHT_INK)
	copy.add_child(question)
	var guidance := label("", 17, DOCK_MUTED)
	copy.add_child(guidance)
	essay.custom_minimum_size.y = 126
	copy.add_child(essay)

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	copy.add_child(tools)
	var submit := button("Salvează prima încercare")
	submit.name = "EssaySubmit"
	tools.add_child(submit)
	var show_model := button("Vezi un model de răspuns")
	show_model.name = "EssayModel"
	show_model.toggle_mode = true
	tools.add_child(show_model)
	var first := button("Prima încercare")
	first.toggle_mode = true
	tools.add_child(first)
	var archive := TextEdit.new()
	archive.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	archive.custom_minimum_size.y = 126
	archive.editable = false
	archive.hide()
	copy.add_child(archive)
	first.toggled.connect(func(open: bool):
		archive.visible = open
		if open:
			archive.text = run.attempts[run.essay_prompt]
	)
	if not run.recovered.is_empty():
		var legacy := button("Ciornă veche")
		legacy.name = "LegacyDraft"
		legacy.toggle_mode = true
		tools.add_child(legacy)
		var note := label("Cerință necunoscută. Copiază textul în rubrica potrivită.", 18, LIGHT_INK)
		note.hide()
		copy.add_child(note)
		var recovered := archive.duplicate(0) as TextEdit
		recovered.name = "LegacyText"
		recovered.text = run.recovered
		copy.add_child(recovered)
		legacy.toggled.connect(func(open: bool):
			note.visible = open
			recovered.visible = open
		)
	var revision := label("", 19, LIGHT_INK)
	copy.add_child(revision)
	var model := label("", 19, DOCK_MUTED)
	copy.add_child(model)

	var refresh := func():
		var entry: Dictionary = prompts[run.essay_prompt]
		var locked := essay_journal_locked()
		question.text = entry.question
		guidance.text = "Alege două referințe din jurnal ori scrie-le în ciornă. La fiecare, explică ce susține."
		if run.essay_mode == "simulation":
			guidance.text = "Țintește cel puțin 400 de cuvinte. Poți salva și o încercare mai scurtă. " \
				if run.essay_prompt != "argument" else ""
			if locked:
				guidance.text += "Alege două repere din poveste și scrie-le în ciornă. Jurnalul și modelul se deschid la revizie."
			else:
				guidance.text += "Verifică reperele în jurnal."
		if entry.has("guidance"):
			guidance.text += "\n" + entry.guidance
		submit.visible = locked
		first.visible = run.attempts.get(run.essay_prompt) is String
		first.button_pressed = false
		show_model.disabled = locked
		show_model.set_pressed_no_signal(false)
		show_model.text = "Vezi un model de răspuns"
		model.hide()
		model.text = ""
		revision.text = "La revizie\n" + entry.revision if not locked else ""
		revision.visible = not locked
		journal_button.disabled = locked
	prompt.item_selected.connect(func(index: int):
		run.essay = essay.text
		run.essay_prompt = keys[index]
		essay.text = run.essay
		essay.clear_undo_history()
		refresh.call()
	)
	mode.item_selected.connect(func(index: int):
		run.essay = essay.text
		run.essay_mode = "simulation" if index == 0 else "free"
		refresh.call()
	)
	submit.pressed.connect(func():
		run.essay = essay.text
		if essay.text.strip_edges().is_empty():
			guidance.text = "Scrie o primă încercare înainte să deschizi modelul."
			essay.grab_focus()
			return
		run.attempts[run.essay_prompt] = essay.text
		if player_controls and not player.save_results():
			run.attempts.erase(run.essay_prompt)
			return
		refresh.call()
		show_model.grab_focus()
	)
	show_model.toggled.connect(func(open: bool):
		model.text = prompts[run.essay_prompt].model if open else ""
		model.visible = open
		show_model.text = "Ascunde modelul" if open else "Vezi un model de răspuns"
	)
	show_model.gui_input.connect(func(event: InputEvent):
		if not show_model.button_pressed or not event is InputEventKey or not event.pressed:
			return
		var bar := reading_scroll.get_v_scroll_bar()
		match event.keycode:
			KEY_HOME: bar.value = 0
			KEY_END: bar.value = bar.max_value
			KEY_PAGEUP: bar.value -= bar.page * 0.9
			KEY_PAGEDOWN: bar.value += bar.page * 0.9
			_: return
		show_model.accept_event()
	)
	refresh.call()


func leave_essay_with_tab(event: InputEvent, essay: TextEdit) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		var destination := essay.find_prev_valid_focus() if event.shift_pressed else essay.find_next_valid_focus()
		if destination != null:
			essay.accept_event()
			destination.grab_focus()


func update_map() -> void:
	for index in map_buttons.size():
		var marker := map_buttons[index]
		var done: bool = index < run.completed
		marker.disabled = not run.map_enabled(index)
		var active: bool = not marker.disabled and index == run.scene_index and run.mode in ["scene", "revisit", "fight", "ending"]
		marker.text = ("●  " if active else ("✓  " if done else "–  ")) + chapter.scenes[index].title
		marker.add_theme_color_override("font_color", ACCENT if active else (SUCCESS if done else INK))
	status.text = "Locuri încheiate   %d/%d" % [run.completed, chapter.scenes.size()]
	meter.value = run.completed
	journal_button.text = "Jurnal · Fișe %d/%d" % [run.notes.size(), chapter.notes.size()]
	journal_button.disabled = essay_journal_locked()


func action(title: String, callback: Callable, primary := false, description := "", cue := "", battle_action := false) -> void:
	var control := button(title)
	var centered := actions.get_parent() == choice_overlay or footer_choices
	var battle_command: bool = run.mode == "fight"
	control.alignment = HORIZONTAL_ALIGNMENT_CENTER if centered or battle_command else HORIZONTAL_ALIGNMENT_LEFT
	control.tooltip_text = description
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control.custom_minimum_size.y = 54 if centered else 38
	if footer_choices:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary:
		control.autowrap_mode = TextServer.AUTOWRAP_OFF
		if vn_reading:
			control.text = title + "   ▸"
		control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if run.mode == "intro" else Control.SIZE_SHRINK_END
		control.add_theme_stylebox_override("normal", box(DOCK_ACCENT, DOCK_EDGE, 4, 14, 6))
		control.add_theme_stylebox_override("hover", box(LIGHT_INK, DOCK_ACCENT, 4, 14, 6))
		control.add_theme_stylebox_override("pressed", box(PAPER, DOCK_ACCENT, 4, 14, 6))
		control.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, LIGHT_INK, 4))
		control.add_theme_color_override("font_focus_color", INK)
		if vn_reading:
			control.add_theme_stylebox_override("normal", box(Color.TRANSPARENT, Color.TRANSPARENT, 4, 12, 4))
			control.add_theme_color_override("font_color", DOCK_ACCENT)
			control.add_theme_color_override("font_focus_color", DOCK_ACCENT)
			if well_reading:
				control.add_theme_stylebox_override("focus", box(Color("#25413c"), DOCK_EDGE, 4, 12, 4))
				control.add_theme_stylebox_override("hover", box(Color("#31514b"), DOCK_ACCENT, 4, 12, 4))
				control.add_theme_stylebox_override("pressed", box(Color("#51271e"), DOCK_ACCENT, 4, 12, 4))
				for state in ["font_hover_color", "font_pressed_color"]:
					control.add_theme_color_override(state, LIGHT_INK)
	else:
		control.add_theme_stylebox_override("normal", box(DOCK, DOCK_EDGE, 4, 12, 6))
		control.add_theme_stylebox_override("hover", box(DOCK_HOVER, DOCK_ACCENT, 4, 12, 6))
		control.add_theme_stylebox_override("pressed", box(DOCK_HOVER, DOCK_ACCENT, 4, 12, 6))
		var focus := box(Color.TRANSPARENT, DOCK_ACCENT, 4)
		focus.set_border_width_all(3)
		control.add_theme_stylebox_override("focus", focus)
		for state_name in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			control.add_theme_color_override(state_name, LIGHT_INK)
	if centered and well_reading:
		control.alignment = HORIZONTAL_ALIGNMENT_LEFT
		control.custom_minimum_size.y = 53
		control.add_theme_font_size_override("font_size", 19)
		control.add_theme_stylebox_override("normal", box(Color("#122324f5"), Color("#ac8758"), 5, 22, 6))
		control.add_theme_stylebox_override("hover", box(Color("#403026fa"), DOCK_ACCENT, 5, 22, 6))
		control.add_theme_stylebox_override("pressed", box(Color("#6d3627"), LIGHT_INK, 5, 22, 6))
		var marker := box(Color.TRANSPARENT, DOCK_ACCENT, 4)
		marker.set_border_width_all(2)
		marker.border_width_left = 6
		control.add_theme_stylebox_override("focus", marker)
		control.add_theme_color_override("font_focus_color", DOCK_ACCENT)
	if battle_command:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if guide.visible:
		control.focus_mode = Control.FOCUS_NONE
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cue.is_empty():
		cue = "page" if primary or well_reading else "select"
	if battle_action:
		control.disabled = battle_busy
		control.pressed.connect(callback)
	else:
		control.pressed.connect(run_action.bind(callback, cue))
	actions.add_child(control)


func line(value: String, color := LIGHT_INK) -> void:
	var text := label(value, 23, color)
	if well_reading:
		text.add_theme_font_override("font", serif)
		text.add_theme_font_size_override("font_size", 26 if color == LIGHT_INK else 22)
	if run.mode in ["prologue", "scene", "ending"] and not choice_pending():
		text.mouse_filter = Control.MOUSE_FILTER_STOP
		text.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text.gui_input.connect(advance_from_text.bind(text))
	copy.add_child(text)


func advance_from_text(event: InputEvent, text: Label) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		text.accept_event()
		if not event.pressed:
			if player_controls and well_reading and well_stage.frame_index < well_stage.frame_queue.size():
				advance_frame()
			elif actions.get_child_count() == 1:
				actions.get_child(0).pressed.emit()


func button(value: String) -> Button:
	var control := Button.new()
	control.text = value
	control.custom_minimum_size.y = 36
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return control


func label(value: String, size: int, color := INK, use_serif := false) -> Label:
	var control := Label.new()
	control.text = value
	control.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control.add_theme_font_size_override("font_size", size)
	control.add_theme_color_override("font_color", color)
	if use_serif:
		control.add_theme_font_override("font", serif)
	return control


func texture(asset: String) -> TextureRect:
	var control := TextureRect.new()
	control.texture = load("res://assets/" + asset + ".webp")
	control.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	control.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.clip_contents = true
	return control


func column(parent: Node, gap: int) -> VBoxContainer:
	var container := VBoxContainer.new()
	container.add_theme_constant_override("separation", gap)
	parent.add_child(container)
	return container


func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func studio_theme() -> Theme:
	var skin := Theme.new()
	skin.default_font_size = 17
	skin.set_stylebox("panel", "PanelContainer", box(PAGE, PAGE, 2, 14, 14))
	var window_border := box(BG, BG, 2, 6, 6)
	window_border.expand_margin_top = 30
	skin.set_stylebox("embedded_border", "Window", window_border)
	skin.set_stylebox("embedded_unfocused_border", "Window", window_border)
	skin.set_color("title_color", "Window", LIGHT_INK)
	skin.set_stylebox("normal", "Button", box(PAPER, EDGE, 2, 11, 6))
	skin.set_stylebox("hover", "Button", box(HOVER, ACCENT, 2, 11, 6))
	skin.set_stylebox("pressed", "Button", box(HOVER, ACCENT, 2, 11, 6))
	skin.set_stylebox("disabled", "Button", box(PAPER, PAPER, 2, 11, 6))
	var focus := box(Color.TRANSPARENT, ACCENT, 2)
	focus.set_border_width_all(2)
	skin.set_stylebox("focus", "Button", focus)
	for state_name in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		skin.set_color(state_name, "Button", INK)
	skin.set_color("font_disabled_color", "Button", MUTED)
	skin.set_stylebox("normal", "TextEdit", box(PAPER, EDGE, 2, 9, 6))
	skin.set_stylebox("focus", "TextEdit", focus)
	skin.set_color("font_color", "TextEdit", INK)
	skin.set_color("font_placeholder_color", "TextEdit", MUTED)
	skin.set_color("caret_color", "TextEdit", INK)
	skin.set_color("selection_color", "TextEdit", HOVER)
	return skin

func box(fill: Color, stroke: Color, radius: int, x := 0, y := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = stroke
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = x
	style.content_margin_right = x
	style.content_margin_top = y
	style.content_margin_bottom = y
	return style
