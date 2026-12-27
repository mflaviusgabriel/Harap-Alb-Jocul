extends RefCounted

const Battle = preload("res://battle.gd")
const MODES := ["prologue", "scene", "revisit", "between", "fight", "ending",
	"quiz", "quiz-feedback", "results"]
const ESSAY_DEFAULT := {"prompt":"argument", "mode":"simulation", "submitted":[]}


static func integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) \
		and value >= low and value <= high and floorf(float(value)) == value


static func position(run) -> Dictionary:
	var beat_id := ""
	match run.mode:
		"prologue":
			beat_id = run.story.prologue[run.beat_index].id
		"scene", "fight":
			beat_id = run.beat().id
		"ending":
			beat_id = run.story.ending_ids[run.beat_index]
	var choice_id := ""
	if run.choice_index >= 0:
		choice_id = run.beat().choices[run.choice_index].id
	return {"mode":run.mode, "scene":run.scene().id, "beat":beat_id, "choice":choice_id}


static func capture(run) -> Dictionary:
	var state := position(run)
	var resume := {}
	if not run.resume.is_empty():
		var marker = run.get_script().new(run.story)
		marker.mode = run.resume.mode
		marker.scene_index = run.resume.scene
		marker.beat_index = run.resume.beat
		marker.choice_index = run.resume.choice
		resume = position(marker)
		resume.merge({"feedback":run.resume.feedback, "tone":run.resume.tone})
	state.merge({
		"completed":run.completed, "decisions":run.decisions.duplicate(true),
		"answers":run.answers.duplicate(),
		"essay_practice":{"prompt":run.essay_prompt, "mode":run.essay_mode,
			"drafts":run.drafts.duplicate(), "attempts":run.attempts.duplicate(), "recovered":run.recovered},
		"feedback":run.feedback, "tone":run.feedback_tone,
		"resume":resume, "battle":run._battle.to_save() if run._battle else {},
	})
	return state


static func locate(data: Dictionary, story: Dictionary) -> Dictionary:
	var mode: Variant = data.get("mode")
	if mode not in MODES:
		return {}
	var scene: int = story.scenes.find_custom(func(s: Dictionary): return s.id == data.get("scene"))
	if scene < 0:
		return {}
	var beats: Array = story.scenes[scene].beats
	var beat := 0
	match mode:
		"prologue":
			beat = story.prologue.find_custom(func(b: Dictionary): return b.id == data.get("beat"))
		"scene", "fight":
			beat = beats.find_custom(func(b: Dictionary): return b.id == data.get("beat"))
		"ending":
			beat = story.ending_ids.find(data.get("beat"))
		_:
			if data.get("beat") != "":
				return {}
	if beat < 0:
		return {}
	var choice := -1
	if data.get("choice") != "":
		if mode != "scene" or not beats[beat].has("choices"):
			return {}
		choice = beats[beat].choices.find_custom(func(c: Dictionary): return c.id == data.get("choice"))
		if choice < 0:
			return {}
	return {"mode":mode, "scene":scene, "beat":beat, "choice":choice}


