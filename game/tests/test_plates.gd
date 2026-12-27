extends SceneTree

# The cropped atlas tiles force even the default window to enlarge the linework.
func _initialize() -> void:
	var failures := 0
	for plate in ["codru", "gerila", "poiana-albine", "fetele", "naframa"]:
		var art := load("res://assets/%s.webp" % plate) as Texture2D
		if not art or art.get_width() < 1152 or art.get_height() < 720:
			printerr("Undersized at 1152×720: ", plate)
			failures += 1
	print("Plate resolution failures: ", failures)
	quit(1 if failures else 0)
