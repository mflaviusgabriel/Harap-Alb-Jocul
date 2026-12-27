extends Node

const Snapshot = preload("res://player/snapshot.gd")
const Store = preload("res://player/save_store.gd")
const MAX_HISTORY := 120

var game
var store := Store.new()
var trail: Array = []
var slot_window: Window
var view: VBoxContainer
var review_window: Window
var review_view: VBoxContainer
var notification: Label
var origin: Control
var cursor := -1
var inline_cursor := -1
var inline_origin: Control
var can_save := false
var pending_slot := ""
var thumbnail := ""
var previous_auto := ""
var saved_state := {}
var restore_frame := 0
var restoring := false
var next_click := 0
var restored_voice: Dictionary = {}
var skip_timer: Timer

signal loaded


func setup(owner_ui) -> void:
	game = owner_ui
	store.validate = valid_payload
	slot_window = _window("Semne de carte", close_slots)
	view = _paper(slot_window)
	review_window = _window("Recitire", close_review)
	review_view = _paper(review_window)
	review_window.window_input.connect(review_input)
	skip_timer = Timer.new()
	skip_timer.one_shot = true
	skip_timer.wait_time = .65
	skip_timer.timeout.connect(func():
		if free_to_read():
			while game.well_stage.step_frame():
				pass
			next_click = Time.get_ticks_msec() + 180
	)
	add_child(skip_timer)
	notification = game.label("", 18, game.LIGHT_INK)
	notification.autowrap_mode = TextServer.AUTOWRAP_OFF
	notification.position = Vector2(30, 65)
	notification.add_theme_constant_override("outline_size", 8)
	notification.add_theme_color_override("font_outline_color", Color("18201c"))
	notification.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(notification)


func reset() -> void:
	end_inline_review()
	trail.clear()
	saved_state = {}
	previous_auto = ""
	restore_frame = 0


func _window(title: String, on_close: Callable) -> Window:
	var popup := Window.new()
	popup.title = title
	popup.unresizable = true
	popup.transient = true
	popup.exclusive = true
	popup.hide()
	popup.theme = game.theme
	popup.close_requested.connect(on_close)
	popup.window_input.connect(game.close_on_escape.bind(on_close))
	game.add_child(popup)
	return popup


func _paper(window: Window) -> VBoxContainer:
	var panel := PanelContainer.new()
	window.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return game.column(panel, 9)


func free_to_read() -> bool:
	return is_instance_valid(game.workshop) and not game.guide.visible and not game.battle_busy \
		and not game.contents.visible and not game.journal.visible and not game.history_window.visible \
		and not game.workshop.visible and not game.audio_options.visible \
		and not game.showcase_window.visible and not game.reset_dialog.visible \
		and not slot_window.visible and not review_window.visible


func step_back() -> void:
	if not free_to_read() or not game.vn_reading or game.art_only or trail.size() < 2:
		return
	var entering := inline_cursor < 0
	if entering:
		inline_origin = game.get_viewport().gui_get_focus_owner()
		skip_timer.stop()
		game.sound.suspend_reading(true)
		game.well_stage.freeze(true)
		inline_cursor = trail.size()-1
	inline_cursor = maxi(0, inline_cursor-1)
	game.show_inline_frame(trail[inline_cursor])
	if entering and not game.back_button.disabled:
		game.back_button.grab_focus()


func continue_inline() -> void:
	if inline_cursor < 0 or not free_to_read():
		return
	inline_cursor += 1
	if inline_cursor == trail.size()-1:
		end_inline_review(true)
	else:
		game.show_inline_frame(trail[inline_cursor])


func end_inline_review(restore_focus := false) -> void:
	if inline_cursor < 0:
		return
	inline_cursor = -1
	game.clear_inline_frame()
	game.sound.suspend_reading(false)
	game.well_stage.freeze(false)
	if restore_focus:
		if is_instance_valid(inline_origin) and inline_origin != game.back_button \
				and inline_origin.is_visible_in_tree() and not (inline_origin is BaseButton and inline_origin.disabled):
			_focus(inline_origin)
		else:
			game.focus_first_action()
	inline_origin = null


func capture() -> Dictionary:
	return {"state":Snapshot.capture(game.run), "history":trail.duplicate(true),
		"frame":game.well_stage.frame_index if game.well_reading else 0,
		"art_only":game.art_only, "voice":game.sound.voice_marker()}


