extends Window

# An independent reading exercise. No writing is copied into the chapter or history.
const INK := Color("#252e26")
const RUST := Color("#853c28")
const GREEN := Color("#22503e")
const TITLES := [
	"Ce trădează lipsa de experiență?",
	"De ce pare sigură coborârea?",
	"De la libertate la supunere",
	"Recitește ce ai scris",
	"Din memorie, înapoi în codru",
	"Ce a văzut cititorul înaintea eroului?"
]
const PROMPTS := [
	"Ce fapt arată cel mai direct că fiul craiului nu bănuiește capcana? Compară detaliile din basm, redate aici în cuvintele noastre.",
	"Compară explicațiile. Apără una dintre ele sau scrie propria interpretare. De ce ieșirea Spânului nu garantează și ieșirea fiului craiului?",
	"Scrie două sau trei fraze. Ce trăsătură îl face pe fiul craiului vulnerabil? Leagă un detaliu al coborârii de jurământ și de schimbarea statutului.",
	"Compară răspunsul tău cu exemplul. Îl poți revizui aici. Sunt posibile și alte lecturi susținute prin text.",
	"Cum îți poți da seama că drumeții întâlniți în codru sunt același om? Alege un semn care se schimbă și unul care rămâne. Ce explică ele despre încrederea eroului?",
	"Compară semnele alese de tine cu cele din adaptare. Ce altă explicație ai putea susține?"
]
const DETAILS := [
	"Fiul craiului îl ceartă pe Spân când acesta varsă apa.",
	"Fiul craiului urmează îndemnul Spânului și coboară.",
	"Fiul craiului își dezvăluie identitatea sub amenințare."
]
const FEEDBACK := [
	"Mustrarea arată că eroul pricepe cât de prețioasă e apa pe arșiță. Ca să dovedești naivitatea, caută momentul când se încrede totuși în călăuză.",
	"Coborârea arată încrederea pe care o acordă călăuzei. Naratorul îl numește „boboc în felul său la trebi de aieste” (p. 15). Gestul singur nu explică jurământul. Ce se schimbă sus?",
	"Răspunsul arată că vrea să trăiască (p. 16). Acum știe deja că este prins. Pentru a explica de ce n-a prevăzut primejdia, întoarce-te la invitație."
]
const READINGS := [
	"Îl convinge exemplul Spânului, care a urcat pe aceeași scară.",
	"Îl convinge promisiunea răcorii, după drumul prin arșiță."
]
const QUESTIONS := [
	"Ce a putut face Spânul după ce a ieșit, dar eroul nu mai poate face de jos?",
	"Arșița explică dorința de a coborî. Ce pericol trece eroul cu vederea?"
]
const MODEL := "Exemplu   •   Din naivitate, fiul craiului coboară pe singura scară, încurajat de întoarcerea Spânului. Când Spânul închide capacul și se urcă pe el, tânărul nu mai poate ieși singur. Ca să trăiască, jură supunere și devine sluga celui pe care îl angajase."
const RUBRIC := "Idee  ·  Ai numit o trăsătură, ca naivitatea?\nDovadă  ·  Ai ales un fapt precis, ca urcarea pe capac?\nExplicație  ·  Ai arătat cum controlul ieșirii îi permite Spânului să impună schimbul de roluri?"
const TRANSFER := "În joc, glasul și hainele se schimbă, dar oferta de a arăta drumul se repetă. Deghizarea îl poate face pe fiul craiului să creadă că întâlnește oameni diferiți. Cititorul recunoaște insistența aceleiași călăuze."

var step := 0
var options: Array[Button] = []
var input: TextEdit
var comment: Label
var forward: Button
var _origin: Button
var _body: VBoxContainer
var _scroll: ScrollContainer
var _title: Label
var _folio: Label
var _selected := -1
var _large: CheckButton
var _serif: Font
var _route := ""
var _locked := false
var _answer := -1
var _privacy: Label
var _save: Button
var _erase: Button
var _draft_path := "user://atelier-redactare.txt"


