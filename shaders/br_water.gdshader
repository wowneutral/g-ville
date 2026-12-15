shader_type spatial;
render_mode cull_disabled, depth_draw_always;
uniform vec4 deep : source_color = vec4(0.02, 0.07, 0.08, 1.0);
uniform vec4 shallow : source_color = vec4(0.12, 0.3, 0.3, 1.0);
uniform float wave = 0.25;
uniform float clarity = 6.0;
uniform sampler2D noise_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = sin(wp.x * 0.35 + TIME * 1.1) * 0.6 + sin(wp.z * 0.27 - TIME * 0.9) * 0.5 + sin((wp.x + wp.z) * 0.8 + TIME * 1.7) * 0.2;
	VERTEX.y += h * wave;
}
void fragment() {
	vec3 n1 = texture(noise_nrm, wp.xz * 0.04 + TIME * vec2(0.01, 0.006)).rgb;
	vec3 n2 = texture(noise_nrm, wp.xz * 0.11 - TIME * vec2(0.008, 0.013)).rgb;
	vec3 nm = normalize(n1 + n2 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP = nm; NORMAL_MAP_DEPTH = 0.4 + wave;
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -upos.z / upos.w;
	float thick = clamp((scene_z - (-VERTEX.z)) / clarity, 0.0, 1.0);
	vec2 off = (nm.xy - 0.5) * 0.04 * (1.0 - thick * 0.5);
	vec3 refr = textureLod(screen_tex, SCREEN_UV + off, 1.5).rgb;
	vec3 tint = mix(shallow.rgb, deep.rgb, thick);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(refr * tint * 2.2, tint, thick * 0.8) * (1.0 - fres * 0.3);
	ROUGHNESS = 0.03; METALLIC = 0.0; SPECULAR = 0.7;
	if (!FRONT_FACING) { ALBEDO = tint * 0.6; }
}
