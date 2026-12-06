shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Witcher 3 waterfall sheet (the game's fx shader is not exported): streaky falling foam.
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}
void fragment() {
	vec2 q = vec2(UV.x * 18.0, UV.y * 3.0 - TIME * 1.6);
	float streak = n2(q) * 0.7 + n2(q * 2.3) * 0.3;
	float side = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = mix(vec3(0.35, 0.42, 0.45), vec3(0.92, 0.95, 0.96), streak);
	ROUGHNESS = 0.2;
	ALPHA = clamp(streak * 1.1, 0.25, 0.9) * side;
}