func valid_payload(data: Dictionary) -> bool:
	if not data.get("state") is Dictionary or not data.get("history") is Array \
			or data.history.size() > MAX_HISTORY or not Snapshot.integer(data.get("frame"),0,3) \
			or not data.get("art_only") is bool or not data.get("voice") is Dictionary:
		return false
	if Snapshot.restored(data.state, game.run) == null:
		return false
	for entry in data.history:
		if not entry is Dictionary or not entry.get("pos") is Dictionary \
				or Snapshot.locate(entry.pos, game.chapter).is_empty():
			return false
		for key in ["text","who","place","art","voice","key","shot"]:
			if not entry.get(key) is String or entry[key].length() > 4000:
				return false
		if not entry.get("checkpoint") is Dictionary or not Snapshot.integer(entry.get("frame"),0,3) \
				or not Snapshot.integer(entry.get("frames"),int(entry.frame)+1,4):
			return false
		if not entry.checkpoint.is_empty() and (entry.pos.mode != "scene"
				or entry.checkpoint.get("choice") != "" or entry.checkpoint.get("beat") != entry.pos.beat
				or Snapshot.restored(entry.checkpoint, game.run) == null):
			return false
	for key in data.voice:
		if key not in ["id","offset_ms","take"]:
			return false
	if not data.voice.is_empty() and (not data.voice.get("id") is String
			or not data.voice.get("take") is String or not Snapshot.integer(data.voice.get("offset_ms"),0,3600000)):
		return false
	if data.frame > 0:
		var frame_limits := {"fantana_invitatia":1,"fantana_coborarea":2,"fantana_capac":3,"fantana_marturia":1}
		if data.state.scene != "fantana" or data.state.mode != "scene" \
				or data.frame > frame_limits.get(data.state.beat, 0):
			return false
	return true


func remember() -> void:
	if restoring or not game.vn_reading or game.copy.get_child_count() == 0:
		return
	var model = game.run
	var at := Snapshot.position(model)
	var current: Label = game.copy.get_child(0)
	var pos_frame: int = game.well_stage.frame_index if game.well_reading else 0
	var key := "%s/%s/%s/%s/%d" % [at.mode,at.scene,at.beat,at.choice,pos_frame]
	if not trail.is_empty() and trail.back().key == key:
		return
	var voice := ""
	if model.mode == "scene" and model.choice_index < 0:
		voice = model.beat().get("voice_id", "")
	var checkpoint := {}
	if game.well_reading or model.mode == "scene":
		if model.choice_index < 0 and model.beat().has("choices"):
			checkpoint = Snapshot.capture(model)
	var shot: String = game.well_stage.shot if game.well_reading else ""
	trail.append({"pos":at, "key":key, "place":game.heading.text, "who":game.speaker_name.text,
		"text":current.text + ("\n\n" + model.feedback if not model.feedback.is_empty() else ""),
		"art":game.art.texture.resource_path, "voice":voice, "shot":shot,
		"checkpoint":checkpoint, "frame":pos_frame,
		"frames":game.well_stage.frame_queue.size()+1 if game.well_reading else 1})
	if trail.size() > MAX_HISTORY:
		trail.pop_front()


func autosave() -> void:
	var model = game.run
	if restoring or game.showcase_active or game.guide.visible:
		return
	var pending: bool = model.mode == "scene" and model.choice_index < 0 and model.beat().has("choices")
	var entrance: bool = model.mode in ["scene","prologue"] and model.beat_index == 0
	if not pending and not entrance:
		return
	var at := Snapshot.position(model)
	var key: String = at.mode + "/" + at.scene + "/" + at.beat
	if previous_auto != key:
		var slot := store.rotate()
		if not slot.is_empty() and _save(slot, "") == OK:
			previous_auto = key


func save_results() -> bool:
	var slot := store.rotate()
	if slot.is_empty() or _save(slot, grab_thumbnail()) != OK:
		_message("Salvarea a eșuat. Progresul rămâne în joc. Încearcă din nou.")
		return false
	return true


func _save(slot: String, thumb: String) -> Error:
	var payload := capture()
	var result := store.write(slot, payload, game.heading.text, thumb)
	if result == OK:
		saved_state = payload.state
	return result


func save_on_exit() -> bool:
	if game.run.mode == "intro" or game.showcase_active or game.guide.visible:
		return true
	if saved_state == Snapshot.capture(game.run):
		return true
	return save_results()


func grab_thumbnail() -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var image: Image = game.get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return ""
	image.resize(320,200,Image.INTERPOLATE_LANCZOS)
	return Marshalls.raw_to_base64(image.save_jpg_to_buffer(.82))


func _message(text: String) -> void:
	notification.text = text
	get_tree().create_timer(3.0).timeout.connect(func():
		if notification.text == text:
			notification.text = ""
	)


func open_slots(write_allowed: bool, opener: Control = null, quick := false) -> void:
	origin = opener if opener else game.get_viewport().gui_get_focus_owner()
	can_save = write_allowed
	thumbnail = grab_thumbnail() if can_save else ""
	pending_slot = ""
	if quick:
		_request_write("quick")
		return
	_slots("manual")
	slot_window.popup_centered(Vector2i(850, 588))


