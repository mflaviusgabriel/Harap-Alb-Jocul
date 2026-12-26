extends PanelContainer

signal closed
signal sound_requested

const Clock = preload("res://demo_clock.gd")
const DURATION := 84.0
const STEPS := [
	{"seconds": 7, "kind": "checkpoint", "value": "prolog", "title": "Basmul începe cu o scrisoare", "caption": "Elevul urmărește ce îl pune pe fiul craiului în mișcare."},
	{"seconds": 6, "kind": "next", "title": "Un ajutor câștigat", "caption": "Bătrâna îi arată cum să găsească lucrurile și calul tatălui său."},
	{"seconds": 7, "kind": "next", "title": "Detaliul care revine", "caption": "Pielea de la pod va deveni o diversiune în Grădina Ursului."},
	{"seconds": 11, "kind": "checkpoint", "value": "fantana", "title": "Elevul alege ce urmărește", "caption": "Cine rămâne lângă capac și poate hotărî când se deschide fântâna?"},
	{"seconds": 8, "kind": "choice", "value": 0, "title": "Din alegere în argument", "caption": "Poziția Spânului explică de ce fiul craiului ajunge să accepte jurământul."},
	{"seconds": 8, "kind": "checkpoint", "value": "urs", "title": "Prima probă devine jucabilă", "caption": "Ursul doarme. Înainte de a aduna sălățile, elevul îi citește intenția."},
	{"seconds": 8, "kind": "battle", "value": ["observe", "gather"], "title": "Ursul se trezește", "caption": "Elevul vede năvala înainte să aleagă. Fuga grăbită consumă rezistență."},
	{"seconds": 7, "kind": "battle", "value": ["guard"], "title": "Garda câștigă timp", "caption": "Harap-Alb se ferește și poate arunca pielea fără să piardă rezistență."},
	{"seconds": 8, "kind": "battle", "value": ["throw_hide"], "title": "O singură tură de scăpare", "caption": "Ursul coboară botul la piele. Drumul către gard rămâne liber o tură."},
	{"seconds": 7, "kind": "battle", "value": ["escape"], "title": "Harap-Alb duce proba la capăt", "caption": "Scapă cu sălățile, așa cum îl învățase Sfânta Duminică."},
	{"seconds": 7, "kind": "checkpoint", "value": "cerb", "title": "Următoarea probă cere răbdare", "caption": "Jurnalul leagă detaliile din scene de exemple pe care elevul le poate argumenta la BAC."},
]

var apply_step: Callable
var elapsed := 0.0
var step_index := -1
var paused := false
var finished := false
var last_tick := 0
var durations := PackedFloat32Array()
var headline: Label
var detail: Label
var counter: Label
var pause_button: Button
var exit_button: Button
var sound_button: Button


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	headline = Label.new()
	headline.add_theme_font_size_override("font_size", 22)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(headline)
	detail = Label.new()
	detail.add_theme_font_size_override("font_size", 17)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(detail)
	counter = Label.new()
	counter.custom_minimum_size.x = 50
	row.add_child(counter)
	pause_button = Button.new()
	pause_button.text = "Pauză"
	pause_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pause_button.pressed.connect(toggle_pause)
	row.add_child(pause_button)
	sound_button = Button.new()
	sound_button.text = "Sunet pornit"
	sound_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sound_button.pressed.connect(func(): sound_requested.emit())
	row.add_child(sound_button)
	exit_button = Button.new()
	exit_button.text = "Ieși"
	exit_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exit_button.pressed.connect(stop)
	row.add_child(exit_button)
	for step in STEPS:
		durations.append(float(step.seconds))
	hide()
	set_process(false)


func start() -> void:
	elapsed = 0.0
	step_index = -1
	paused = false
	finished = false
	pause_button.text = "Pauză"
	exit_button.text = "Ieși"
	pause_button.show()
	show()
	last_tick = Time.get_ticks_usec()
	set_process(true)
	advance_by(0.0)
	pause_button.grab_focus.call_deferred()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_seconds := float(now - last_tick) / 1000000.0
	last_tick = now
	advance_by(frame_seconds)


func advance_by(delta: float) -> void:
	if not visible or paused or finished:
		return
	elapsed = minf(elapsed + delta, DURATION)
	var wanted := Clock.step_at(elapsed, durations)
	if wanted == -1:
		wanted = STEPS.size() - 1
	while step_index < wanted:
		step_index += 1
		var step: Dictionary = STEPS[step_index]
		if not apply_step.call(step):
			complete("Demonstrația s-a oprit. Poți reveni la meniu.")
			return
		headline.text = step.title
		detail.text = step.caption
	var remaining := ceili(DURATION - elapsed)
	counter.text = "%d:%02d" % [floori(float(remaining) / 60.0), remaining % 60]
	if elapsed >= DURATION:
		complete("Demo încheiat")


func complete(title: String) -> void:
	finished = true
	set_process(false)
	headline.text = title
	pause_button.hide()
	exit_button.text = "Meniu"
	exit_button.grab_focus()


func toggle_pause() -> void:
	last_tick = Time.get_ticks_usec()
	paused = not paused
	pause_button.text = "Continuă" if paused else "Pauză"


func stop() -> void:
	hide()
	set_process(false)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		stop()
