shader_type spatial;
// Yellow/black hazard stripes in world space, so any box gets them without UVs.
uniform vec3 col_a : source_color = vec3(0.85, 0.62, 0.08);
uniform vec3 col_b : source_color = vec3(0.05, 0.05, 0.05);
uniform float dim = 1.0;
uniform float freq = 2.6;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float s = step(0.5, fract((wp.x + wp.z + wp.y) * freq));
	ALBEDO = mix(col_a, col_b, s) * dim;
	ROUGHNESS = 0.85;
}
