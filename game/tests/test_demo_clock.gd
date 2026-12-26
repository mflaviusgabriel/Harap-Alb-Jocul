extends SceneTree


func _init() -> void:
	var exit_code := 0

	var demo_clock = load("res://demo_clock.gd")
	if demo_clock == null:
		print("FAIL: cannot load res://demo_clock.gd")
		exit_code = 1
	elif not check(demo_clock.step_at(0.0, PackedFloat32Array([10.0, 20.0, 30.0])) == 0, "t=0"):
		exit_code = 1
	elif not check(demo_clock.step_at(10.0, PackedFloat32Array([10.0, 20.0, 30.0])) == 1, "frontier at 10"):
		exit_code = 1
	elif not check(demo_clock.step_at(30.0, PackedFloat32Array([10.0, 20.0, 30.0])) == 2, "frontier at 30"):
		exit_code = 1
	elif not check(demo_clock.step_at(59.999, PackedFloat32Array([10.0, 20.0, 30.0])) == 2, "last moment"):
		exit_code = 1
	elif not check(demo_clock.step_at(84.0, PackedFloat32Array([30.0, 24.0, 30.0])) == -1, "t=total 84"):
		exit_code = 1
	elif not check(demo_clock.step_at(84.001, PackedFloat32Array([30.0, 24.0, 30.0])) == -1, "after final"):
		exit_code = 1
	elif not check(demo_clock.step_at(-0.001, PackedFloat32Array([10.0, 20.0, 30.0])) == -1, "before start"):
		exit_code = 1
	elif not check(demo_clock.step_at(5.0, PackedFloat32Array()) == -1, "empty durations"):
		exit_code = 1
	elif not check(demo_clock.step_at(5.0, PackedFloat32Array([10.0, 0.0, 20.0])) == -1, "zero duration"):
		exit_code = 1
	elif not check(demo_clock.step_at(5.0, PackedFloat32Array([10.0, -1.0, 20.0])) == -1, "negative duration"):
		exit_code = 1
	elif not check(demo_clock.step_at(5.0, PackedFloat32Array([10.0, INF, 20.0])) == -1, "infinite duration"):
		exit_code = 1
	elif not check(demo_clock.step_at(5.0, PackedFloat32Array([10.0, NAN, 20.0])) == -1, "NaN duration"):
		exit_code = 1
	elif not check(demo_clock.step_at(NAN, PackedFloat32Array([10.0, 20.0])) == -1, "NaN elapsed"):
		exit_code = 1
	elif not check(demo_clock.step_at(INF, PackedFloat32Array([10.0, 20.0])) == -1, "infinite elapsed"):
		exit_code = 1

	quit(exit_code)


func check(condition: bool, label: String) -> bool:
	if condition:
		print("PASS: ", label)
		return true
	print("FAIL: ", label)
	return false
