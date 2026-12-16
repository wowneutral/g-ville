shader_type spatial;
render_mode cull_disabled;
// Worn animatronic shell: matted fur clumps (vertex displacement) or chipped plastic, grime, dried stains,
// and torn holes (discarded) with frayed dark edges so the steel endoskeleton shows through.
uniform vec4 base : source_color = vec4(0.5, 0.3, 0.15, 1.0);
uniform vec4 base2 : source_color = vec4(0.5, 0.3, 0.15, 1.0);
uniform float fur = 0.0;
uniform float wear = 0.35;
uniform float gloss = 0.75;
uniform float stripe = 0.0;
uniform float tear = 0.0;       // 0 = intact, 1 = shredded
uniform float stain = 0.0;      // dried red-brown staining
uniform float seed = 0.0;
uniform float use_vcol = 0.0;
uniform float fscale = 1.0;
uniform float dscale = 1.0;
varying vec4 vc;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 lp;
varying vec3 wn;
float tri(vec3 p, vec3 n, float s) {
	vec3 w = abs(n) + 0.001; w /= (w.x + w.y + w.z);
	return texture(noise_tex, p.yz * s).r * w.x + texture(noise_tex, p.xz * s).r * w.y + texture(noise_tex, p.xy * s).r * w.z;
}
void vertex() {
	lp = VERTEX * fscale + seed; wn = NORMAL; vc = COLOR;
	float c = tri(lp * 1.0, NORMAL, 2.2);
	float c2 = tri(lp * 1.0 + 3.0, NORMAL, 6.5);
	float c3 = tri(lp * 1.0 - 5.0, NORMAL, 18.0);
	VERTEX += NORMAL * ((c - 0.5) * 0.18 + (c2 - 0.5) * 0.08 + (c3 - 0.5) * 0.05 * fur) * (0.4 + fur * 0.9) * dscale;   // clumps / dents
}
void fragment() {
	float n1 = tri(lp, wn, 1.8), n2 = tri(lp + 7.0, wn, 7.0), n3 = tri(lp - 3.0, wn, 22.0), nt = tri(lp + 11.0, wn, 3.2);
	// torn holes
	float hole = nt + n3 * 0.12;
	float thr = 1.0 - tear * 0.42;
	if (tear > 0.0 && hole > thr) discard;
	float edge = smoothstep(thr - 0.09, thr, hole) * step(0.001, tear);
	vec3 c = base.rgb;
	if (stripe > 0.5) c = mix(base.rgb, base2.rgb, smoothstep(0.12, 0.08, abs(lp.x)) * step(0.0, lp.z));
	if (use_vcol > 0.5) { c = mix(base.rgb, base2.rgb, vc.r); c *= 1.0 - vc.g * 0.85; }
	float grime = smoothstep(0.35, 0.8, n1) * wear;
	float chip = step(1.0 - wear * 0.35, n2) * (1.0 - fur);
	c *= mix(1.0, 0.4, grime);
	c = mix(c, vec3(0.55, 0.53, 0.5), chip);
	c = mix(c, vec3(0.16, 0.025, 0.02), smoothstep(0.45, 0.75, n2 * 0.6 + n1 * 0.5) * max(stain, vc.b * use_vcol));   // dried stains
	c = mix(c, vec3(0.05, 0.04, 0.03), edge);                                                 // frayed, burnt edge
	if (!FRONT_FACING) { c = vec3(0.025, 0.02, 0.02); }                                        // inside the suit
	if (fur > 0.5) {
		float strand = texture(noise_tex, vec2(lp.x * 90.0 + lp.z * 90.0, lp.y * 9.0)).r;
		float matt = smoothstep(0.3, 0.7, tri(lp + 2.0, wn, 11.0));
		c *= (0.45 + 0.7 * strand) * mix(0.6, 1.1, matt);
		ROUGHNESS = 0.97; SPECULAR = 0.2;
		NORMAL_MAP = normalize(vec3((strand - 0.5) * 1.4, (n3 - 0.5) * 1.4, 1.0)) * 0.5 + 0.5;
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		EMISSION = c * rim * 0.05;
	} else {
		ROUGHNESS = mix(1.0 - gloss, 0.9, grime + chip * 0.6) + n3 * 0.08;
		CLEARCOAT = (1.0 - grime) * gloss * 0.6; CLEARCOAT_ROUGHNESS = 0.25;
		NORMAL_MAP = normalize(vec3((n3 - 0.5) * 0.5, (n2 - 0.5) * 0.5, 1.0)) * 0.5 + 0.5;
	}
	ALBEDO = c;
}
