// The red timer bar under the style meter's rank (the team's art, cut from the rank PNGs). See StyleMeter.
// It is the time left before dropping a rank: it drains from the right, and style refills it.
//   fill: how much is left (0 to 1).
//   ghost: what was there a moment ago; the lost part stays pale and then catches up (like the health bar).
//   flash: whitens the bar (style gained).
//   danger: the bar is almost empty, so it blinks.
// The empty part shows as a dark slot. A bright edge marks where the bar ends, and a glint runs along it.
shader_type canvas_item;

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float ghost : hint_range(0.0, 1.0) = 1.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ghost_color : source_color = vec4(1.0, 0.86, 0.8, 1.0);
uniform vec4 empty_color : source_color = vec4(0.16, 0.05, 0.07, 0.75);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	// Snap to the art's pixels so the cut stays crisp.
	vec2 uv = (floor(UV / px) + 0.5) * px;
	vec4 tex = texture(TEXTURE, uv);
	vec4 col = tex;
	if (uv.x > max(fill, ghost)) {
		col = vec4(empty_color.rgb, empty_color.a * tex.a);
	} else if (uv.x > fill) {
		col = vec4(ghost_color.rgb, tex.a);
	} else {
		// Glint running along the bar, and a bright leading edge.
		float glint = 1.0 - smoothstep(0.0, 0.03, abs(uv.x - fract(TIME * 0.7) * fill));
		col.rgb = mix(col.rgb, vec3(1.0, 0.75, 0.7), glint * 0.2);
		if (fill - uv.x < px.x * 3.0) {
			col.rgb = mix(col.rgb, vec3(1.0, 0.95, 0.9), 0.75);
		}
		float blink = step(0.5, fract(TIME * 7.0));
		col.rgb = mix(col.rgb, vec3(1.0, 0.92, 0.9), danger * blink * 0.7);
		col.rgb = mix(col.rgb, vec3(1.0), flash);
	}
	COLOR = col * tint;
}
