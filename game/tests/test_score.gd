extends SceneTree

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, tag: String) -> void:
	if not ok:
		failures += 1
		push_error(tag)


func run() -> void:
	var score := preload("res://sound/score.gd").new()
	root.add_child(score)
	var missing := not ResourceLoader.exists("res://sound/V9.wav")
	if "--require-v9" in OS.get_cmdline_user_args():
		verify(not missing, "Lipsește replica obligatorie V9 din intro")
	for voice in ["V9", "OFF", "unknown"]:
		score.setup(voice)
		await process_frame
		var active: bool = voice == "V9" and not missing
		verify(score._spoken == active, voice + " availability")
		verify(absf(score.duration - 3.8) < 0.01, voice + " duration")
		score.set_volume(1.0)
		score.tick(0.0)
		score.tick(9.0)
		var wind: AudioStreamPlayer
		for stem in score._starts:
			if stem.bus == "IntroAmbianta":
				wind = stem
		var original := wind.volume_linear
		score.tick(10.0)
		var narrators := 0
		for stem in score._starts:
			if stem.bus == "IntroNarator":
				narrators += 1
				verify(stem.playing and score._starts[stem] == 10.0, "replica la deschiderea cărții")
		verify(narrators == int(active), "un singur narator la reluare")
		score.set_mix({"voice":0.0, "music":0.0, "effects":0.0})
		for stem in score._starts:
			verify(stem.volume_linear < 0.00001, "mixer intro " + str(stem.bus))
		score.set_mix({"voice":1.0, "music":1.0, "effects":1.0})
		verify(absf(wind.volume_linear / original - (0.58 if active else 1.0)) < 0.01, "duck")
		score.tick(11.0 + score.duration)
		verify(is_equal_approx(wind.volume_linear, original), "release")
		var title := 14.5 + score.duration
		score.tick(title)
		score.enter_menu(false)
		score.tick(title + 0.02)
		verify(wind.playing and is_equal_approx(wind.volume_linear, original), "wind retained")
		score.enter_menu(true)
		verify(score._periods.size() == 4 and not score._instant, "single transition")
		if voice == "V9":
			for stem in score._periods:
				var previous := -1.0
				var triggered := 0
				var period := score._periods[stem]
				var delay := score._starts[stem]
				for frame in range(36000):
					var elapsed := (title + frame / 60.0) - title - delay
					if score._cycle_due(previous, elapsed, period):
						triggered += 1
					previous = elapsed
				verify(triggered == ceili((600.0 - delay) / period), "ten-minute loop")
		var count := score.get_child_count()
		for offset in [2.5, 6.0, 15.0, 27.0, 45.0, 183.0, 601.0]:
			score.tick(title + offset)
			var music := false
			var air := false
			for stem in score._periods:
				if stem.playing and stem.volume_linear > 0.0:
					music = music or stem.bus == "IntroMuzica"
					air = air or stem.bus == "IntroAmbianta"
			verify(music and (offset < 5.0 or air), "menu stems at %s" % offset)
		verify(score.get_child_count() == count, "bounded player count")
		score.cue()
		verify(score._paper.playing, "paper cue")
		score.set_volume(0.0)
		for stem in score._levels:
			verify(stem.volume_linear < 0.00001, "mute")
	for skip in [-1.0, 0.5, 6.0, 8.0, 11.0, 17.0]:
		score.setup("V9")
		score.set_volume(0.5)
		if skip >= 0.0:
			score.tick(skip)
		score.enter_menu(true)
		score.tick(18.3)
		score.tick(18.5)
		for stem in score._starts:
			if not score._periods.has(stem):
				verify(not stem.playing, "intro cut at %s" % skip)
		for stem in score._periods:
			if score._starts[stem] == 0.0:
				verify(stem.playing, "immediate menu at %s" % skip)
		await process_frame
	score.queue_free()
	await create_timer(0.35).timeout
	print("Score failures ", failures)
	quit(1 if failures else 0)
