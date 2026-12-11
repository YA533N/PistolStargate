// The box behind the style meter (see StyleMeter), in the spirit of ULTRAKILL's: a dark see-through panel with
// two cut corners, faint diagonal stripes drifting across it, scanlines, and a border plus inner glow in the
// current rank's colour.
//   pulse: brightens the border and glow for a moment (style gained, rank up).
//   hurt: floods the box red for a moment (player hit, rank lost).
//   heat: 0 at the lowest rank, 1 at the top: faster stripes and a stronger glow.
shader_type canvas_item;

uniform vec2 rect_size = vec2(460.0, 300.0);
uniform vec4 accent : source_color = vec4(0.37, 0.8, 0.9, 1.0);
uniform vec4 background : source_color = vec4(0.03, 0.025, 0.06, 0.82);
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float heat : hint_range(0.0, 1.0) = 0.0;
// Size of the cut corners (top left and bottom right) and the border, in pixels.
uniform float corner = 22.0;
uniform float border = 3.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = UV * rect_size;
	vec2 q = rect_size - p;
	// Cut corners.
	if (p.x + p.y < corner || q.x + q.y < corner) {
		discard;
	}
	// Distance to the nearest edge, counting the cut corners as edges.
	float edge = min(min(p.x, p.y), min(q.x, q.y));
	edge = min(edge, (p.x + p.y - corner) * 0.7071);
	edge = min(edge, (q.x + q.y - corner) * 0.7071);

	vec4 col = background;
	// Slightly lighter at the top.
	col.rgb += vec3(0.04, 0.03, 0.06) * (1.0 - UV.y);
	// Diagonal stripes drifting right.
	float stripes = step(0.82, fract((p.x - p.y * 0.6 - TIME * mix(30.0, 90.0, heat)) / 28.0));
	col.rgb += accent.rgb * stripes * mix(0.035, 0.07, heat);
	// Scanlines.
	col.rgb *= 0.9 + 0.1 * step(1.0, mod(p.y, 3.0));

	// Inner glow and border in the rank colour.
	float glow = exp(-edge / mix(10.0, 18.0, heat)) * (mix(0.25, 0.5, heat) + pulse * 0.8);
	col.rgb += accent.rgb * glow;
	col.a = max(col.a, glow);
	if (edge < border) {
		col = vec4(mix(accent.rgb, vec3(1.0), pulse * 0.7), 1.0);
	}

	col.rgb = mix(col.rgb, vec3(0.9, 0.08, 0.08), hurt * 0.55);
	col.a = mix(col.a, 0.95, hurt * 0.4);
	COLOR = col * tint;
}
