extends RefCounted


static func reach(run: Variant, stop: String) -> bool:
	if stop not in ["prolog", "fantana", "urs", "cerb", "ospat"] or not run.start():
		return false
	if stop == "prolog":
		return true

	for _step in range(100):
		var mode: String = run.mode
		match mode:
			"prologue":
				if not run.next():
					return false
			"scene":
				if stop == run.scene().id:
					return true
				var waiting: bool = run.beat().has("choices") and run.choice_index == -1
				var progressed: bool = run.choose(0) if waiting else run.next()
				if not progressed:
					return false
			"between":
				if not run.visit(run.completed):
					return false
			"fight":
				if stop == "urs":
					return true
				if not fight(run, ["observe", "gather", "guard", "throw_hide", "escape"]):
					return false
			"ending":
				if not run.next():
					return false
			_:
				return false
	return false


static func fight(run: Variant, commands: Array) -> bool:
	for command in commands:
		var options: Array = run.boss_view().get("actions", [])
		var index := options.find_custom(func(option: Dictionary): return option.id == command)
		if index < 0 or not run.fight(index):
			return false
	return true
