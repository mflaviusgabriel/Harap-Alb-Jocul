extends SceneTree

const Rules = preload("res://game_state.gd")
const Snapshot = preload("res://player/snapshot.gd")
const Audio = preload("res://audio.gd")
const ANSWERS := [1, 0, 2, 0, 1, 0, 1, 2, 0, 1, 2, 0]

var failures := 0
var snapshots := 0
var options := 0
var fight_states := 0
var quiz_paths := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func restored(run: Rules) -> Rules:
	var saved := Snapshot.capture(run)
	var copy: Rules = Snapshot.restored(JSON.parse_string(JSON.stringify(saved)), run)
	snapshots += 1
	check(copy != null and Snapshot.capture(copy) == saved,
		"Restore exact state at %s/%s/%s" % [saved.scene, saved.mode, saved.beat])
	return copy


func visit_fight(start: Rules) -> Rules:
	var pending: Array[Rules] = [start]
	var visited := {}
	var winner: Rules
	while not pending.is_empty():
		var run: Rules = pending.pop_front()
		if run.mode == "ending":
			winner = run
			restored(run)
			continue
		var key := str(run._battle.to_save())
		if visited.has(key):
			continue
		visited[key] = true
		for i in run.boss_view().actions.size():
			var path := restored(run)
			if path and path.fight(i):
				pending.append(path)
	fight_states = visited.size()
	check(winner != null, "The bear encounter has a successful route")
	return winner


func evaluate(start: Rules) -> void:
	var count := start.quiz_limit()
	var remaining: Array[Rules] = [restored(start)]
	var first := start.answers.size()
	for index in range(first, count):
		var scored := {}
		for run in remaining:
			for answer in 3:
				var path := restored(run)
				if not path:
					continue
				var total := path.score() + int(answer == ANSWERS[index])
				check(path.answer(answer) and not path.answer(answer), "Exactly one answer per question")
				check(path.score() == total and path.feedback_tone == ("good" if answer == ANSWERS[index] else "retry"),
					"Score and feedback match the independently checked key")
				quiz_paths += 1
				restored(path)
				if path.quiz_next():
					scored[total] = path
		remaining.assign(scored.values())
	check(remaining.size() == count - first + 1, "Every attainable score has a result")
	for run in remaining:
		run.essay = "  O dovadă.\nO explicație.  "
		check(run.mode == "results", "No skipped or repeated question")
		restored(run)


func art(key: String) -> bool:
	return ResourceLoader.exists("res://assets/%s.webp" % key, "Texture2D")


func _initialize() -> void:
	var chapter: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/chapter-one.json"))
	check(chapter.scenes.size() == 26 and chapter.quiz.size() == 12, "Story and assessment length")
	var run := Rules.new(chapter)
	run.start()
	for beat in chapter.prologue:
		check(art(beat.art), "Prologue painting " + beat.id)
		restored(run)
		run.next()
	for scene in chapter.scenes:
		check(run.scene().id == scene.id and art(scene.art), "Order and painting at " + scene.id)
		for beat in scene.beats:
			check(art(beat.get("art", scene.art)), "Painting at " + beat.id)
			check(Audio.CONTEXTS.has(beat.get("soundscape", scene.get("soundscape", "road"))),
				"Soundscape at " + beat.id)
			check(not beat.has("cue") or Audio.EFFECTS.has(beat.cue), "Cue at " + beat.id)
			restored(run)
			if beat.has("choices"):
				check(not run.next(), "A choice cannot be skipped at " + beat.id)
				for i in beat.choices.size():
					var branch := restored(run)
					if not branch:
						continue
					var option: Dictionary = beat.choices[i]
					check(branch.choose(i) and not branch.choose(i) and branch.feedback == option.feedback
						and branch.decisions.get(beat.id) == option.id, "Choice feedback at " + option.id)
					if option.has("observation"):
						check(branch.observations.values().has(option.observation), "Journal at " + option.id)
					restored(branch)
					options += 1
					check(branch.next(), "Choice converges at " + option.id)
					restored(branch)
				run.choose(0)
			run.next()
		if run.mode == "fight":
			run = visit_fight(run)
			if run == null:
				quit(1)
				return
			while run.mode == "ending":
				run.next()
		var checkpoint := restored(run)
		if checkpoint and checkpoint.visit(0):
			var reread := restored(checkpoint)
			check(reread != null and reread.return_to_progress()
				and Snapshot.capture(reread) == Snapshot.capture(run), "Map returns to exact progress")
		if run.at_poiana_checkpoint():
			var review := restored(run)
			if review and review.start_quiz():
				evaluate(review)
		if run.completed < chapter.scenes.size():
			check(run.visit(run.completed), "Next episode is unlocked")
	check(run.start_quiz(), "Wedding unlocks final review")
	evaluate(run)
	print("Route failures %d, choices %d, bear states %d, quiz transitions %d, snapshots %d"
		% [failures, options, fight_states, quiz_paths, snapshots])
	quit(1 if failures else 0)
