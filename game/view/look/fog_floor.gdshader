shader_type spatial;
// Floor tiles with the fog of war baked into the material, one instance per tile.
// INSTANCE_CUSTOM.rgb: the tile's colour (sRGB). INSTANCE_CUSTOM.a: 0 unexplored (not drawn: the
// void), 0.5 remembered, 1 visible.
// Visible tiles are lit by the scene lights. Remembered tiles ignore every light: a flat, cold,
// desaturated memory of the floor, so a lamp can never make old information look current.
uniform float memory_level = 0.13;
uniform vec3 memory_tint : source_color = vec3(0.62, 0.70, 0.82);
varying flat float fog;
varying vec3 base;
void vertex() {
	fog = INSTANCE_CUSTOM.a;
	base = INSTANCE_CUSTOM.rgb;
}
void fragment() {
	if (fog < 0.25) {
		discard;
	}
	vec3 c = pow(base, vec3(2.2));  // instance colours are given in sRGB
	if (fog < 0.75) {
		float g = dot(c, vec3(0.299, 0.587, 0.114));
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = mix(vec3(g), c, 0.25) * memory_tint * memory_level;
	} else {
		ALBEDO = c;
		ROUGHNESS = 0.85;
	}
}
