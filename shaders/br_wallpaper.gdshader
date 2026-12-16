shader_type spatial;
// Level 0 mono-yellow wallpaper: faint vertical stripes with a repeating diamond motif, moist stains, grime at the base
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D paper_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(0.86, 0.73, 0.33);
uniform float base_y = -800.0;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float u = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	vec2 p = vec2(u, wp.y);
	float stripe = smoothstep(0.42, 0.5, abs(fract(p.x / 0.16) - 0.5));
	vec2 m = vec2(fract(p.x / 0.16), fract(p.y / 0.22)) - 0.5;
	float motif = 1.0 - smoothstep(0.1, 0.13, abs(m.x) + abs(m.y) * 0.75);
	float n1 = texture(noise_tex, p * 0.07).r;
	float n2 = texture(noise_tex, p * 0.8 + 3.1).r;
	vec3 c = tint * (0.93 + 0.07 * n2);
	c *= 1.0 - stripe * 0.09 - motif * 0.07;
	// moisture stains: big soft blotches, darker rim
	float st = smoothstep(0.58, 0.72, n1);
	float rim = smoothstep(0.56, 0.6, n1) - smoothstep(0.6, 0.66, n1);
	c = mix(c, c * vec3(0.78, 0.7, 0.5), st * 0.6);
	c *= 1.0 - rim * 0.12;
	// grime near the floor and under the ceiling
	c *= mix(0.7, 1.0, smoothstep(0.0, 0.5, wp.y - base_y));
	c *= mix(0.85, 1.0, smoothstep(0.0, 0.4, base_y + 2.9 - wp.y));
	ALBEDO = c;
	ROUGHNESS = 0.88;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(paper_nrm, p * 1.5).rgb, 0.5);
}