func setup(font: Font) -> void:
	_serif = font
	title = "Fântâna   ·   Atelier de lectură"
	transient = true
	exclusive = true
	unresizable = true
	close_requested.connect(finish)
	window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"):
			finish()
	)
	var paper := PanelContainer.new()
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	paper.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	_folio = _line(header, "", 16, RUST)
	_large = CheckButton.new()
	_large.text = "Text mărit"
	header.add_child(_large)
	_large.toggled.connect(func(_value: bool): _resize_text())
	_title = _line(page, "", 34, GREEN)
	_title.add_theme_font_override("font", _serif)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	page.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	_scroll.add_child(_body)
	var footer := HBoxContainer.new()
	page.add_child(footer)
	var back := Button.new()
	back.text = "Înapoi la poveste"
	back.pressed.connect(finish)
	footer.add_child(back)
	_privacy = _line(footer, "", 15, INK)
	_save = Button.new()
	_save.text = "Salvează local"
	_save.pressed.connect(_write_draft)
	footer.add_child(_save)
	_erase = Button.new()
	_erase.text = "Șterge copia"
	_erase.pressed.connect(_delete_draft)
	footer.add_child(_erase)
	forward = Button.new()
	forward.custom_minimum_size.y = 46
	forward.pressed.connect(_advance)
	footer.add_child(forward)


func begin(origin: Button, observation: String) -> void:
	if visible:
		return
	_origin = origin
	_route = observation
	step = 0
	popup_centered(Vector2i(928, 640))
	_draw_page()


func finish() -> void:
	hide()
	_clear_page()
	if is_instance_valid(_origin):
		_origin.grab_focus.call_deferred()


func _clear_page() -> void:
	options.clear()
	input = null
	_selected = -1
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


func _line(parent: Control, value: String, size: int, color: Color) -> Label:
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_color_override("font_color", color)
	line.add_theme_font_size_override("font_size", size)
	line.text = value
	parent.add_child(line)
	return line


func _draw_page() -> void:
	var draft := input.text if input and step in [3, 5] else ""
	var writing := step in [2,3]
	var saved := FileAccess.file_exists(_draft_path)
	_save.visible = writing
	_erase.visible = writing and saved
	_privacy.text = "   Fără notă. Doar redactarea se poate salva manual."
	if writing:
		if step == 2 and saved:
			draft = FileAccess.get_file_as_string(_draft_path)
		_privacy.text = "   Copie locală" if saved else "   Nesalvat"
	_clear_page()
	var unit: String = ["01   DOVADĂ", "02   INTERPRETARE", "03   REDACTARE", "03   AUTOEVALUARE", "TRANSFER", "TRANSFER"][step]
	_folio.text = "ATELIER DE LECTURĂ     /     " + unit + "     •     Exercițiu original"
	_title.text = TITLES[step]
	_line(_body, PROMPTS[step], 19, INK)
	if step == 1:
		var verdict := "B   ·   Dovada directă" if _answer == 1 else "Alegerea ta, %s, este indirectă" % ["A","B","C"][_answer]
		_line(_body, verdict + "   —   " + FEEDBACK[_answer], 18, GREEN if _answer == 1 else RUST)
		_line(_body, "B   ·   Fiul coboară la îndemnul Spânului. Abia apoi se trântește capacul. Adaptare după Ion Creangă, Povestea lui Harap-Alb, pp. 15–16.", 17, GREEN)
	if step <= 1:
		var items: Array = DETAILS if step == 0 else READINGS
		for i in items.size():
			var item := Button.new()
			item.text = "  " + ["A", "B", "C"][i] + "    " + items[i]
			item.alignment = HORIZONTAL_ALIGNMENT_LEFT
			item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			item.custom_minimum_size.y = 48
			item.toggle_mode = true
			item.set_meta("plain", item.text)
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = Color("#225678")
			ring.set_border_width_all(3)
			item.add_theme_stylebox_override("focus", ring)
			var chosen := StyleBoxFlat.new()
			chosen.bg_color = Color("#c4ddcb")
			chosen.border_width_left = 8
			chosen.border_color = GREEN
			for state in ["pressed","hover_pressed"]:
				item.add_theme_stylebox_override(state, chosen)
				item.add_theme_color_override("font_" + state + "_color", INK)
			item.pressed.connect(_choose.bind(i))
			_body.add_child(item)
			options.append(item)
	if step == 2:
		_line(_body, "Un reper pentru comparație   ·   Spânul a urcat liber. Când coboară fiul craiului, cel rămas sus poate bloca ieșirea. Ce explică mai bine lectura ta, încrederea sau pericolul?", 18, INK)
		_line(_body, "Ai urmărit în joc   ·   " + _route, 17, GREEN)
	comment = _line(_body, "", 18, GREEN)
	if step in [1, 2, 3, 4, 5]:
		input = TextEdit.new()
		var edit_focus := StyleBoxFlat.new()
		edit_focus.draw_center = false
		edit_focus.border_color = Color("#225678")
		edit_focus.set_border_width_all(2)
		input.add_theme_stylebox_override("focus", edit_focus)
		input.custom_minimum_size.y = 100 if step in [3, 5] else 138
		input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		input.placeholder_text = "Scrie aici cu propriile cuvinte…"
		input.text = draft
		input.text_changed.connect(_validate)
		if writing:
			input.text_changed.connect(func(): _privacy.text = "   Modificări nesalvate")
		input.gui_input.connect(_tab)
		_body.add_child(input)
	if step == 3:
		comment.text = MODEL + "\n\n" + RUBRIC
	elif step == 5:
		comment.text = TRANSFER
	elif step == 0:
		_line(_body, "Ion Creangă   ·   Povestea lui Harap-Alb   ·   pp. 15–16 din ediția PDF", 16, RUST)
	forward.text = ["Compară interpretări", "Treci la redactare", "Vezi exemplul", "Încearcă în codru", "Vezi un reper", "Încheie atelierul"][step]
	_resize_text()
	_validate()
	var first: Control = options[0] if options else (forward if step in [3, 5] else input)
	first.grab_focus.call_deferred()
	_scroll.set_deferred("scroll_vertical", 0)


