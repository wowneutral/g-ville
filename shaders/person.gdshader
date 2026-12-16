shader_type spatial;
// Skinned humans: the base-body texture is kept for skin, and clothing is painted on by body region
// (region id baked into COLOR.r from the skin weights at load time).
render_mode cull_back;

uniform sampler2D body_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D body_nrm : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D body_rough : hint_default_white, filter_linear_mipmap, repeat_disable;

instance uniform vec4 skin_col = vec4(0.85, 0.66, 0.52, 1.0);
instance uniform vec4 top_col = vec4(0.2, 0.3, 0.5, 1.0);
instance uniform vec4 bottom_col = vec4(0.15, 0.17, 0.22, 1.0);
instance uniform vec4 shoe_col = vec4(0.9, 0.9, 0.9, 1.0);
// x: sleeves (0 tank, 1 short, 2 long) · y: legs (0 shorts, 1 trousers) · z: top pattern (0 plain, 1 stripes, 2 hoodie, 3 jacket) · w: damage/blood 0..1
instance uniform vec4 opts = vec4(1.0, 1.0, 0.0, 0.0);
instance uniform float flash = 0.0;
instance uniform vec4 robot = vec4(0.0);   // x: 1 = animatronic body · rgb of glow in yzw

varying vec3 mpos;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

varying vec4 bodyc;
float classify(vec4 bc, vec2 xz) {
	float armp = bc.r * 2.5 - 0.5; float legp = bc.g * 2.5 - 0.5; float torp = bc.b * 2.5 - 0.5;
	int cls = int(round(bc.a * 4.0));
	float sleeve = opts.x < 0.5 ? -0.08 : (opts.x < 1.5 ? 0.38 : 0.97);
	float cut = opts.y < 0.5 ? 0.5 : 0.075;
	float c = 0.0;
	if (cls == 2) c = armp < sleeve ? 1.0 : 0.0;
	else if (cls == 1 || cls == 0) {
		float rad = length(xz * vec2(1.0, 1.25));
		bool neck = (torp > 0.78 && rad < 0.083) || torp > 1.12 || (cls == 0 && torp > 0.9);
		c = neck ? 0.0 : (torp < 0.06 ? 2.0 : 1.0);
	}
	else if (cls == 3) {
		if (torp > 0.06) c = 1.0;
		else if (legp < 0.075) c = 3.0;
		else c = legp > cut ? 2.0 : 0.0;
	}
	return c;
}

varying vec2 bxz;
void vertex() {
	bodyc = COLOR; bxz = UV2;
	float c = classify(COLOR, UV2);
	mpos = VERTEX;
	if (c > 0.5) VERTEX += NORMAL * (c > 2.5 ? 0.011 : 0.008);
}

void fragment() {
	vec4 bc = bodyc; bc.a = bodyc.a;
	float cloth = classify(bc, bxz);
	vec3 base = texture(body_tex, UV).rgb;
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	float rough = texture(body_rough, UV).r;
	vec3 nm = texture(body_nrm, UV).rgb;
	if (cloth < 0.5) {
		// skin: keep the sculpted detail, re-tint to this person's skin tone
		ALBEDO = skin_col.rgb * clamp(lum / 0.42, 0.55, 1.35);
		ROUGHNESS = mix(0.45, 0.7, rough);
		NORMAL_MAP = nm;
		SSS_STRENGTH = 0.25;
	} else {
		float n1 = vnoise(UV * 380.0) * 0.5 + vnoise(UV * 90.0) * 0.5;
		float fold = vnoise(vec2(UV.x * 40.0, UV.y * 160.0));
		vec3 col;
		if (cloth < 1.5) {
			col = top_col.rgb;
			if (opts.z > 0.5 && opts.z < 1.5) col = mix(col, col * 0.35 + vec3(0.6), step(0.5, fract(mpos.y * 14.0)) * 0.55);
			if (opts.z > 2.5) col *= 0.85 + 0.15 * step(0.5, fract(mpos.x * 60.0));
			ROUGHNESS = 0.86;
		} else if (cloth < 2.5) {
			col = bottom_col.rgb;
			ROUGHNESS = 0.82;
			col *= 0.92 + 0.12 * vnoise(UV * 700.0);   // denim-ish grain
		} else {
			col = shoe_col.rgb;
			ROUGHNESS = 0.55;
			if (mpos.y < 0.035 && opts.y > 0.5) col = vec3(0.92);   // soles
		}
		ALBEDO = col * (0.82 + 0.18 * n1) * (0.9 + 0.1 * fold);
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), nm, 0.18);
	}
	if (robot.x > 0.5) {
		// animatronic: chrome endoskeleton where skin was, painted armour plates where clothes were, glowing seams
		vec2 g = UV * vec2(30.0, 30.0);
		float seam = smoothstep(0.455, 0.49, max(abs(fract(g.x) - 0.5), abs(fract(g.y) - 0.5)));
		float rivet = step(0.9, h21(floor(g))) * step(length(fract(g) - 0.5), 0.12);
		vec3 plate = cloth < 0.5 ? vec3(0.42, 0.43, 0.46) : (cloth < 1.5 ? top_col.rgb : bottom_col.rgb);
		ALBEDO = plate * (0.75 + 0.25 * vnoise(UV * 60.0)) * (1.0 - seam * 0.6) * (1.0 - rivet * 0.4);
		METALLIC = cloth < 0.5 ? 0.95 : 0.65; ROUGHNESS = cloth < 0.5 ? 0.18 : 0.32;
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), nm, 0.3);
		EMISSION = vec3(robot.y, robot.z, robot.w) * seam * (cloth > 0.5 ? 0.75 : 0.15);
	}
	float blood = opts.w * smoothstep(0.62, 0.7, vnoise(UV * 18.0 + 7.0));
	ALBEDO = mix(ALBEDO, vec3(0.16, 0.005, 0.005), blood); ROUGHNESS = mix(ROUGHNESS, 0.15, blood);
	ALBEDO += vec3(1.0, 0.2, 0.15) * flash;
	SPECULAR = 0.4;
}
