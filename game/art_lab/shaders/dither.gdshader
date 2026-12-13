shader_type canvas_item;
// Low-resolution 3D shown through a fixed palette with ordered (Bayer 4x4) dithering.
// The texture is the small SubViewport; the TextureRect upscales it with nearest filtering.
uniform sampler2D low_res : filter_nearest;
uniform vec2 src_size = vec2(533.0, 300.0);
uniform float spread = 0.09;
uniform float gamma_lift = 1.0;
const int N = 16;
const vec3 PAL[16] = vec3[16](
	vec3(0.027, 0.031, 0.039),  // void black
	vec3(0.078, 0.094, 0.110),  // deep slate
	vec3(0.149, 0.169, 0.165),  // dark concrete
	vec3(0.290, 0.322, 0.345),  // gunmetal
	vec3(0.490, 0.529, 0.549),  // steel
	vec3(0.231, 0.259, 0.157),  // olive dark
	vec3(0.373, 0.420, 0.220),  // olive
	vec3(0.549, 0.604, 0.333),  // olive light
	vec3(0.847, 0.824, 0.737),  // bone
	vec3(0.478, 0.227, 0.071),  // sodium dark
	vec3(0.878, 0.478, 0.141),  // sodium
	vec3(0.949, 0.761, 0.188),  // warning yellow
	vec3(0.059, 0.290, 0.333),  // cyan dark
	vec3(0.243, 0.902, 0.949),  // cyan
	vec3(0.227, 0.102, 0.361),  // violet dark
	vec3(0.627, 0.298, 0.941)   // violet
);
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	vec2 sp = floor(UV * src_size);
	vec3 c = texture(low_res, (sp + 0.5) / src_size).rgb;
	c = pow(c, vec3(gamma_lift));
	int bi = int(mod(sp.x, 4.0)) + int(mod(sp.y, 4.0)) * 4;
	float t = (BAYER[bi] + 0.5) / 16.0 - 0.5;
	c += t * spread;
	float best = 1e9;
	vec3 outc = PAL[0];
	for (int i = 0; i < N; i++) {
		vec3 d = (c - PAL[i]) * vec3(0.9, 1.2, 0.7);
		float dd = dot(d, d);
		if (dd < best) { best = dd; outc = PAL[i]; }
	}
	COLOR = vec4(outc, 1.0);
}
