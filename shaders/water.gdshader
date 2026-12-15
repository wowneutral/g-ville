shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.04, 0.09, 0.08);
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n1 = texture(noise_nrm, wp.xz * 0.05 + TIME * vec2(0.012, 0.007)).rgb;
	vec3 n2 = texture(noise_nrm, wp.xz * 0.13 - TIME * vec2(0.01, 0.016)).rgb;
	NORMAL_MAP = normalize(n1 + n2 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.35;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = deep * (1.0 - fres * 0.5);
	ROUGHNESS = 0.02;
	METALLIC = 0.0;
	SPECULAR = 0.8;
}
