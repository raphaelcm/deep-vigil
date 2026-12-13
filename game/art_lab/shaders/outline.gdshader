shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Inverted-hull outline: pushes vertices out from the mesh centre and draws back faces.
// Works for the lab's convex, centred primitives (boxes, balls, limbs).
uniform vec4 color : source_color = vec4(0.4, 1.0, 0.45, 1.0);
uniform float width = 0.025;
uniform float energy = 2.0;
void vertex() {
	vec3 dir = length(VERTEX) > 0.0001 ? normalize(VERTEX) : NORMAL;
	VERTEX += dir * width / max(length((MODEL_MATRIX * vec4(dir, 0.0)).xyz), 0.0001);
}
void fragment() {
	ALBEDO = color.rgb * energy;
}
