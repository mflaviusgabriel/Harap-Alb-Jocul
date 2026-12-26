extends RefCounted

# Each timing entry is a zero-based [frame_count, contact_frame] pair.
const TIMINGS := {
	"guard": [5, 2],
	"throw_hide": [5, 2],
	"escape": [5, 2],
	"gather": [6, 3],
	"observe": [4, 1],
	"retry": [4, 1],
	"fallback": [4, 1],
}


static func contact_frame(command: String) -> int:
	return TIMINGS.get(command, TIMINGS["fallback"])[1]


static func frames_for(command: String) -> int:
	return TIMINGS.get(command, TIMINGS["fallback"])[0]