func _tab(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_TAB and event.pressed:
		input.accept_event()
		var target := input.find_prev_valid_focus() if event.shift_pressed else input.find_next_valid_focus()
		if target:
			target.grab_focus()


func _resize_text() -> void:
	for child in _body.get_children():
		child.add_theme_font_size_override("font_size", 22 if _large.button_pressed else 18)


func _choose(index: int) -> void:
	_selected = index
	for i in options.size():
		options[i].set_pressed_no_signal(i == index)
		options[i].text = options[i].get_meta("plain") + ("   •   Alegerea ta" if i == index else "")
	comment.text = "Ai ales %s. Apasă „Compară interpretări” pentru a vedea cum se leagă detaliile de text." % ["A","B","C"][index] if step == 0 else QUESTIONS[index]
	_validate()


func _write_draft() -> void:
	if step not in [2,3] or input.text.strip_edges().is_empty():
		return
	var file := FileAccess.open(_draft_path, FileAccess.WRITE)
	if not file:
		_privacy.text = "   Salvare eșuată"
		return
	file.store_string(input.text)
	file.close()
	_erase.show()
	_privacy.text = "   Salvat local" if FileAccess.get_file_as_string(_draft_path) == input.text else "   Salvare eșuată"


func _delete_draft() -> void:
	if DirAccess.remove_absolute(ProjectSettings.globalize_path(_draft_path)) == OK:
		_erase.hide()
		_privacy.text = "   Copie ștearsă"
	else:
		_privacy.text = "   Ștergere eșuată"


func _validate() -> void:
	forward.disabled = (step == 0 and _selected < 0) or (
		step in [1, 2, 4] and input.text.strip_edges().is_empty()
	)


func _advance() -> void:
	if _locked or forward.disabled or not visible:
		return
	_locked = true
	if step == 0:
		_answer = _selected
	if step == 5:
		finish()
	else:
		step += 1
		_draw_page()
	set_deferred("_locked", false)
