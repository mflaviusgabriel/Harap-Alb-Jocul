extends Node

const ROAD := preload("res://assets/audio/road.ogg")
const TENSION := preload("res://assets/audio/tension.ogg")
const BATTLE := preload("res://assets/audio/battle.ogg")
const FOREST := preload("res://assets/audio/forest.ogg")
const WATER := preload("res://assets/audio/water.ogg")
const WOOD := preload("res://assets/audio/wood.wav")

const CONTEXTS := {
	"road": [ROAD, FOREST],
	"forest": [ROAD, FOREST],
	"interior": [ROAD, null],
	"tension": [TENSION, FOREST],
	"night": [TENSION, null],
	"still": [null, FOREST],
	"well": [TENSION, WATER],
	"water": [ROAD, WATER],
	"battle": [BATTLE, FOREST],
	"silent": [null, null],
}

const EFFECTS := {
	"select": WOOD,
	"wood": WOOD,
	"rung": preload("res://assets/audio/well-rung.wav"),
	"rung_low": preload("res://assets/audio/well-rung.wav"),
	"slam": preload("res://assets/audio/well-slam.wav"),
	"breath": preload("res://assets/audio/well-breath.wav"),
	"water": preload("res://assets/audio/water-accent.wav"),
	"page": preload("res://assets/audio/page.wav"),
	"guard": preload("res://assets/audio/guard.wav"),
	"throw": preload("res://assets/audio/throw.wav"),
	"danger": preload("res://assets/audio/bear-impact.wav"),
	"escape": preload("res://assets/audio/escape.wav"),
}


class LoopLayer extends AudioStreamPlayer:
	var base_db := -22.0
	var _target: AudioStream
	var _level := 1.0
	var _envelope := 0.0
	var _resume_at := 0.0
	var _enabled := true
	var _fade: Tween

	func select(next_stream: AudioStream) -> void:
		if next_stream == _target:
			return
		_target = next_stream
		_resume_at = 0.0
		if not _enabled:
			return
		cancel_fade()
		if not playing:
			_start_target(0.0)
			_fade_in()
		elif stream == _target:
			_fade_in()
		else:
			_fade = create_tween().set_trans(Tween.TRANS_SINE)
			_fade.tween_method(_apply_envelope, _envelope, 0.0, 0.28)
			_fade.tween_callback(_start_target.bind(0.0))
			if _target != null:
				_fade.tween_method(_apply_envelope, 0.0, 1.0, 0.43)

	func set_level(level: float) -> void:
		_level = level
		_apply_envelope(_envelope)

	func set_enabled(enabled: bool) -> void:
		if enabled == _enabled:
			return
		_enabled = enabled
		cancel_fade()
		if enabled:
			_start_target(_resume_at)
			_fade_in()
		else:
			_resume_at = get_playback_position() if stream == _target and playing else 0.0
			stop()

	func cancel_fade() -> void:
		if _fade != null:
			_fade.kill()
			_fade = null

	func _start_target(position: float) -> void:
		stop()
		stream = _target
		_apply_envelope(0.0)
		if stream != null:
			play(position)

	func _fade_in() -> void:
		if stream != null:
			_fade = create_tween().set_trans(Tween.TRANS_SINE)
			_fade.tween_method(_apply_envelope, _envelope, 1.0, 0.43)

	func _apply_envelope(value: float) -> void:
		_envelope = value
		volume_db = base_db + linear_to_db(maxf(0.0001, _level * _envelope))


var _context := "road"
var _loops: Dictionary = {}
var _music: LoopLayer
var _ambience: LoopLayer
var _effects: AudioStreamPlayer
var voice: AudioStreamPlayer
var history_voice: AudioStreamPlayer
var _spoken_id := ""
var _voice_level := 1.0
var _muted := false
var _music_level := 1.0
var _effects_level := 1.0


func _ready() -> void:
	for source in [ROAD, TENSION, BATTLE, FOREST, WATER]:
		var loop := source.duplicate() as AudioStreamOggVorbis
		loop.loop = true
		_loops[source] = loop

	_music = LoopLayer.new()
	_music.name = "Music"
	_music.base_db = -20.0
	add_child(_music)
	_music.set_level(_music_level)
	_music.set_enabled(not _muted)

	_ambience = LoopLayer.new()
	_ambience.name = "Ambience"
	_ambience.base_db = -19.0
	add_child(_ambience)
	_ambience.set_level(_effects_level)
	_ambience.set_enabled(not _muted)

	voice = AudioStreamPlayer.new()
	voice.name = "Voice"
	add_child(voice)
	history_voice = AudioStreamPlayer.new()
	history_voice.name = "HistoryVoice"
	add_child(history_voice)
	set_voice_volume(_voice_level)
	_effects = AudioStreamPlayer.new()
	_effects.name = "Effects"
	add_child(_effects)
	set_effects_volume(_effects_level)
	set_context(_context)


