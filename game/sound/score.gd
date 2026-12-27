extends Node
## One continuous clock from the opening logo through the idle title screen.

const REFERENCE := 3.8
const WIND := preload("res://sound/vant.wav")
const BOOK := preload("res://sound/amurg.wav")
const DAWN := preload("res://sound/zori.wav")
const PAPER := preload("res://sound/file.wav")
var duration: float = REFERENCE
var _volume := 1.0
var _channels := {"music":1.0, "effects":1.0, "voice":1.0}
var _previous := -1.0
var _starts: Dictionary[AudioStreamPlayer, float] = {}
var _levels: Dictionary[AudioStreamPlayer, float] = {}
var _periods: Dictionary[AudioStreamPlayer, float] = {}
var _spoken := false
var _menu := false
var _instant := false
var _origin := -1.0
var _paper: AudioStreamPlayer
var _rustle := 0.0


func setup(voice: String = "V9") -> void:
	for player in _levels:
		player.stop()
		player.queue_free()
	_levels.clear()
	_periods.clear()
	_starts.clear()
	_previous = -1.0
	_origin = -1.0
	_menu = false
	_instant = false
	_spoken = false
	_rustle = 0.0
	duration = REFERENCE
	var path := "res://sound/V9.wav"
	if voice == "V9" and ResourceLoader.exists(path):
		var line := load(path) as AudioStream
		if line != null and line.get_length() > 0.0:
			duration = line.get_length()
			_spoken = true
			_starts[_player("Narator", line, -0.2)] = 10.0
	_starts[_player("Filament", preload("res://sound/filament.wav"), 5.0)] = 0.0
	_starts[_player("Ambianta", WIND, 0.0)] = 1.8
	_starts[_player("Muzica", BOOK, 0.0)] = 2.1
	_starts[_player("Efecte", preload("res://sound/coperta.wav"), -1.0)] = 5.8
	_starts[_player("Efecte", PAPER, -3.0)] = 7.0
	_starts[_player("Muzica", DAWN, -1.0)] = 10.0 + duration
	_paper = _player("Efecte", PAPER, -11.0)
	_paper.pitch_scale = 1.55


func _player(group: String, clip: AudioStream, db: float) -> AudioStreamPlayer:
	var bus := "Intro" + group
	if AudioServer.get_bus_index(bus) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var player := AudioStreamPlayer.new()
	player.stream = clip
	player.bus = bus
	add_child(player)
	_levels[player] = db_to_linear(db)
	return player


func enter_menu(instant: bool) -> void:
	if _menu:
		return
	_menu = true
	_instant = instant
	# On natural entry the title cadence and wind keep playing for 3.5 and 7.5 s.
	var music := 0.0 if instant else 1.8
	var air := 0.0 if instant else 4.5
	_repeat("Muzica", BOOK, -5.0, music, 19.0)
	_repeat("Muzica", DAWN, -10.0, music + 12.0, 19.0)
	_repeat("Ambianta", WIND, -3.0, air, 42.0)
	_repeat("Ambianta", WIND, -3.0, air + 21.0, 42.0)


func _repeat(group: String, clip: AudioStream, db: float, delay: float, period: float) -> void:
	var player := _player(group, clip, db)
	_starts[player] = delay
	_periods[player] = period


func cue() -> void:
	if _menu and _volume > 0.0:
		_rustle = 1.0
		_paper.volume_linear = _gain(_paper)
		_paper.play()


func set_mix(levels: Dictionary) -> void:
	_channels = levels.duplicate()
	set_volume(_volume)


func _gain(player: AudioStreamPlayer) -> float:
	var key := "effects"
	if player.bus == &"IntroNarator":
		key = "voice"
	elif player.bus == &"IntroMuzica":
		key = "music"
	return _volume * _levels[player] * _channels[key]


func set_volume(v: float) -> void:
	_volume = clampf(v, 0.0, 1.0)
	if _previous >= 0.0:
		_mix(_previous)


func _mix(t: float) -> void:
	var end_line := 10.0 + duration
	var duck := smoothstep(9.56, 10.0, t) * (1.0 - smoothstep(end_line, end_line + 0.62, t))
	var elapsed := maxf(0.0, t - _origin) if _origin >= 0.0 else 0.0
	for player in _starts:
		var gain := _gain(player)
		if _periods.has(player):
			var age := fposmod(elapsed - _starts[player], _periods[player])
			var ramp := 2.7 if player.stream == WIND else 0.55
			gain *= smoothstep(0.0, ramp, age)
		elif _instant:
			gain *= 1.0 - smoothstep(0.0, 0.1, elapsed)
		elif _spoken and _channels.voice > 0.0 and player.bus in [&"IntroMuzica", &"IntroAmbianta"]:
			gain *= lerpf(1.0, 0.58, duck)
		player.volume_linear = gain
	_paper.volume_linear = _gain(_paper) * _rustle


func tick(t: float) -> void:
	var entering := _menu and _origin < 0.0
	if entering:
		_origin = t
	if _rustle > 0.0:
		var age := _paper.get_playback_position()
		_rustle = 1.0 - smoothstep(0.35, 0.63, age)
		if _rustle == 0.0:
			_paper.stop()
	_mix(t)
	for player in _starts:
		var start := _starts[player]
		if _periods.has(player):
			var elapsed := t - _origin - start
			if elapsed < 0.0:
				continue
			# Schedule against the film clock so late frames never accumulate drift.
			var period := _periods[player]
			var offset := fposmod(elapsed, period)
			if entering or _cycle_due(_previous - _origin - start, elapsed, period):
				if offset < player.stream.get_length():
					player.play(offset)
			continue
		elif _menu:
			if _instant and t - _origin >= 0.1 and player.playing:
				player.stop()
			continue
		elif t < _previous:
			player.stop()
		var crossed := t < _previous or _previous < start
		if crossed and t >= start and t < start + player.stream.get_length():
			player.play(t - start)
	_previous = t


# Compare cycle numbers directly. Reconstructing absolute start times can lose
# a frame-aligned boundary when the cinematic clock has a fractional origin.
static func _cycle_due(before: float, now: float, period: float) -> bool:
	return now >= 0.0 and floori(before / period) < floori(now / period)
