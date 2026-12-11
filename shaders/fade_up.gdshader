shader_type spatial;
// Metal that fades out going up. For the chains and rods that hang light fixtures from a ceiling
// the isometric camera doesn't show, so they don't end in mid-air.
// Heights are in the mesh's own space, so scaling the fixture in a level doesn't move the fade.

uniform vec3 albedo : source_color = vec3(0.9, 0.65, 0.25);
uniform float metallic : hint_range(0.0, 1.0) = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.35;
// Fully visible below fade_start, gone above fade_end.
uniform float fade_start = 0.6;
uniform float fade_end = 2.6;

varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	ALBEDO = albedo;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	ALPHA = 1.0 - smoothstep(fade_start, fade_end, height);
}
