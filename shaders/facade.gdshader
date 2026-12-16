shader_type spatial;
// UV = (meters along wall, meters up); UV2 = (seed, building height); COLOR.rgb = wall tint, COLOR.a = style/10
// styles: 0 brick, 1 brick2, 2 glass, 3 glass2, 4 stucco, 5 stucco2, 6 apt, 7 store, 8 house
uniform sampler2D brick_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float night;
varying vec3 wnrm;
varying vec3 wpos;

void vertex() { wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float h21(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }

void fragment() {
	int style = int(COLOR.a * 10.0 + 0.5);
	float seed = floor(UV2.x * 512.0 + 0.5) / 512.0, bh = UV2.y;   // quantised: interpolated constants aren't bit-exact and the hash amplifies that
	vec3 wall = COLOR.rgb;
	float n = texture(noise_tex, wpos.xz * 0.05 + wpos.y * 0.03).r;
	if (wnrm.y > 0.6) { // roof
		float g = texture(noise_tex, wpos.xz * 0.5).r;
		vec3 rc = seed < 0.35 ? vec3(0.62, 0.62, 0.6) : (seed < 0.6 ? vec3(0.26, 0.26, 0.27) : (seed < 0.8 ? vec3(0.5, 0.45, 0.38) : vec3(0.36, 0.34, 0.33)));
		vec2 rp = wpos.xz * 0.5;
		float seam = 1.0 - 0.12 * step(0.94, fract(rp.x * 0.5));
		float stain = texture(noise_tex, wpos.xz * 0.04 + seed).r;
		ALBEDO = rc * (0.75 + 0.4 * g) * seam * mix(0.8, 1.05, stain);
		ROUGHNESS = 0.95;
	} else if (wnrm.y < -0.6) {
		ALBEDO = vec3(0.2);
	} else {
		bool glass = style == 2 || style == 3;
		float cw = glass ? 2.6 : (style == 8 ? 3.4 : 3.2);
		float ch = style == 8 ? 2.9 : 3.5;
		vec2 cell = vec2(UV.x / cw, (UV.y - 0.4) / ch);
		vec2 id = floor(cell), f = fract(cell);
		float wx0 = glass ? 0.04 : 0.2, wx1 = glass ? 0.96 : 0.8, wy0 = glass ? 0.05 : 0.28, wy1 = glass ? 0.95 : 0.84;
		if (style == 8) { wx0 = 0.3; wx1 = 0.7; wy0 = 0.3; wy1 = 0.8; }
		bool ground = UV.y < 4.2 && (style == 7 || style == 6 || style == 4);
		float win = step(wx0, f.x) * step(f.x, wx1) * step(wy0, f.y) * step(f.y, wy1);
		if (ground) { float gf = fract(UV.x / 7.0); win = step(0.05, gf) * step(gf, 0.95) * step(0.3, UV.y) * step(UV.y, 3.6); }
		bool fits = (0.4 + (id.y + wy1) * ch) < bh - 0.9;
		if ((!ground && !fits) || cell.y < 0.0) win = 0.0;
		if (style == 8 && id.y >= 1.0 && UV.y > bh - 0.4) win = 0.0;
		// house: one door per facade
		float r = h21(id + seed * 17.0);
		vec3 base;
		vec3 nm = vec3(0.5, 0.5, 1.0);
		if (style <= 1) {
			vec2 buv = vec2(UV.x, UV.y) * 0.42;
			// brick detail fades to its average colour with distance (no grainy shimmer far away)
			float fd = smoothstep(35.0, 120.0, length(wpos - CAMERA_POSITION_WORLD));
			base = mix(texture(brick_albedo, buv).rgb, vec3(0.42, 0.25, 0.2), fd * 0.85) * wall * 1.7;
			nm = mix(texture(brick_normal, buv).rgb, vec3(0.5, 0.5, 1.0), fd);
		} else if (style == 8) {
			// lap siding: 18 cm boards, each with a shadowed lower lip and slight per-board tint
			float bw = 0.18; float sid = fract(UV.y / bw); float board = floor(UV.y / bw);
			float lip = smoothstep(0.0, 0.18, sid);
			base = wall * (0.8 + 0.2 * lip) * (0.96 + 0.06 * h21(vec2(board, seed)));
			base *= 0.94 + 0.08 * texture(noise_tex, vec2(UV.x * 0.08, UV.y * 0.5) + seed).r;
			nm = normalize(vec3(0.5, 0.5 + (1.0 - lip) * 0.45, 1.0));
		} else {
			base = wall * (0.82 + 0.3 * n);
			if (glass) base = wall * 0.55;
		}
		// floor bands / sills
		float sill = (1.0 - step(0.06, abs(f.y - wy0 + 0.03))) * step(wx0 - 0.05, f.x) * step(f.x, wx1 + 0.05);
		if (!glass && style != 8) base *= 1.0 - 0.25 * sill;
		if (glass) base *= 1.0 - 0.5 * (1.0 - step(0.04, f.y));
		// dirt at the bottom, darker near ground; contact shadow under the eaves
		base *= mix(0.72, 1.0, smoothstep(0.0, 2.5, UV.y));
		base *= mix(0.55, 1.0, smoothstep(0.0, 0.5, bh - UV.y));
		if (style == 8 && UV.y < 0.45) base = vec3(0.5, 0.49, 0.47) * (0.8 + 0.3 * n);   // slab foundation
		if (UV.y < 0.7 && style != 8) base = vec3(0.32, 0.31, 0.3) * (0.8 + 0.3 * n); // stone plinth
		// window trim (frame) and mullions
		float fx = min(f.x - wx0, wx1 - f.x) * cw, fy = min(f.y - wy0, wy1 - f.y) * ch;
		float frame = (win > 0.5 && !glass && min(fx, fy) < 0.07) ? 1.0 : 0.0;
		float trim = (!glass && win < 0.5 && f.x > wx0 - 0.035 && f.x < wx1 + 0.035 && f.y > wy0 - 0.03 && f.y < wy1 + 0.03 && cell.y >= 0.0 && fits && !ground) ? 1.0 : 0.0;
		float mull = (win > 0.5 && !glass && !ground && (abs(f.x - (wx0 + wx1) * 0.5) * cw < 0.025 || abs(f.y - (wy0 + wy1) * 0.5) * ch < 0.025)) ? 1.0 : 0.0;
		if (ground) {
			float gf2 = fract(UV.x / 7.0);
			frame = (win > 0.5 && (gf2 < 0.065 || gf2 > 0.935 || UV.y < 0.38 || UV.y > 3.52 || abs(gf2 - 0.5) < 0.006)) ? 1.0 : 0.0;
			trim = 0.0; mull = 0.0;
		}
		// a front door on the ground floor of houses & small buildings
		bool door = false;
		if (!glass && (style == 8 || style == 4 || style == 5) && id.y < 0.5 && r < 0.14 && h21(id + vec2(1.0, 0.0) + seed * 17.0) >= 0.14) {
			float dx = abs(f.x - 0.5) * cw;
			trim = 0.0; frame = 0.0; mull = 0.0;
			if (dx < 0.48 && UV.y < 2.2) door = true;
			if (dx < 0.56 && UV.y < 2.3 && !door) trim = 1.0;
			win = 0.0;
		}
		if (door) {
			vec3 dc = seed < 0.3 ? vec3(0.45, 0.08, 0.06) : (seed < 0.6 ? vec3(0.12, 0.16, 0.24) : vec3(0.32, 0.22, 0.13));
			float panel = step(0.08, abs(fract((UV.y) / 0.7) - 0.5)) * 0.15;
			ALBEDO = dc * (0.8 + panel); ROUGHNESS = 0.5;
			EMISSION = vec3(1.0, 0.75, 0.45) * night * 0.3 * step(1.9, UV.y);
		} else if (frame + mull + trim > 0.5) {
			ALBEDO = style == 8 ? vec3(0.9, 0.89, 0.85) : (style == 7 ? vec3(0.12, 0.11, 0.1) : wall * 0.62);
			METALLIC = style == 7 ? 0.6 : 0.0;
			ROUGHNESS = 0.6;
		} else if (win > 0.5) {
			float lit = step(0.5, r) * night * (glass ? 0.4 : 0.8);
			vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(0.75, 0.85, 1.0), step(0.85, r));
			float blind = step(0.75, fract(r * 7.3)) * step(f.y, mix(wy0, wy1, 0.55 + 0.4 * fract(r * 3.1)));
			vec3 inside = mix(vec3(0.02, 0.025, 0.03), vec3(0.16, 0.15, 0.13), blind) * (0.6 + 0.8 * fract(r * 11.0));
			if (ground) inside = vec3(0.05, 0.05, 0.05) + vec3(0.25, 0.2, 0.12) * step(0.4, r);
			// fake sky reflection so glass never reads as a black hole
			float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			vec3 skyc = mix(vec3(0.42, 0.52, 0.62), vec3(0.62, 0.7, 0.78), f.y) * (1.0 - 0.85 * night);
			ALBEDO = (glass ? mix(vec3(0.05, 0.08, 0.1), inside, 0.3) : inside) + skyc * (0.18 + 0.5 * fres);
			METALLIC = glass ? 0.7 : 0.15;
			ROUGHNESS = glass ? 0.03 : 0.08;
			SPECULAR = 0.6;
			EMISSION = warm * lit * (0.7 + 0.7 * fract(r * 5.7)) * (1.0 - blind * 0.5) + (ground ? vec3(1.0, 0.8, 0.55) * night * 0.45 : vec3(0.0));
		} else {
			if (glass) base = vec3(0.12, 0.13, 0.14);
			ALBEDO = base;
			ROUGHNESS = glass ? 0.35 : 0.88;
			METALLIC = glass ? 0.8 : 0.0;
			NORMAL_MAP = nm;
		}
	}
}
