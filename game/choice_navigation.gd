extends RefCounted


static func wire(options: Array[Button], horizontal := false) -> void:
	var navigable: Array[Button] = []

	for button in options:
		if not is_instance_valid(button) or not button.is_inside_tree():
			continue
		if button.disabled or not button.is_visible_in_tree():
			continue
		if not navigable.is_empty() and button.get_tree() != navigable[0].get_tree():
			continue
		navigable.append(button)

	var count := navigable.size()
	if count < 2:
		return

	for index in count:
		var button := navigable[index]
		var top := navigable[(index - 1 + count) % count]
		var bottom := navigable[(index + 1) % count]
		button.focus_neighbor_top = button.get_path_to(top)
		button.focus_neighbor_bottom = button.get_path_to(bottom)
		if horizontal:
			button.focus_neighbor_left = button.get_path_to(top)
			button.focus_neighbor_right = button.get_path_to(bottom)