func set_voice_volume(value: float) -> void:
	_voice_level = clampf(value, 0.0, 1.0)
	if voice:
		voice.volume_db = -6.0 + linear_to_db(maxf(_voice_level, 0.0001))
		if history_voice:
			history_voice.volume_db = voice.volume_db
		if _voice_level == 0.0:
			stop_voice()
			stop_replay()


func stop_voice() -> void:
	_spoken_id = ""
	if voice:
		voice.stop()
		voice.stream = null


func has_voice(id: String) -> bool:
	return id.is_valid_identifier() and ResourceLoader.exists("res://assets/voice/%s.wav" % id)


func suspend_reading(paused: bool) -> void:
	voice.stream_paused = paused


func replay_voice(id: String) -> void:
	stop_replay()
	if not _muted and _voice_level > 0 and has_voice(id):
		history_voice.stream = load("res://assets/voice/%s.wav" % id)
		history_voice.play()


func stop_replay() -> void:
	if history_voice:
		history_voice.stop()
		history_voice.stream = null


func interrupt_reading() -> void:
	stop_voice()
	stop_replay()
	voice.stream_paused = false
	_effects.stop()


func _take(stream: AudioStream) -> String:
	if stream is AudioStreamWAV:
		return "%d/%d/%d" % [stream.mix_rate,stream.data.size(),hash(stream.data)]
	return str(stream.get_length())


func voice_marker() -> Dictionary:
	if not voice.playing or _spoken_id.is_empty() or voice.stream == null:
		return {}
	return {"id":_spoken_id, "take":_take(voice.stream),
		"offset_ms":int(voice.get_playback_position()*1000.0)}


static func interval_at(intervals: Array, elapsed_ms: int) -> int:
	# Production manifests use [start,end) in milliseconds.
	for i in intervals.size():
		if elapsed_ms >= intervals[i].at_ms and elapsed_ms < intervals[i].end_ms:
			return i
	return -1


func speak(id: String, marker := {}) -> bool:
	stop_voice()
	if _muted or _voice_level <= 0 or not id.is_valid_identifier():
		return false
	var path := "res://assets/voice/%s.wav" % id
	if not ResourceLoader.exists(path):
		return false
	var stream := load(path) as AudioStream
	if not play_voice(stream):
		return false
	_spoken_id = id
	if marker.get("id") == id and marker.get("take") == _take(stream):
		var offset := float(marker.get("offset_ms",0))/1000.0
		if offset < stream.get_length():
			voice.seek(offset)
	return true


func play_voice(stream: AudioStream) -> bool:
	stop_voice()
	if _muted or _voice_level <= 0 or not stream:
		return false
	voice.stream = stream
	voice.play()
	return voice.playing


func _exit_tree() -> void:
	stop_voice()
	stop_replay()
	for layer in [_music, _ambience]:
		if layer != null:
			layer.cancel_fade()
			layer.stop()
	if _effects != null:
		_effects.stop()


func set_context(id: String) -> void:
	if not CONTEXTS.has(id):
		return
	_context = id
	if _music == null:
		return
	var layers: Array = CONTEXTS[id]
	_music.select(_loops.get(layers[0]) as AudioStream)
	_ambience.select(_loops.get(layers[1]) as AudioStream)


func cue(id: String) -> void:
	var effect := EFFECTS.get(id) as AudioStream
	if _muted or _effects_level <= 0.0 or _effects == null or effect == null:
		return
	_effects.pitch_scale = 0.82 if id == "rung_low" else 1.0
	_effects.stream = effect
	_effects.play()


func set_muted(muted: bool) -> void:
	if muted == _muted:
		return
	_muted = muted
	if _music == null:
		return
	_music.set_enabled(not muted)
	_ambience.set_enabled(not muted)
	if muted:
		stop_voice()
		_effects.stop()


func set_music_volume(value: float) -> void:
	_music_level = clampf(value, 0.0, 1.0)
	if _music != null:
		_music.set_level(_music_level)


func set_effects_volume(value: float) -> void:
	_effects_level = clampf(value, 0.0, 1.0)
	if _effects != null:
		_ambience.set_level(_effects_level)
		_effects.volume_db = -15.0 + linear_to_db(maxf(0.0001, _effects_level))
		if _effects_level == 0.0:
			_effects.stop()