func _button(parent: Node, title: String, callback: Callable) -> Button:
	var button: Button = game.button(title)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()


func _title(parent: Node, title: String) -> void:
	parent.add_child(game.label(title, 30, game.INK, true))
	parent.add_child(game.separator(game.EDGE))


func _slots(group: String) -> void:
	game.clear(view)
	_title(view, "◆  Semne de carte")
	var tabs := HBoxContainer.new()
	view.add_child(tabs)
	for pair in [["manual","Salvări manuale"],["auto","Salvări automate"],["quick","Salvare rapidă"]]:
		var tab := _button(tabs, pair[1], _slots.bind(pair[0]))
		tab.disabled = group == pair[0]
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 9)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.add_child(grid)
	for slot in store.slots(group):
		_slot(grid, slot, group)
	var close := _button(view, "Înapoi   ·   Esc", close_slots)
	_focus.call_deferred(close)


func _slot(grid: GridContainer, slot: String, group: String) -> void:
	var entry := store.read(slot)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(258, 0)
	card.add_theme_stylebox_override("panel", game.box(game.PAPER,game.EDGE,4,8,7))
	grid.add_child(card)
	var column: VBoxContainer = game.column(card, 4)
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y = 90
	if entry.has("data") and not entry.data.thumbnail.is_empty():
		var image := Image.new()
		if image.load_jpg_from_buffer(Marshalls.base64_to_raw(entry.data.thumbnail)) == OK:
			picture.texture = ImageTexture.create_from_image(image)
	if picture.texture:
		column.add_child(picture)
	else:
		picture.free()
		var placeholder: Label = game.label("◇", 35, game.ACCENT, true)
		placeholder.custom_minimum_size.y = 90
		placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		column.add_child(placeholder)
	var name := "Salvare rapidă" if slot == "quick" else ("Automată " if group == "auto" else "Loc ") + slot.right(1)
	var status: String = {"empty":"Liber", "corrupt":"Fișier deteriorat", "future":"Versiune mai nouă",
		"recovered":"Copie recuperabilă", "ok":entry.get("data",{}).get("title","")}.get(entry.status, "")
	column.add_child(game.label(name + "   ·   " + status, 16, game.INK))
	if entry.has("data"):
		var date := Time.get_datetime_string_from_unix_time(int(entry.data.unix), true)
		column.add_child(game.label(date.left(16) + " UTC", 13, game.MUTED))
	var controls := HBoxContainer.new()
	column.add_child(controls)
	var load_button := _button(controls, "Încarcă", load_slot.bind(slot))
	load_button.disabled = not entry.has("data")
	if can_save and group in ["manual","quick"]:
		var save_button := _button(controls, "Salvează", _request_write.bind(slot))
		save_button.disabled = entry.status == "future"


func _request_write(slot: String) -> void:
	if not can_save or not pending_slot.is_empty():
		return
	if store.read(slot).status == "empty":
		pending_slot = slot
		_write_confirmed()
		return
	pending_slot = slot
	game.clear(view)
	_title(view, "◆  Înlocuiești salvarea?")
	view.add_child(game.label("Salvarea existentă va fi mutată în copia de siguranță.",22,game.INK,true))
	_button(view, "Înlocuiește", _write_confirmed)
	var cancel := _button(view, "Anulează", close_slots)
	if not slot_window.visible:
		slot_window.popup_centered(Vector2i(580, 235))
	_focus.call_deferred(cancel)


func _write_confirmed() -> void:
	var slot := pending_slot
	pending_slot = ""
	var result := _save(slot, thumbnail)
	if slot_window.visible and slot != "quick":
		_slots("manual")
	else:
		close_slots()
	_message("Salvat local" if result == OK else "Salvarea a eșuat. Verifică spațiul și permisiunile.")


func close_slots() -> void:
	slot_window.hide()
	pending_slot = ""
	if is_instance_valid(origin) and origin.is_visible_in_tree():
		_focus.call_deferred(origin)


func load_slot(slot: String) -> bool:
	var entry := store.read(slot)
	if not entry.has("data"):
		_message("Salvare indisponibilă sau dintr-o versiune mai nouă.")
		return false
	close_slots()
	var ok := restore(entry.data.player)
	if ok and entry.status == "recovered":
		_message("Salvarea deteriorată a fost citită din copia de siguranță.")
	return ok


func resume_latest() -> bool:
	var entry := store.latest()
	if entry.has("data") and restore(entry.data.player):
		if entry.status == "recovered":
			_message("Progres restaurat din copia de siguranță.")
		return true
	_message("Nu există o salvare validă.")
	return false


