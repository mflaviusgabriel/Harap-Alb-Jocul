extends RefCounted

const Battle = preload("res://battle.gd")
const POIANA_QUESTION_COUNT := 6

var story: Dictionary
var mode := "intro"
var scene_index := 0
var beat_index := 0
var completed := 0
var choice_index := -1
var decisions: Dictionary = {}
var notes: Array = []
var observations: Dictionary = {}
var observation_sources: Dictionary = {}
var answers: Array = []
var feedback := ""
var feedback_tone := ""
var essay_prompt := "argument"
var essay_mode := "simulation"
var drafts := {}
var attempts := {}
var recovered := ""
var essay: String:
	get:
		return drafts.get(essay_prompt, "")
	set(value):
		drafts[essay_prompt] = value
var resume: Dictionary = {}
var _battle: Battle


func _init(content: Dictionary) -> void:
	story = content


func scene() -> Dictionary:
	return story.scenes[scene_index]


func beat() -> Dictionary:
	return scene().beats[beat_index]


func boss_view() -> Dictionary:
	return _battle.view() if mode == "fight" and _battle != null else {}


func question() -> Dictionary:
	return story.quiz[answers.size() - (1 if mode == "quiz-feedback" else 0)]


func at_poiana_checkpoint() -> bool:
	return completed > 0 and story.scenes[completed - 1].id == "poiana-albine"


func quiz_limit() -> int:
	return mini(POIANA_QUESTION_COUNT, story.quiz.size()) if at_poiana_checkpoint() else story.quiz.size()


func map_enabled(index: int) -> bool:
	return index >= 0 and index < story.scenes.size() and index <= completed and mode not in ["intro", "prologue"]


func start() -> bool:
	if mode != "intro":
		return false
	mode = "prologue"
	return true


func visit(index: int) -> bool:
	if not map_enabled(index):
		return false
	if index < completed:
		if resume.is_empty():
			resume = {
				"mode": mode, "scene": scene_index, "beat": beat_index,
				"choice": choice_index, "feedback": feedback, "tone": feedback_tone
			}
		mode = "revisit"
		scene_index = index
		beat_index = 0
		clear_feedback()
		return true
	if not resume.is_empty() and resume.mode != "between":
		return return_to_progress()
	if mode not in ["between", "revisit"] and not (mode == "results" and at_poiana_checkpoint()):
		return false
	resume.clear()
	mode = "scene"
	scene_index = index
	beat_index = 0
	clear_feedback()
	return true


func return_to_progress() -> bool:
	if mode != "revisit" or resume.is_empty():
		return false
	mode = resume.mode
	scene_index = resume.scene
	beat_index = resume.beat
	choice_index = resume.choice
	feedback = resume.feedback
	feedback_tone = resume.tone
	resume.clear()
	return true


func choose(index: int) -> bool:
	if mode != "scene" or choice_index >= 0 or not beat().has("choices"):
		return false
	var choices: Array = beat().choices
	if index < 0 or index >= choices.size():
		return false
	choice_index = index
	decisions[beat().id] = choices[index].id
	feedback = choices[index].feedback
	feedback_tone = "good"
	var observation: String = choices[index].get("observation", "")
	if not observation.is_empty():
		var key := "%s/%d" % [scene().id, beat_index]
		observations[key] = observation
		if choices[index].has("source"):
			observation_sources[key] = choices[index].source
	return true


func next() -> bool:
	match mode:
		"prologue":
			beat_index += 1
			if beat_index == story.prologue.size():
				mode = "scene"
				beat_index = 0
		"scene":
			if beat().has("choices") and choice_index < 0:
				return false
			clear_feedback()
			if beat_index + 1 < scene().beats.size():
				beat_index += 1
			elif scene().id == "gradina":
				mode = "fight"
				_battle = Battle.new()
			else:
				finish_scene()
		"ending":
			if beat_index + 1 < story.ending.size():
				beat_index += 1
			else:
				finish_scene()
		_:
			return false
	return true


func fight(index: int) -> bool:
	if mode != "fight" or _battle == null:
		return false
	var outcome := _battle.play(index)
	if outcome.is_empty():
		return false
	feedback = outcome.feedback
	feedback_tone = outcome.tone
	if outcome.escaped:
		clear_feedback()
		mode = "ending"
		beat_index = 0
		_battle = null
	return true


func start_quiz() -> bool:
	if mode != "between" or (completed != story.scenes.size() and not at_poiana_checkpoint()):
		return false
	mode = "results" if answers.size() == quiz_limit() else "quiz"
	return true


func answer(index: int) -> bool:
	if mode != "quiz" or index < 0 or index >= question().options.size():
		return false
	var current := question()
	answers.append(index)
	mode = "quiz-feedback"
	feedback = current.explanation
	feedback_tone = "good" if index == int(current.answer) else "retry"
	return true


func quiz_next() -> bool:
	if mode != "quiz-feedback":
		return false
	clear_feedback()
	mode = "results" if answers.size() == quiz_limit() else "quiz"
	return true


func score() -> int:
	var total := 0
	for index in answers.size():
		if answers[index] == int(story.quiz[index].answer):
			total += 1
	return total


func clear_feedback() -> void:
	feedback = ""
	feedback_tone = ""
	choice_index = -1


func finish_scene() -> void:
	notes.append_array(scene().get("notes", []))
	completed += 1
	mode = "between"
	clear_feedback()
