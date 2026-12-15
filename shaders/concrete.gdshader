shader_type spatial;
uniform sampler2D cement_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float joint = 1.6;
global uniform float wetness;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = texture(cement_tex, wpos.xz * 0.25 + wpos.y * 0.25).rgb * tint;
	float n = texture(noise_tex, wpos.xz * 0.08).r;
	c *= 0.8 + 0.35 * n;
	vec2 j = abs(fract(UV / joint) - 0.5);
	float groove = 1.0 - smoothstep(0.47, 0.49, max(j.x, j.y));
	c *= mix(0.55, 1.0, groove);
	float puddle = smoothstep(0.62, 0.7, texture(noise_tex, wpos.xz * 0.03 + 1.3).r) * wetness;
	ALBEDO = c * (1.0 - 0.3 * puddle);
	ROUGHNESS = mix(0.82, 0.15, puddle);
}
