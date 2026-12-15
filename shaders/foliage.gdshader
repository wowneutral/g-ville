shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.15;
uniform float alpha_cut = 0.45;
// CUSTOM0 unused; COLOR.rgb = per-vertex tint variation, normals are spherical (canopy-centred)
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(TIME * 1.3 + wp.x * 0.15 + wp.z * 0.11) * sway * UV2.y;
	VERTEX.x += w; VERTEX.z += w * 0.6;
}
void fragment() {
	vec4 t = texture(leaf_tex, UV);
	if (t.a < alpha_cut) discard;
	ALBEDO = t.rgb * tint * COLOR.rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.35, 0.45, 0.2);
	AO = mix(0.45, 1.0, UV2.x);
	AO_LIGHT_AFFECT = 0.6;
}
