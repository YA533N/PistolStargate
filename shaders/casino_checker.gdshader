shader_type spatial;
// Polished casino floor: a checkerboard of black and white marble (Poly Haven / ambientCG CC0 scans) in world
// space, tiles set off by thin brass seams. Used on the Arena's High Rollers' Floor.

uniform sampler2D marble_dark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marble_light : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marble_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_size = 1.6;
uniform float texture_scale = 0.35;
uniform vec3 light_tint : source_color = vec3(0.92, 0.88, 0.82);
uniform vec3 seam_color : source_color = vec3(0.75, 0.55, 0.2);
uniform float seam_width = 0.025;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 cell = floor(p / tile_size);
	float checker = mod(cell.x + cell.y, 2.0);
	// Each tile samples the marble at its own offset, so neighbours don't repeat the same veins.
	vec2 uv = p * texture_scale + cell * vec2(0.37, 0.61);
	vec3 dark = texture(marble_dark, uv).rgb;
	vec3 light = texture(marble_light, uv).rgb * light_tint;
	vec2 in_tile = fract(p / tile_size);
	float edge = min(min(in_tile.x, 1.0 - in_tile.x), min(in_tile.y, 1.0 - in_tile.y)) * tile_size;
	float seam = 1.0 - smoothstep(seam_width * 0.5, seam_width, edge);
	ALBEDO = mix(mix(dark, light, checker), seam_color, seam);
	METALLIC = seam;
	ROUGHNESS = mix(mix(0.12, 0.2, checker), 0.35, seam);
	NORMAL_MAP = texture(marble_normal, uv).rgb;
	NORMAL_MAP_DEPTH = 0.4;
}
