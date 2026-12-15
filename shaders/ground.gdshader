shader_type spatial;
// north-central Florida ground: patchy St. Augustine lawn, sandy bare spots, oak leaf litter
uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float prairie_z = 560.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	vec3 g1 = texture(grass_tex, p * 0.21).rgb;
	vec3 g2 = texture(grass_tex, p * 0.047 + 0.37).rgb;
	vec3 g = mix(g1, g2, 0.4);
	float big = texture(noise_tex, p * 0.0023).r, m = texture(noise_tex, p * 0.006).r, m2 = texture(noise_tex, p * 0.035).r, m3 = texture(noise_tex, p * 0.11 + 3.1).r;
	// colour drift: lush green <-> dry yellow-olive
	g *= mix(vec3(0.62, 0.74, 0.45), vec3(0.86, 0.82, 0.55), smoothstep(0.3, 0.75, m));
	g *= 0.85 + 0.3 * m3;
	vec3 sand = texture(sand_tex, p * 0.15).rgb * vec3(0.78, 0.7, 0.56);
	vec3 litter = texture(litter_tex, p * 0.18).rgb * vec3(0.8, 0.7, 0.58);
	g = mix(g, litter, smoothstep(0.55, 0.78, big) * 0.85);
	g = mix(g, sand, smoothstep(0.7, 0.86, m2) * 0.55);
	float prairie = smoothstep(prairie_z, prairie_z + 60.0, wpos.z);
	g = mix(g, g * vec3(1.12, 1.02, 0.6), prairie * 0.6);
	ALBEDO = g * 0.78;
	ROUGHNESS = 0.97;
	NORMAL_MAP = normalize(mix(texture(grass_nrm, p * 0.21).rgb, texture(noise_nrm, p * 0.4).rgb, 0.4));
	NORMAL_MAP_DEPTH = 0.8;
}
