shader_type canvas_item;
// Waking up: the screen seen through eyelids that open in blinks, blurred, dark and washed out at first.
// Driven by scripts/ui/wake_up.gd. open 0 = eyes shut (black), 1 = fully open.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float open : hint_range(0.0, 1.0) = 0.0;
// Mip level of the screen: 0 sharp, 5 very blurry.
uniform float blur : hint_range(0.0, 6.0) = 5.0;
// 0 normal colours, 1 dark and grey.
uniform float drowsy : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	// A little double vision while drowsy.
	vec2 shift = vec2(0.006 * drowsy, 0.0);
	vec3 col = mix(textureLod(screen_tex, uv - shift, blur).rgb, textureLod(screen_tex, uv + shift, blur).rgb, 0.5);
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(grey), drowsy * 0.65) * (1.0 - drowsy * 0.55);

	// Eyelids: an eye-shaped opening, narrower at the sides, that grows taller as open goes up.
	float x = (uv.x - 0.5) * 2.0;
	float taper = max(1.0 - x * x * 0.55, 0.05);
	float d = abs(uv.y - 0.5) / taper;
	float h = open * 0.75;
	float soft = 0.05 + 0.12 * (1.0 - open);
	float lid = 1.0 - smoothstep(h - soft, h, d);
	// Dark edges that fade as the eyes open.
	float vignette = smoothstep(1.25, 0.35, length((uv - 0.5) * vec2(1.7, 1.1)));
	col *= mix(vignette, 1.0, open * open);
	COLOR = vec4(col * lid, 1.0);
}
