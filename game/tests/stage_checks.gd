extends RefCounted

static func layout_errors(
	frame: Rect2,
	background: Rect2,
	dialogue: Rect2,
	choices: Rect2 = Rect2()
) -> PackedStringArray:
	var errors := PackedStringArray()

	if frame.size.x <= 0.0 or frame.size.y <= 0.0:
		errors.append("Viewport frame must have positive width and height.")
		return errors

	var frame_end := frame.position + frame.size
	var background_end := background.position + background.size
	var dialogue_end := dialogue.position + dialogue.size
	var tolerance := 2.0
	var choices_have_area := choices.size.x > 0.0 and choices.size.y > 0.0

	if (
		background.position.x > frame.position.x + tolerance
		or background.position.y > frame.position.y + tolerance
		or background_end.x < frame_end.x - tolerance
		or background_end.y < frame_end.y - tolerance
	):
		errors.append("Background does not cover the viewport within 2 px.")

	if (
		dialogue.position.x < frame.position.x
		or dialogue.position.y < frame.position.y
		or dialogue_end.x > frame_end.x
		or dialogue_end.y > frame_end.y
	):
		errors.append("Dialogue must fit entirely inside the viewport.")

	if dialogue.position.y < frame.position.y + frame.size.y / 2.0:
		errors.append("Dialogue must start in the lower half of the viewport.")

	if dialogue.size.x < frame.size.x / 2.0:
		errors.append("Dialogue must be at least half the viewport width.")

	if frame_end.y - dialogue_end.y > frame.size.y * 0.06:
		errors.append("Dialogue bottom must be within the last 6% of the viewport.")

	if choices_have_area:
		var choices_end := choices.position + choices.size
		if (
			choices.position.x < frame.position.x
			or choices.position.y < frame.position.y
			or choices_end.x > frame_end.x
			or choices_end.y > frame_end.y
		):
			errors.append("Choices must fit entirely inside the viewport.")

		if choices_end.y > dialogue.position.y:
			errors.append("Choices must be positioned entirely above the dialogue.")

	return errors
