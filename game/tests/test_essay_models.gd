extends SceneTree


func _initialize() -> void:
	var chapter: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/chapter-one.json"))
	var word := RegEx.create_from_string(r"\p{L}+(?:[-’']\p{L}+)*")
	var failures := 0
	for key in ["basm", "personaj", "relatie"]:
		var model: String = chapter.essay_practice[key].model
		var body := model.get_slice("\n\nCum să dezvolți modelul", 0)
		var count := word.search_all(body).size()
		print(key, " words: ", count)
		if count < 400:
			failures += 1
	print("Essay models failures = ", failures)
	quit(failures)
