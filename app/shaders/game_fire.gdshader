// Fire surfaces from game rips whose real effect shader didn't come along (SMITE fire hair, flame
// cloaks...): glowing, flickering flames. The game's fire mask (when there is one) shapes them:
// red = the base glow, blue = where flames are, green = flame detail scrolled upward.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform sampler2D mask_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool has_mask = false;
uniform vec4 core : source_color = vec4(1.0, 0.82, 0.38, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.28, 0.03, 1.0);
uniform float strength = 1.6;
uniform float speed = 0.45;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	float base;
	float flick;
	if (has_mask) {
		vec4 m = texture(mask_tex, uv);
		vec4 s = texture(mask_tex, uv + vec2(0.0, t));
		base = max(m.r * 0.6, m.b);
		flick = s.g * 0.8 + s.b * 0.4;
	} else {
		base = 0.7;
		flick = n2(uv * vec2(6.0, 3.0) + vec2(0.0, t * 3.0)) * 0.7 + n2(uv * 14.0 + vec2(0.0, t * 6.0)) * 0.3;
	}
	float heat = clamp(base * 0.55 + flick * 0.75 - 0.15, 0.0, 1.0);
	vec3 c = mix(edge.rgb, core.rgb, heat);
	ALBEDO = c * strength * heat;
	ALPHA = heat;
}
