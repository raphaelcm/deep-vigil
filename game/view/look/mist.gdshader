shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Low ground mist: a lit, drifting translucent sheet, drawn only over tiles the squad can see
// now (fog_tex.r), so the void stays void and remembered ground stays still.
uniform vec3 tint : source_color = vec3(0.32, 0.36, 0.4);
uniform float strength = 0.3;
uniform float scale = 0.35;
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(30.0, 30.0);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz * scale + vec2(TIME * 0.03, TIME * 0.017);
	float n = noise(p) * 0.6 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1) * 0.1;
	float seen_now = texture(fog_tex, wp.xz / map_size).r;
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	ALPHA = smoothstep(0.3, 0.85, n) * strength * seen_now;
}
