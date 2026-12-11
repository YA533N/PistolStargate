shader_type spatial;
// The glowing surface inside a portal arch: an arch-shaped swirl that adds light, so the portal's
// OmniLight has something visible making it. Seen from both sides.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color_centre : source_color = vec3(0.78, 0.5, 1.0);
uniform vec3 color_edge : source_color = vec3(0.3, 0.55, 1.0);
// Height of the quad divided by its width; the top is a half circle as wide as the quad.
uniform float aspect = 1.7;
uniform float speed = 0.4;
instance uniform float intensity = 1.6;

void fragment() {
	// q: x from -0.5 to 0.5 across, y from 0 at the bottom to aspect at the top (both in quad widths).
	vec2 q = vec2(UV.x - 0.5, (1.0 - UV.y) * aspect);
	float spring = aspect - 0.5;
	float inside = q.y < spring ? 0.5 - abs(q.x) : 0.5 - length(q - vec2(0.0, spring));
	float mask = smoothstep(0.0, 0.06, inside);
	vec2 c = q - vec2(0.0, spring * 0.65);
	float swirl = 0.5 + 0.5 * sin(atan(c.y, c.x) * 3.0 + length(c) * 9.0 - TIME * speed * 6.0);
	float glow = mix(0.35, 1.0, swirl);
	vec3 colour = mix(color_edge, color_centre, smoothstep(0.0, 0.3, inside));
	ALBEDO = colour * glow * intensity * mask;
	ALPHA = mask;
}
