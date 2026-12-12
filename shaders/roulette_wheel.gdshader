shader_type spatial;
// The floor of The House: a roulette wheel seen from above, turning slowly. On a square PlaneMesh; everything
// outside the wheel's rim is discarded. From the outside in: a glowing gold rim, 37 pockets (red and black,
// one green) split by gold frets, a gold ring, a dark wooden cone with eight gold spokes and diamond markers,
// and a gold hub with a turret cross at the centre.

uniform float spin_speed = 0.05;
uniform vec3 red : source_color = vec3(0.62, 0.04, 0.05);
uniform vec3 black : source_color = vec3(0.035, 0.03, 0.04);
uniform vec3 green : source_color = vec3(0.02, 0.42, 0.16);
uniform vec3 gold : source_color = vec3(1.0, 0.74, 0.3);
uniform vec3 wood : source_color = vec3(0.16, 0.06, 0.03);
uniform float rim_glow = 2.2;
uniform float pocket_glow = 0.35;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float angle = atan(p.y, p.x) + TIME * spin_speed;
	float turns = angle / TAU;
	vec3 col = black;
	vec3 emission = vec3(0.0);
	float metal = 0.0;
	float rough = 0.45;

	if (r > 0.965) {
		// Outer rim: polished gold with a neon glow.
		col = gold;
		metal = 1.0;
		rough = 0.25;
		emission = gold * rim_glow * smoothstep(0.965, 0.99, r);
	} else if (r > 0.79) {
		float slot = turns * 37.0;
		float index = mod(floor(slot), 37.0);
		float f = fract(slot);
		if (index < 0.5) {
			col = green;
		} else if (mod(index, 2.0) < 0.5) {
			col = red;
		} else {
			col = black;
		}
		emission = col * pocket_glow;
		rough = 0.3;
		// Gold frets between the pockets and a thin band where the numbers would be.
		float fret = step(f, 0.035) + step(0.965, f);
		float band = step(abs(r - 0.93), 0.004);
		if (fret + band > 0.0) {
			col = gold;
			metal = 1.0;
			rough = 0.3;
			emission = gold * 0.5;
		}
	} else if (r > 0.765) {
		col = gold;
		metal = 1.0;
		rough = 0.3;
		emission = gold * 1.2;
	} else if (r > 0.26) {
		// The cone: dark varnished wood, darker towards the middle, eight gold spokes and diamond markers.
		col = wood * mix(0.55, 1.15, smoothstep(0.26, 0.76, r));
		rough = 0.35;
		float spoke = abs(fract(turns * 8.0) - 0.5) * 2.0;
		if (spoke > 1.0 - 0.012 / max(r, 0.01)) {
			col = gold;
			metal = 1.0;
			emission = gold * 0.4;
		}
		float diamond_turn = abs(fract(turns * 8.0 + 0.5) - 0.5) * r * 8.0;
		if (abs(r - 0.66) + diamond_turn * 0.6 < 0.035) {
			col = gold;
			metal = 1.0;
			emission = gold * 0.9;
		}
	} else {
		// Hub: gold rings and a turret cross.
		col = gold * mix(0.55, 1.0, step(0.5, fract(r * 18.0)));
		metal = 1.0;
		rough = 0.3;
		float cross = min(abs(p.x * cos(TIME * spin_speed) - p.y * sin(TIME * spin_speed)),
				abs(p.x * sin(TIME * spin_speed) + p.y * cos(TIME * spin_speed)));
		if (cross < 0.02) {
			col = gold;
			emission = gold * 1.5;
		}
		emission += gold * 0.25;
	}
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = emission;
}
