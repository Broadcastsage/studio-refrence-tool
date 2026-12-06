shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled;
// Witcher 3 puddle decal: the game draws it with its own water shader; this stands in for it.
uniform sampler2D wave_normal : hint_normal;
uniform bool use_wave = false;
varying float seed;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	seed = fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.291);
	VERTEX.y += 0.02;   // sit just above the mud so it doesn't flicker
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = n2(UV * 4.0 + seed * 37.0) * 0.55 + n2(UV * 9.0 - seed * 11.0) * 0.25;
	float r = length(p) + edge - 0.35;
	float a = 1.0 - smoothstep(0.55, 0.8, r);
	if (a < 0.01) { discard; }
	ALBEDO = vec3(0.025, 0.03, 0.028);
	ROUGHNESS = 0.03;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	if (use_wave) {
		NORMAL_MAP = texture(wave_normal, UV * 3.0 + vec2(TIME * 0.004, seed)).xyz;
		NORMAL_MAP_DEPTH = 0.12;
	}
	ALPHA = a * 0.85;
}
