extends SceneTree


func _run_validation(scenes: Array) -> PackedStringArray:
	var contract = load("res://scene_contract.gd")
	return contract.validate(scenes)


func _init() -> void:
	var failures: PackedStringArray = PackedStringArray()

	# Complete scene: all supported beat types and an optional string cue.
	var good_scenes: Array = [
		{
			"id": "good_scene",
			"beats": [
				{"speaker": "Harap-Alb", "expression": "resolute"},
				{"listener": "span", "listener_expression": "press"},
				{"choices": [{"label": "Uită-te la capac", "observation": "Spânul stă la ieșire."}], "cue": "wood"},
			],
		},
	]
	if not _run_validation(good_scenes).is_empty():
		failures.append("Good scene was rejected")

	# Missing required values for the new contract fields.
	var incomplete_scenes: Array = [
		{
			"id": "incomplete_scene",
			"beats": [
				{"expression": "uneasy"},
				{"listener_expression": "press"},
				{"choices": [{"label": "Uită-te la capac", "observation": "   "}]},
				{"cue": ["wood"]},
			],
		},
	]
	var incomplete_errors: PackedStringArray = _run_validation(incomplete_scenes)
	if incomplete_errors.size() != 4:
		failures.append("Expected one error for each invalid field")

	# A scene written in the old format remains valid when it uses no new fields.
	var old_scenes: Array = [
		{
			"id": "old_scene",
			"beats": [
				{"type": "dialogue", "speaker": "Ada", "text": "Bine ai venit."},
			],
		},
	]
	if not _run_validation(old_scenes).is_empty():
		failures.append("Old scene was rejected")

	# Top-level shape must include both the scene id and beats array.
	var malformed_scenes: Array = [
		{"id": "", "beats": []},
		{"beats": []},
		{"id": "missing_beats"},
	]
	if _run_validation(malformed_scenes).size() != 3:
		failures.append("Malformed scene data was accepted")

	var chapter: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/chapter-one.json"))
	var wedding: Dictionary = chapter.scenes.back().beats.back()
	if not chapter.prologue[0].get("original", "").contains("PDF p. 3") \
			or not wedding.get("original", "").contains("PDF p. 58") \
			or chapter.get("narrator_note", {}).get("passages", []).size() < 5:
		failures.append("Incipitul și finalul au atribuire și perechi pentru comparație")
	var feast: Dictionary = chapter.scenes.filter(func(scene: Dictionary): return scene.id == "ospat-ros")[0]
	if feast.art == "ospat-ros" or feast.beats[1].get("art", feast.art) == "ospat-ros" \
			or feast.beats[2].get("art", "") != "ospat-ros":
		failures.append("Planșa consumului apare odată cu ospățul, după vorba lui Flămânzilă")

	if failures.is_empty():
		print("test_scene_contract: PASS")
		quit(0)
	else:
		for failure in failures:
			printerr("test_scene_contract: FAIL - ", failure)
		quit(1)
