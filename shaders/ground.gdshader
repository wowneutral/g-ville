shader_type spatial;
uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 g1 = texture(grass_tex, wpos.xz * 0.16).rgb;
	vec3 g2 = texture(grass_tex, wpos.xz * 0.031 + 0.37).rgb;
	vec3 g = mix(g1, g2, 0.45);
	float m = texture(noise_tex, wpos.xz * 0.004).r, m2 = texture(noise_tex, wpos.xz * 0.03).r;
	g *= mix(vec3(0.7, 0.86, 0.55), vec3(1.0, 0.97, 0.72), m);
	vec3 dirt = texture(sand_tex, wpos.xz * 0.12).rgb * vec3(0.62, 0.52, 0.4);
	g = mix(g, dirt, smoothstep(0.72, 0.85, m2) * 0.3);
	float prairie = smoothstep(560.0, 620.0, wpos.z);
	g = mix(g, g * vec3(1.12, 1.02, 0.6), prairie * 0.6);
	ALBEDO = g * 0.72;
	ROUGHNESS = 0.96;
	NORMAL_MAP = texture(noise_nrm, wpos.xz * 0.4).rgb;
	NORMAL_MAP_DEPTH = 0.5;
}