func restore(data: Dictionary) -> bool:
	if not valid_payload(data):
		return false
	var model = Snapshot.restored(data.state, game.run)
	end_inline_review()
	restoring = true
	trail = data.history.duplicate(true)
	restore_frame = int(data.frame)
	restored_voice = data.voice
	game.sound.interrupt_reading()
	game.run = model
	saved_state = Snapshot.capture(model)
	game.showcase_active = false
	game.audio_page = ""
	game.art_only = data.art_only
	game.render()
	restoring = false
	previous_auto = ""
	loaded.emit()
	return true


func open_review(previous: bool) -> void:
	if trail.is_empty() or (previous and trail.size() < 2):
		return
	origin = game.get_viewport().gui_get_focus_owner()
	cursor = trail.size()-2 if previous else -1
	game.sound.suspend_reading(true)
	game.well_stage.freeze(true)
	_render_review()
	review_window.popup_centered(Vector2i(800, 570))


func review_input(event: InputEvent) -> void:
	if cursor < 0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT,KEY_RIGHT]:
			_move_review(-1 if event.keycode == KEY_LEFT else 1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_move_review(-1)


func _move_review(delta: int) -> void:
	var next := cursor + delta
	if next >= trail.size()-1:
		close_review()
		return
	cursor = maxi(next,0)
	_render_review()


func _render_review() -> void:
	game.clear(review_view)
	_title(review_view, "◆  Istoricul lecturii" if cursor < 0 else "◆  Cadru revăzut")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	review_view.add_child(scroll)
	var pages: VBoxContainer = game.column(scroll, 8)
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if cursor < 0:
		for i in range(trail.size()-1,-1,-1):
			var entry: Dictionary = trail[i]
			var tag: String = entry.place + ("  ·  " + entry.who if not entry.who.is_empty() else "")
			if entry.frames > 1:
				tag += "  ·  Cadru %d/%d" % [int(entry.frame)+1,entry.frames]
			var block := _button(pages, tag + "\n" + entry.text.left(160), _open_entry.bind(i))
			block.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			block.alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		var entry: Dictionary = trail[cursor]
		_review_picture(pages, entry)
		pages.add_child(game.label(entry.place + "   ·   " + entry.who,18,game.ACCENT))
		pages.add_child(game.label(entry.text,24,game.INK,true))
		if game.sound.has_voice(entry.voice):
			_button(pages, "Reascultă replica", game.sound.replay_voice.bind(entry.voice))
		if not entry.checkpoint.is_empty():
			_button(pages, "Reia alegerea de aici…", _confirm_branch)
	var navigation := HBoxContainer.new()
	review_view.add_child(navigation)
	if cursor >= 0:
		_button(navigation, "←  Anterior", _move_review.bind(-1)).disabled = cursor == 0
		_button(navigation, "Următor  →", _move_review.bind(1)).disabled = cursor >= trail.size()-1
		_button(navigation, "Listă", _open_entry.bind(-1))
	var close := _button(navigation, "Înapoi la lectură", close_review)
	_focus.call_deferred(close)


func _review_picture(parent: Node, entry: Dictionary) -> void:
	var texture := history_texture(entry.art)
	if texture == null:
		return
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y = 245
	parent.add_child(picture)


func history_texture(path: String) -> Texture2D:
	if not path.begins_with("res://assets/") or path.contains("..") \
			or path.get_extension() not in ["webp","png"] or not ResourceLoader.exists(path,"Texture2D"):
		return null
	return load(path) as Texture2D


func _open_entry(index: int) -> void:
	game.sound.stop_replay()
	cursor = index
	_render_review()


func _confirm_branch() -> void:
	game.clear(review_view)
	_title(review_view,"◆  Reiei această alegere?")
	review_view.add_child(game.label(
		"Progresul din sesiune după acest cadru va fi înlocuit. Salvările de pe disc rămân disponibile.",
		23,game.INK,true))
	_button(review_view,"Reia alegerea", _restart_branch)
	_focus.call_deferred(_button(review_view,"Anulează", _render_review))


func _restart_branch() -> void:
	if cursor < 0 or trail[cursor].checkpoint.is_empty():
		return
	var entry: Dictionary = trail[cursor]
	var data := {"state":entry.checkpoint, "history":trail.slice(0,cursor+1),
		"frame":entry.frame, "art_only":false, "voice":{}}
	close_review()
	restore(data)


func close_review() -> void:
	review_window.hide()
	game.sound.stop_replay()
	game.sound.suspend_reading(inline_cursor >= 0)
	game.well_stage.freeze(inline_cursor >= 0)
	if is_instance_valid(origin) and origin.is_visible_in_tree():
		_focus.call_deferred(origin)

