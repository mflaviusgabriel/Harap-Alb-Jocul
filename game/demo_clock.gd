extends RefCounted

static func step_at(elapsed: float, durations: PackedFloat32Array) -> int:
	if elapsed < 0.0 or not is_finite(elapsed) or durations.is_empty():
		return -1

	var start := 0.0
	var total := 0.0
	for duration in durations:
		if duration <= 0.0 or not is_finite(duration):
			return -1
		total += duration
		if not is_finite(total):
			return -1

	if elapsed >= total:
		return -1

	for i in durations.size():
		var end := start + durations[i]
		if elapsed < end:
			return i
		start = end

	return -1
