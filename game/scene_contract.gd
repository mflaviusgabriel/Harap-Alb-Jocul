extends RefCounted


static func validate(scenes: Array) -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()

	for scene_index in scenes.size():
		var scene: Variant = scenes[scene_index]
		if not scene is Dictionary or not _has_nonempty_text(scene, "id") or not scene.get("beats") is Array:
			errors.append("Scene %d: id and beats are required" % scene_index)
			continue
		var scene_id: String = scene.id
		var beats: Array = scene.beats

		for beat_index in beats.size():
			var beat: Variant = beats[beat_index]
			if not beat is Dictionary:
				errors.append("Scene %s, beat %d: expected a dictionary" % [scene_id, beat_index])
				continue

			if beat.has("expression"):
				if not _has_nonempty_text(beat, "speaker"):
					errors.append(
						"Scene %s, beat %d: expression requires a speaker"
						% [str(scene_id), beat_index]
					)

			if beat.has("listener_expression"):
				if not _has_nonempty_text(beat, "listener"):
					errors.append(
						"Scene %s, beat %d: listener_expression requires a listener"
						% [str(scene_id), beat_index]
					)

			if beat.has("choices"):
				var choices: Variant = beat.get("choices")
				if choices is Array:
					for choice_index in choices.size():
						var choice: Variant = choices[choice_index]
						if choice is Dictionary and choice.has("observation"):
							if not _has_nonempty_text(choice, "observation"):
								errors.append(
									"Scene %s, beat %d, choice %d: observation requires non-empty text"
									% [str(scene_id), beat_index, choice_index]
								)

			if beat.has("cue") and not beat.cue is String:
				errors.append("Scene %s, beat %d: cue must be a String" % [scene_id, beat_index])

	return errors


static func _has_nonempty_text(dictionary: Dictionary, key: String) -> bool:
	if not dictionary.has(key):
		return false
	var value: Variant = dictionary.get(key)
	return value is String and not value.strip_edges().is_empty()


