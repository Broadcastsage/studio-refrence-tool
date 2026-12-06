// Shell fur: the skin is drawn again as a stack of slightly inflated shells; each shell keeps only
// the strands still "tall enough" at its height, so together they read as fur (Beastren bodies,
// faces and manes). One material per shell, chained with next_pass.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform float layer = 0.5;            // 0 = skin, 1 = fur tips
uniform float fur_len = 0.012;        // metres at full length
uniform float mane_len = 0.0;         // extra length where the length map says "mane"
uniform float density = 700.0;        // strands per UV unit
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D length_tex : hint_default_white, filter_linear_mipmap;
uniform bool use_length_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;   // the skin's muscle relief
uniform bool use_normal_tex = false;
uniform float normal_depth = 1.0;
uniform float length_gain = 7.0;      // the game's groom map keeps the length in blue (about 0.04 - 0.12)
uniform float comb = 0.6;             // how far strands lean along the groom flow (red / green)
uniform float gravity = 0.8;          // how much longer fur lies down along the body under its own weight
uniform float lie_len = 0.015;        // fur this long (metres) lies fully down
uniform bool use_vmask = false;       // vertex colour red = where fur grows (0 on hands / fingers)
uniform float clump = 0.0;            // long fur: strands gather into tapering locks toward their tips
uniform float curl = 0.0;
uniform vec4 mane_tint : source_color = vec4(1.0);   // colour where vertex colour green says "mane"
uniform bool use_mane_tint = false;
uniform float mane_extra = 0.0;       // extra length (metres) where vertex colour green says "mane"
uniform float pattern = 0.0;          // natural pattern: vertex colour blue = hairy places (chest, belly line,
                                      // forearms, shins); 0 = even fur, 1 = thick there and sparse elsewhere             // long fur: locks wave a little instead of standing in straight rows

varying float vlen;
varying float vmane;
varying float vthick;

void vertex() {
	float l = 1.0;
	vec2 flow = vec2(0.0);
	if (use_length_tex) {
		vec3 gm = textureLod(length_tex, UV, 0.0).rgb;
		l = clamp(gm.b * length_gain, 0.0, 1.0);
		flow = gm.rg * 2.0 - 1.0;
	}
	vmane = 0.0;
	vthick = 0.5;
	if (use_vmask) {
		l *= COLOR.r;
		vmane = COLOR.g;
		vthick = COLOR.b;
		l *= mix(1.0, 0.55 + 1.0 * vthick, pattern);   // longer where it's hairy, shorter elsewhere
	}
	vlen = l;
	float len = fur_len * l + mane_len * l * l + mane_extra * vmane;
	// longer fur lies down: less straight out, more down along the surface (gravity in this mesh's space)
	vec3 down = normalize((inverse(MODEL_MATRIX) * vec4(0.0, -1.0, 0.0, 0.0)).xyz);
	vec3 along = down - NORMAL * dot(down, NORMAL);
	float lie = gravity * clamp(len / max(lie_len, 0.0001), 0.0, 1.0);
	VERTEX += NORMAL * len * layer * (1.0 - 0.75 * lie);
	VERTEX += along * len * lie * layer * layer;
	VERTEX += (TANGENT * flow.x + BINORMAL * flow.y) * len * comb * layer * layer;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 g = UV * density;
	// locks of about 5 x 5 strands, each with its own length, sway and a jittered centre
	vec2 lcell = floor(g / 5.0);
	float lh = hash(lcell + 3.1);
	vec2 lc = (lcell + 0.5 + (vec2(hash(lcell), hash(lcell + 17.0)) - 0.5) * 0.6) * 5.0;
	g += vec2(sin(layer * 5.0 + lh * 6.283), cos(layer * 4.0 + lh * 6.283)) * curl * layer * 1.6;
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = (0.35 + 0.65 * hash(cell)) * mix(1.0, 0.65 + 0.55 * lh, clump);
	// hairy places: more strands survive to full height; elsewhere some strands are left out
	h = mix(h, max(h, 0.8 + 0.2 * hash(cell + 5.0)), pattern * vthick);
	float strand = h - length(f) * 0.9;        // thinner toward the tip
	if (vlen < 0.04 || strand < layer || hash(cell + 11.0) < pattern * (1.0 - vthick) * 0.6) {
		discard;
	}
	// toward the tips only the middle of each lock is left: the strands gather into a point
	if (clump > 0.0 && length(g - lc) / 3.2 > 1.0 - clump * layer * 0.8) {
		discard;
	}
	float shade = mix(0.45, 1.08, layer) * (0.85 + 0.3 * hash(cell + 7.0)) * mix(1.0, 0.85 + 0.3 * lh, clump);
	vec3 base = texture(albedo_tex, UV).rgb * tint.rgb;
	if (use_mane_tint) {
		base = mix(base, mane_tint.rgb, smoothstep(0.3, 0.8, vmane));
	}
	ALBEDO = base * shade;
	if (use_normal_tex) {
		// fur lies on the muscles: shade it with the skin's relief so pecs and abs read through it
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
