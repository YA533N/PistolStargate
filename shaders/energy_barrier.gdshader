shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
// A locked gate as a wall of light: bright edges, scanlines running up, a slow shimmer. Shown while a gate is shut.

uniform vec3 color : source_color = vec3(1.0, 0.12, 0.3);
uniform float intensity = 1.6;
uniform float line_density = 9.0;
uniform float speed = 1.4;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float lines = 0.5 + 0.5 * sin((local_pos.y * line_density - TIME * speed) * 6.2832);
	lines = pow(lines, 6.0);
	float shimmer = 0.75 + 0.25 * sin(TIME * 3.0 + local_pos.x * 4.0 + local_pos.z * 4.0);
	// Brighter towards the box's faces' edges: UV runs 0..1 across each face.
	vec2 e = min(UV, 1.0 - UV);
	float rim = 1.0 - smoothstep(0.0, 0.08, min(e.x, e.y));
	ALBEDO = color * intensity * (0.18 * shimmer + 0.55 * lines + 1.2 * rim);
}
