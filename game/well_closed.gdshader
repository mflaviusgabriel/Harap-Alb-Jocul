shader_type canvas_item;
uniform int plate = 0;
void fragment() {
	vec3 c = COLOR.rgb;
	float y = dot(c, vec3(0.30, 0.59, 0.11));
	// Suppress the painted opening while retaining the ladder and face.
	float gain = 0.65;
	if (plate == 4) {
		float actor = smoothstep(0.55,0.68,UV.x) * smoothstep(0.15,0.23,UV.y);
		gain = mix(0.075,0.54,actor);
		gain += 0.29 * smoothstep(0.49,0.81,UV.y);
	} else if (plate == 0) {
		gain = 0.45 * smoothstep(0.02,0.45,UV.y);
	} else {
		gain = 0.52 * smoothstep(0.0,0.24,UV.y);
	}
	COLOR.rgb = vec3(0.012,0.035,0.06) + gain * mix(vec3(y),c,0.26) * vec3(0.66,0.88,1.08);
}
