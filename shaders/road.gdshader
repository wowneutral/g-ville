shader_type spatial;
// UV = (lateral meters from centre, meters along), UV2 = (lanes per side, strip length)
// COLOR.r = kind (0 major, 0.25 local, 0.5 hwy, 0.75 intersection, 1 parking), COLOR.g/b = crosswalk at start/end
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
global uniform float wetness;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float band(float x, float c, float hw) { return 1.0 - smoothstep(hw - 0.015, hw + 0.015, abs(x - c)); }

void fragment() {
	float u = UV.x, v = UV.y, lanes = UV2.x, len = UV2.y, kind = COLOR.r;
	float n2 = texture(noise_tex, wpos.xz * 0.7).r;
	float n1 = texture(noise_tex, wpos.xz * 0.06).r;
	float big = texture(noise_tex, wpos.xz * 0.006).r;
	vec3 asph = vec3(0.062, 0.064, 0.07) * (0.72 + 0.55 * n2) * (0.82 + 0.36 * big);
	asph = mix(asph, vec3(0.11, 0.105, 0.1), smoothstep(0.62, 0.8, n1) * 0.45); // patched / faded asphalt
	float paint = 0.0; vec3 pcol = vec3(0.86, 0.86, 0.82);
	float halfw = lanes * 3.6;
	if (kind < 0.6) {
		// tyre wear darkening in each lane
		float lp = fract(abs(u) / 3.6);
		asph *= 1.0 - 0.18 * (band(lp, 0.27, 0.09) + band(lp, 0.73, 0.09));
		if (kind < 0.1 || kind > 0.4) {
			float y = band(u, 0.17, 0.07) + band(u, -0.17, 0.07);
			if (y > 0.0) { paint = y; pcol = vec3(0.85, 0.62, 0.08); }
		} else {
			float y = band(u, 0.0, 0.07) * step(fract(v / 9.0), 0.4);
			if (y > 0.0) { paint = y; pcol = vec3(0.85, 0.62, 0.08); }
		}
		for (float k = 1.0; k < 4.0; k += 1.0) {
			if (k < lanes) { paint = max(paint, (band(u, k * 3.6, 0.065) + band(u, -k * 3.6, 0.065)) * step(fract(v / 12.0), 0.3)); }
		}
		paint = max(paint, band(abs(u), halfw - 0.2, 0.07));
		// crosswalks + stop lines
		float ds = v, de = len - v;
		if (COLOR.g > 0.5 && ds > 0.6 && ds < 4.4) { paint = max(paint, step(fract(u / 1.3), 0.55) * step(abs(u), halfw - 0.4)); pcol = vec3(0.86); }
		if (COLOR.b > 0.5 && de > 0.6 && de < 4.4) { paint = max(paint, step(fract(u / 1.3), 0.55) * step(abs(u), halfw - 0.4)); pcol = vec3(0.86); }
		if (COLOR.g > 0.5) paint = max(paint, band(ds, 5.4, 0.22) * step(u, -0.3) * step(-halfw + 0.4, u));
		if (COLOR.b > 0.5) paint = max(paint, band(de, 5.4, 0.22) * step(0.3, u) * step(u, halfw - 0.4));
	} else if (kind > 0.9) {
		float bay = band(fract(u / 3.0), 0.0, 0.03) + band(fract(u / 3.0), 1.0, 0.03);
		paint = bay * step(abs(fract(v / 13.0) - 0.5), 0.42);
	}
	paint *= smoothstep(0.15, 0.45, n2 + 0.25); // worn paint
	float puddle = smoothstep(0.58, 0.66, texture(noise_tex, wpos.xz * 0.018 + vec2(3.1, 7.7)).r) * wetness;
	vec3 col = mix(asph, pcol, paint);
	ALBEDO = col * (1.0 - 0.4 * puddle);
	ROUGHNESS = mix(mix(0.86, 0.62, paint), 0.04, puddle);
	SPECULAR = 0.5;
	NORMAL_MAP = mix(texture(noise_nrm, wpos.xz * 0.35).rgb, vec3(0.5, 0.5, 1.0), max(puddle, paint * 0.6));
	NORMAL_MAP_DEPTH = 0.6;
}
