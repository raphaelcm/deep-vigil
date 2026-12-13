shader_type spatial;
// Yellow/black hazard stripes in world space, so any box gets them without UVs.
// The stripes mark half cover. Remembered: the same stripes, dim and unlit (see fog_floor).
uniform vec3 col_a : source_color = vec3(0.85, 0.62, 0.08);
uniform vec3 col_b : source_color = vec3(0.05, 0.05, 0.05);
uniform bool remembered = false;
uniform float memory_level = 0.12;
uniform float freq = 2.6;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float s = step(0.5, fract((wp.x + wp.z + wp.y) * freq));
	vec3 c = mix(col_a, col_b, s);
	if (remembered) {
		float g = dot(c, vec3(0.299, 0.587, 0.114));
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		EMISSION = mix(vec3(g), c, 0.35) * memory_level;
	} else {
		ALBEDO = c;
	}
	ROUGHNESS = 0.85;
}
