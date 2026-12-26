extends Control
## Cuts are subordinate to the current line. Only the player advances the story.
signal lid_struck
signal passage(index: int)
signal foley(id: String)
signal frame_changed
var manual := false
var frame_index := 0
var frame_queue: Array[Callable] = []
var silent_seek := false
var _frozen := false


func freeze(enabled: bool) -> void:
	_frozen = enabled
	for tween in [_sequence, _light, _breath]:
		if tween and tween.is_valid():
			if enabled:
				tween.pause()
			else:
				tween.play()
	set_process(visible and not _still and not enabled)
var _closed := ShaderMaterial.new()

const ROOT := "res://assets/well/"
const DESIGNS := ["s1","s2","s3","s4","s5","s6","h1","h2","h3","h4","h5","h6",
	"cg01","cg02","cg03","cg04","cg05","cg06","cg07","cg08","exterior","interior"]

var _plates: Dictionary[String, Texture2D] = {}
var _art: TextureRect
var _actor: TextureRect
var _other: TextureRect
var _sequence: Tween
var _light: Tween
var _breath: Tween
var _veil: ColorRect
var _time := 0.0
var _cool := false
var _still := false
var _pending := false
var shot := ""


func setup(background: TextureRect, actor: TextureRect, listener: TextureRect) -> void:
	_art = background
	_closed.shader = preload("res://well_closed.gdshader")
	_actor = actor
	_other = listener
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_veil = ColorRect.new()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stop()


func stop() -> void:
	_art.material = null
	if _sequence:
		_sequence.kill()
	if _light:
		_light.kill()
	if _breath:
		_breath.kill()
	_pending = false
	frame_queue.clear()
	frame_index = 0
	_veil.color = Color.TRANSPARENT
	shot = ""
	set_process(false)
	hide()


func present(id: String, option: int, reduced: bool) -> void:
	stop()
	if _plates.is_empty():
		for key in DESIGNS:
			_plates[key] = load(ROOT + key + ".png")
	show()
	_still = reduced
	set_process(not reduced)
	_sequence = create_tween()
	match id:
		"fantana_invitatia":
			if option == -1:
				_pair("s1", "h1")
				_after(1.05, _pair.bind("s2", "h1"))
			elif option == 0:
				_pair("s3", "h2")
				_after(1.45, _cut.bind("cg08"))
			else:
				_pair("s3", "h3")
				_after(1.45, _cut.bind("cg01"))
		"fantana_coborarea":
			_pair("s3", "h2")
			_after(1.0, _cut.bind("cg01"))
			_after(1.45, _cut.bind("cg02"))
		"fantana_capac":
			_pending = true
			_cut("cg02")
			if manual:
				_after(0.0, _lower_steps)
				_after(0.0, _cut.bind("cg03"))
				_after(0.0, _impact)
			else:
				_after(0.12, foley.emit.bind("rung"))
				_after(0.81, foley.emit.bind("rung_low"))
				_after(0.82, passage.emit.bind(1))
				_after(0.01, foley.emit.bind("water"))
				_after(0.89, _cut.bind("cg03"))
				_after(0.82, _impact)
				_after(1.13, foley.emit.bind("breath"))
			if manual and not silent_seek:
				foley.emit("rung")
		"fantana_intrebarea":
			_cut("cg05")
		"fantana_marturia":
			_solo("h4")
			_after(1.2, _solo.bind("h5"))
		"fantana_conditia":
			if option == -1:
				_solo("s5")
			elif option == 0:
				_solo("s4")
			else:
				_solo("h5")
		"fantana_ultimatum":
			_solo("s4")
		"fantana_juramant":
			_cut("cg06")
		"fantana_pecete":
			_cut("cg07")
		"fantana_numele":
			_pair("s6", "h6")
	_sequence.tween_interval(0.01)


func _after(seconds: float, action: Callable) -> void:
	if manual:
		frame_queue.append(action)
	else:
		_sequence.tween_interval(seconds)
		_sequence.tween_callback(action)


func step_frame() -> bool:
	if frame_index >= frame_queue.size():
		return false
	var cut := frame_queue[frame_index]
	frame_index += 1
	cut.call()
	if not silent_seek:
		frame_changed.emit()
	return true


func _lower_steps() -> void:
	passage.emit(1)
	if not silent_seek:
		foley.emit("water")


func _impact() -> void:
	if not _pending:
		return
	_pending = false
	_cut("cg04")
	passage.emit(2)
	if not silent_seek:
		lid_struck.emit()
		if manual:
			_breath = create_tween()
			_breath.tween_interval(1.13)
			_breath.tween_callback(foley.emit.bind("breath"))


func _expose(dark: float) -> void:
	if _light:
		_light.kill()
	_veil.color = Color(0.015, 0.03, 0.045, 0.0 if _still else dark)
	if not _still:
		_light = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_light.tween_property(_veil, "color:a", 0.0, 1.7 if dark > 0.6 else 0.24)


func _cut(key: String) -> void:
	shot = key
	_art.texture = _plates[key]
	_cool = key in ["cg04", "cg06", "interior"]
	_actor.hide()
	_other.hide()
	_art.material = _closed if _cool else null
	if _cool:
		_closed.set_shader_parameter("plate", {"cg04":4, "cg06":6, "interior":0}[key])
	_expose(0.63 if key == "cg04" else 0.32)


func _pose(node: TextureRect, key: String, x: float, y: float, height: float) -> void:
	node.texture = _plates[key]
	node.flip_h = false
	node.self_modulate = Color("#748c9e") if _cool else Color.WHITE
	node.set_anchors_preset(PRESET_TOP_LEFT)
	node.position = Vector2(x, y)
	node.size = Vector2(height * node.texture.get_width() / node.texture.get_height(), height)
	node.show()


func _pair(span: String, hero: String) -> void:
	shot = span + "/" + hero
	_art.texture = preload("res://assets/codru.webp")
	_cool = false
	var start_x := {"s1": -63, "s2": 0, "s3": -44, "s6": 46}
	_pose(_actor, span, start_x[span], 54, 802)
	_pose(_other, hero, 496, 76, 764)
	_expose(0.16)


func _solo(key: String) -> void:
	var hero := key.begins_with("h")
	_cut("interior" if hero else "exterior")
	shot = key
	_pose(_actor, key, 318 if hero else 440, 26, 1030)


func set_reduced(enabled: bool) -> void:
	_still = enabled
	if enabled and _light:
		_light.kill()
		_veil.color = Color.TRANSPARENT
	set_process(visible and not enabled and not _frozen)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _still or _cool:
		return
	# A few motes drifting through the shaft of light. No actor transforms.
	for i in 23:
		var t := _time * (0.25 + 0.04 * (i % 5)) + i * 1.71
		var x := fmod(i * 357.1, 1280.0) + 10 * sin(t)
		var y := fposmod(i * 101.9 - _time * (4 + i % 7), 610.0)
		var color := Color("#a5d9de") if _cool else Color("#ffda88")
		color.a = 0.22 * (1.0 + cos(t * 2)) * sin(y * PI / 610.0)
		draw_circle(Vector2(x,y), 1.0 + i % 3 * 0.45, color, true, -1.0, true)