static func restored(state: Dictionary, template) -> Variant:
	var story: Dictionary = template.story
	var at := locate(state, story)
	if at.is_empty() or not integer(state.get("completed"), 0, story.scenes.size()):
		return null
	var completed := int(state.completed)
	if at.mode in ["scene", "fight", "ending"] and at.scene != completed:
		return null
	if at.mode in ["fight", "ending"] and story.scenes[at.scene].id != "gradina":
		return null
	if at.mode == "prologue" and (completed != 0 or at.scene != 0):
		return null
	if at.mode == "between" and (completed < 1 or at.scene != completed - 1):
		return null
	var review: bool = at.mode in ["quiz", "quiz-feedback", "results"]
	# The original chapter ended at Poiana. Its quiz and saved drafts remain usable.
	var chapter_review: bool = completed > 0 and story.scenes[completed - 1].id == "poiana-albine"
	if review and (at.scene != completed - 1 or (completed != story.scenes.size() and not chapter_review)):
		return null
	var question_count: int = mini(template.POIANA_QUESTION_COUNT, story.quiz.size()) if chapter_review else story.quiz.size()
	if not state.get("decisions") is Dictionary or not state.get("answers") is Array \
			or not state.get("resume") is Dictionary or not state.get("battle") is Dictionary:
		return null
	# History checkpoints predate the final evaluation and may only hold a Poiana argument.
	var practice: Variant = state.get("essay_practice", ESSAY_DEFAULT)
	if practice is Dictionary and practice.get("submitted") == [] and not review:
		var legacy: Variant = state.get("essay", "")
		if not legacy is String:
			return null
		practice = {"prompt":"argument", "mode":"simulation", "attempts":{}, "recovered":"",
			"drafts":{} if legacy.is_empty() else {"argument":legacy}}
	var prompts: Dictionary = story.get("essay_practice", {"argument":{}})
	if not practice is Dictionary or not practice.get("prompt") is String \
			or not prompts.has(practice.prompt) or practice.get("mode") not in ["simulation", "free"] \
			or not practice.get("drafts") is Dictionary or not practice.get("attempts") is Dictionary \
			or not practice.get("recovered") is String:
		return null
	for key in practice.drafts:
		if not prompts.has(key) or not practice.drafts[key] is String:
			return null
	for key in practice.attempts:
		var attempt: Variant = practice.attempts[key]
		if not prompts.has(key) or (attempt != null and (not attempt is String or attempt.strip_edges().is_empty())):
			return null
	if not valid_feedback(state) or state.answers.size() > question_count:
		return null
	for i in state.answers.size():
		if not integer(state.answers[i], 0, story.quiz[i].options.size() - 1):
			return null
	if (at.mode == "quiz" and state.answers.size() == question_count) \
			or (at.mode == "quiz-feedback" and state.answers.is_empty()) \
			or (at.mode == "results" and state.answers.size() != question_count):
		return null
	var model = template.get_script().new(story)
	model.mode = at.mode
	model.scene_index = at.scene
	model.beat_index = at.beat
	model.choice_index = at.choice
	model.completed = completed
	model.answers = state.answers.map(func(n): return int(n))
	model.drafts = practice.drafts.duplicate()
	model.attempts = practice.attempts.duplicate()
	model.recovered = practice.recovered
	model.essay_prompt = practice.prompt
	model.essay_mode = practice.mode
	model.feedback = state.feedback
	model.feedback_tone = state.tone
	for i in completed:
		model.notes.append_array(story.scenes[i].get("notes", []))
	var recognized := 0
	for s in story.scenes.size():
		if s > completed:
			break
		var scene: Dictionary = story.scenes[s]
		for b in scene.beats.size():
			var beat: Dictionary = scene.beats[b]
			if not state.decisions.has(beat.id):
				continue
			var chosen: Variant = state.decisions[beat.id]
			var choices: Array = beat.get("choices", [])
			var index := choices.find_custom(func(c: Dictionary): return c.id == chosen)
			if index < 0 or (at.mode == "scene" and s == at.scene
					and (b > at.beat or (b == at.beat and index != at.choice))):
				return null
			recognized += 1
			var key := "%s/%d" % [scene.id,b]
			var option: Dictionary = choices[index]
			if not option.get("observation","").is_empty():
				model.observations[key] = option.observation
				if option.has("source"):
					model.observation_sources[key] = option.source
	if recognized != state.decisions.size():
		return null
	if at.choice >= 0 and state.decisions.get(state.beat) != state.choice:
		return null
	model.decisions = state.decisions.duplicate(true)
	if at.mode == "revisit":
		var previous := locate(state.resume, story)
		if previous.is_empty() or previous.mode == "revisit" or at.scene >= completed \
				or not valid_feedback(state.resume):
			return null
		var origin := state.duplicate(true)
		origin.merge(state.resume, true)
		origin.resume = {}
		var original = restored(origin, template)
		if original == null:
			return null
		model._battle = original._battle
		model.resume = previous
		model.resume.merge({"feedback":state.resume.feedback, "tone":state.resume.tone})
	elif not state.resume.is_empty():
		return null
	if at.mode == "fight":
		model._battle = Battle.new()
		if not model._battle.from_save(state.battle):
			return null
	elif at.mode != "revisit" and not state.battle.is_empty():
		return null
	return model


static func valid_feedback(data: Dictionary) -> bool:
	return data.get("feedback") is String and data.feedback.length() <= 4000 \
		and data.get("tone") in ["","good","retry"]

