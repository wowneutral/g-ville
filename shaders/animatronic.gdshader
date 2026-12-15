shader_type spatial;
// Painted animatronic shell: glossy plastic or matted fur, with panel seams, chipped paint, grime and wear.
uniform vec4 base : source_color = vec4(0.5, 0.3, 0.15, 1.0);
uniform vec4 base2 : source_color = vec4(0.5, 0.3, 0.15, 1.0);   // second tone (belly / stripes)
uniform float fur = 0.0;        // 0 = plastic, 1 = fur
uniform float wear = 0.35;      // chipped paint / grime amount
uniform float gloss = 0.75;
uniform float stripe = 0.0;     // 1 = vertical two-tone split along local x (belly)
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 lp;
varying vec3 wn;
void vertex() { lp = VERTEX; wn = NORMAL; }
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float tri(vec3 p, vec3 n, float s) {
	vec3 w = abs(n); w /= (w.x + w.y + w.z);
	return texture(noise_tex, p.yz * s).r * w.x + texture(noise_tex, p.xz * s).r * w.y + texture(noise_tex, p.xy * s).r * w.z;
}
void fragment() {
	vec3 c = base.rgb;
	if (stripe > 0.5) c = mix(base.rgb, base2.rgb, smoothstep(0.12, 0.08, abs(lp.x)) * step(0.0, lp.z));
	float n1 = tri(lp, wn, 1.8), n2 = tri(lp + 7.0, wn, 7.0), n3 = tri(lp - 3.0, wn, 22.0);
	float grime = smoothstep(0.45, 0.85, n1) * wear;
	float chip = step(1.0 - wear * 0.35, n2) * (1.0 - fur);
	c *= mix(1.0, 0.55, grime);
	c = mix(c, vec3(0.62, 0.6, 0.58), chip);                 // bare grey primer where paint chipped
	float seam = 1.0 - smoothstep(0.0, 0.012, abs(fract(lp.y * 3.0 + n1 * 0.2) - 0.5) - 0.48) * (1.0 - fur) * 0.6;
	c *= seam;
	if (fur > 0.5) {
		float strand = texture(noise_tex, vec2(lp.x * 40.0 + lp.z * 40.0, lp.y * 6.0)).r;
		c *= 0.7 + 0.45 * strand;
		ROUGHNESS = 0.92;
		SPECULAR = 0.25;
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		EMISSION = c * rim * 0.12;                         // soft fuzz sheen
		NORMAL_MAP = normalize(vec3(strand - 0.5, n3 - 0.5, 1.4)) * 0.5 + 0.5;
	} else {
		ROUGHNESS = mix(1.0 - gloss, 0.85, grime + chip * 0.6) + n3 * 0.06;
		CLEARCOAT = (1.0 - grime) * gloss;
		CLEARCOAT_ROUGHNESS = 0.15;
		NORMAL_MAP = normalize(vec3((n3 - 0.5) * 0.25, (n2 - 0.5) * 0.25, 1.0)) * 0.5 + 0.5;
	}
	ALBEDO = c;
}
