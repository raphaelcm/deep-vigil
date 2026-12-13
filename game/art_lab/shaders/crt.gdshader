shader_type canvas_item;
// Phosphor console post-process: scanlines, slight horizontal bleed, vignette, flicker, grain.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float scan_px = 3.0;
uniform float scan_strength = 0.35;
uniform float vignette = 0.55;
uniform float grain = 0.05;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, uv).rgb * 0.6 + texture(screen, uv - vec2(px.x * 2.0, 0)).rgb * 0.25 + texture(screen, uv + vec2(px.x * 2.0, 0)).rgb * 0.15;
	float line = 0.5 + 0.5 * sin(FRAGCOORD.y / scan_px * 3.14159);
	c *= 1.0 - scan_strength * (1.0 - line);
	vec2 d = uv - 0.5;
	c *= 1.0 - vignette * dot(d, d) * 1.6;
	c += (hash(FRAGCOORD.xy + fract(TIME) * 100.0) - 0.5) * grain;
	c *= 0.97 + 0.03 * sin(TIME * 60.0);
	COLOR = vec4(c, 1.0);
}
