// The rank title of the style meter (the team's Aseprite art, e.g. "Demise", "SStargate"). See StyleMeter.
//   glow: soft halo around the letters in glow_color, pulsing. Higher ranks glow harder.
//   shine: a bright diagonal stripe that sweeps across the letters every few seconds.
//   flash: whitens the letters (rank up).
//   glitch: RGB split and torn horizontal slices (rank up, rank down, top rank flicker).
//   rainbow: cycles the glow and shine through every hue (top rank only). The letters keep the art's colours.
// The texture has empty padding around the letters so the halo has room to draw.
shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(1.0, 0.3, 0.3, 1.0);
uniform float glow : hint_range(0.0, 2.0) = 0.6;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform float rainbow : hint_range(0.0, 1.0) = 0.0;
// Seconds between shine sweeps; the sweep itself takes shine_time.
uniform float shine_every = 3.0;
uniform float shine_time = 0.45;

// The node's modulate (fades), kept because fragment() overwrites COLOR.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

// 1 inside the texture, 0 outside (the halo must not wrap around from the other edge).
float inside(vec2 uv) {
	return step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = UV;

	// Torn slices: some rows jump sideways for a frame.
	if (glitch > 0.0) {
		float row = floor(UV.y * 14.0);
		float tick = floor(TIME * 24.0);
		float r = hash(row * 13.0 + tick);
		if (r > 1.0 - glitch * 0.6) {
			uv.x += (hash(row + tick * 7.0) - 0.5) * glitch * 0.12;
		}
	}
	// Snap to the art's pixels so the letters stay crisp pixel art.
	vec2 snapped = (floor(uv / px) + 0.5) * px;
	float split = glitch * 3.0 * px.x;
	vec4 tex = texture(TEXTURE, snapped);
	if (split > 0.0) {
		vec4 red = texture(TEXTURE, snapped + vec2(split, 0.0));
		vec4 blue = texture(TEXTURE, snapped - vec2(split, 0.0));
		tex = vec4(red.r, tex.g, blue.b, max(tex.a, max(red.a, blue.a)));
	}

	vec3 halo = mix(glow_color.rgb, hue(TIME * 0.35 + UV.x * 0.8), rainbow);

	if (tex.a < 0.5) {
		// Halo: how much letter is nearby, sampled on three rings.
		float near = 0.0;
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * 0.5236;
			vec2 dir = vec2(cos(angle), sin(angle)) * px;
			near = max(near, inside(snapped + dir * 2.5) * texture(TEXTURE, snapped + dir * 2.5).a * 1.0);
			near = max(near, inside(snapped + dir * 5.5) * texture(TEXTURE, snapped + dir * 5.5).a * 0.55);
			near = max(near, inside(snapped + dir * 9.0) * texture(TEXTURE, snapped + dir * 9.0).a * 0.25);
		}
		float pulse = 0.75 + 0.25 * sin(TIME * 5.0);
		COLOR = vec4(halo, near * glow * pulse * 0.8);
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash * 0.6);
	} else {
		vec3 col = tex.rgb;
		// Shine stripe, slanted like the letters' italics.
		float t = mod(TIME, shine_every) / shine_time;
		float stripe = UV.x + (1.0 - UV.y) * 0.35 - mix(-0.4, 1.4, t);
		float band = (t < 1.0) ? 1.0 - smoothstep(0.0, 0.07, abs(stripe)) : 0.0;
		col = mix(col, mix(vec3(1.0), halo, rainbow * 0.6), band * 0.85);
		col = mix(col, vec3(1.0), flash);
		COLOR = vec4(col, tex.a);
	}
	COLOR *= tint;
}
