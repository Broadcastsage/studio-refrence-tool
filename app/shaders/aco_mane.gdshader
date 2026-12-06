// The AC Origins lion mane the way the game draws it: hair-lock cards coloured from the lion's own
// texture (first UV), cut to strand locks by the mane opacity map (second UV, the game's Mask1Map red),
// darker at the roots and thinning at the tips (vertex colour), alpha-tested like the game.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D opacity_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float cutoff = 0.45;

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float a = texture(opacity_tex, UV2).r * COLOR.a;
	ALBEDO = c.rgb * COLOR.rgb * tint.rgb;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
