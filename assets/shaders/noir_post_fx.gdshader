shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

// Unified No Trace 1 -> Godot 4.8 Noir Post-Processing Pipeline:
// - Pixelation (RETRO 2.6x <-> CLEAN INK 1.0x via [V])
// - Crisp orthographic depth silhouette ink outlines (dark ink borders on every object)
// - Calm 90-degree geometric normal crease highlights (zero bumpy PBR texture static!)
// - Amber-orange x Prussian-teal split toning + guaranteed non-black shadow floor
// - 4x4 Bayer ordered dithering gated to mid-tone light transitions
// - 18 FPS pixel-snapped film grain & radial noir vignette
// - HDR-preserving additive bloom / volumetric streetlamp cone pass-through
// - Unified Sin City kill impact frame

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;

uniform float u_pixel_size : hint_range(1.0, 6.0) = 2.6;
uniform float u_normal_edge_strength : hint_range(0.0, 1.0) = 0.16;
uniform float u_depth_edge_strength : hint_range(0.0, 1.0) = 0.58;
uniform float u_retro_dither : hint_range(0.0, 1.0) = 0.50;
uniform float u_color_steps = 28.0;
uniform float u_contrast = 1.09;
uniform float u_saturation = 1.20;
uniform float u_grain_strength = 0.0095;
uniform float u_vignette_strength = 0.27;
uniform vec3 u_shadow_tint = vec3(0.78, 0.96, 1.12);
uniform vec3 u_shadow_floor = vec3(0.011, 0.022, 0.036);
uniform float u_impact_sin_city : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float bayer4x4(ivec2 pos) {
	int x = pos.x & 3;
	int y = pos.y & 3;
	int idx = y * 4 + x;
	if (idx == 0) return 0.0 / 16.0;
	if (idx == 1) return 8.0 / 16.0;
	if (idx == 2) return 2.0 / 16.0;
	if (idx == 3) return 10.0 / 16.0;
	if (idx == 4) return 12.0 / 16.0;
	if (idx == 5) return 4.0 / 16.0;
	if (idx == 6) return 14.0 / 16.0;
	if (idx == 7) return 6.0 / 16.0;
	if (idx == 8) return 3.0 / 16.0;
	if (idx == 9) return 11.0 / 16.0;
	if (idx == 10) return 1.0 / 16.0;
	if (idx == 11) return 9.0 / 16.0;
	if (idx == 12) return 15.0 / 16.0;
	if (idx == 13) return 7.0 / 16.0;
	if (idx == 14) return 13.0 / 16.0;
	return 5.0 / 16.0;
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float raw = texture(depth_tex, uv).x;
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -view.z / max(abs(view.w), 0.0001);
}

void fragment() {
	vec2 tex_size = vec2(textureSize(screen_tex, 0));
	float px_sz = max(1.0, u_pixel_size);
	vec2 grid = max(tex_size / px_sz, vec2(1.0));
	vec2 snapped_uv = (floor(SCREEN_UV * grid) + vec2(0.5)) / grid;
	vec2 step_uv = vec2(1.0) / grid;

	vec3 hdr_col = texture(screen_tex, snapped_uv).rgb;
	vec3 hdr_excess = max(hdr_col - vec3(1.0), vec3(0.0));
	vec3 base_lin = clamp(hdr_col, vec3(0.0), vec3(1.0));

	// 4-neighbor orthographic depth silhouettes (crisp dark ink borders on every solid object)
	float d_c = linear_depth(snapped_uv, INV_PROJECTION_MATRIX);
	float d_r = linear_depth(clamp(snapped_uv + vec2(step_uv.x, 0.0), 0.0, 1.0), INV_PROJECTION_MATRIX);
	float d_l = linear_depth(clamp(snapped_uv - vec2(step_uv.x, 0.0), 0.0, 1.0), INV_PROJECTION_MATRIX);
	float d_u = linear_depth(clamp(snapped_uv + vec2(0.0, step_uv.y), 0.0, 1.0), INV_PROJECTION_MATRIX);
	float d_d = linear_depth(clamp(snapped_uv - vec2(0.0, step_uv.y), 0.0, 1.0), INV_PROJECTION_MATRIX);

	float depth_diff = (
		max(0.0, d_r - d_c) +
		max(0.0, d_l - d_c) +
		max(0.0, d_u - d_c) +
		max(0.0, d_d - d_c)
	);
	float depth_edge = smoothstep(0.09, 0.55, depth_diff) * u_depth_edge_strength;

	// Calm normal crease detection gated high so only true 90-deg edges highlight (no noisy static!)
	vec3 n_c = normalize(texture(normal_tex, snapped_uv).xyz * 2.0 - 1.0);
	vec3 n_r = normalize(texture(normal_tex, clamp(snapped_uv + vec2(step_uv.x, 0.0), 0.0, 1.0)).xyz * 2.0 - 1.0);
	vec3 n_l = normalize(texture(normal_tex, clamp(snapped_uv - vec2(step_uv.x, 0.0), 0.0, 1.0)).xyz * 2.0 - 1.0);
	vec3 n_u = normalize(texture(normal_tex, clamp(snapped_uv + vec2(0.0, step_uv.y), 0.0, 1.0)).xyz * 2.0 - 1.0);
	vec3 n_d = normalize(texture(normal_tex, clamp(snapped_uv - vec2(0.0, step_uv.y), 0.0, 1.0)).xyz * 2.0 - 1.0);

	float n_diff = max(
		max(length(n_c - n_r), length(n_c - n_l)),
		max(length(n_c - n_u), length(n_c - n_d))
	);
	float normal_edge = smoothstep(0.72, 1.38, n_diff) * u_normal_edge_strength;

	// Grade in perceptual gamma space to match Three.js NoirGradeShader
	vec3 col = pow(max(base_lin, vec3(0.0)), vec3(1.0 / 2.2));

	// Dark ink silhouettes + crisp bevel rim highlight
	col *= (1.0 - depth_edge * 0.90);
	col += vec3(0.11, 0.14, 0.18) * normal_edge * (1.0 - depth_edge * 0.6);

	// Contrast & saturation lift
	col = max(vec3(0.0), (col - 0.14) * u_contrast + 0.14);
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(vec3(0.0), mix(vec3(luma), col, u_saturation));

	// Guaranteed Prussian-slate shadow floor (zero crushed black voids)
	float toe_mask = 1.0 - smoothstep(0.0, 0.26, luma);
	col = col + u_shadow_floor * toe_mask * 2.6;

	// Cool Prussian-teal shadow tint
	float shadow_mask = clamp(1.0 - smoothstep(0.02, 0.44, luma), 0.0, 1.0);
	col *= mix(vec3(1.0), u_shadow_tint, shadow_mask * 0.68);

	// 4x4 Bayer ordered dithering gated cleanly to lit falloff transitions
	ivec2 px = ivec2(floor(SCREEN_UV * grid));
	float bayer = bayer4x4(px) - 0.5;
	float steps = max(8.0, u_color_steps);
	float dither_gate = smoothstep(0.05, 0.22, luma);
	vec3 quantized = floor(max(vec3(0.0), col) * steps + bayer * u_retro_dither * dither_gate + 0.5) / steps;
	col = mix(col, quantized, 0.36 * u_retro_dither * dither_gate);

	// 18 FPS pixel-snapped film grain
	float grain_frame = floor(TIME * 18.0);
	vec2 grain_coord = floor(SCREEN_UV * grid) + vec2(grain_frame * 17.3, grain_frame * 31.7);
	float grain = (hash12(grain_coord) - 0.5) * u_grain_strength;
	col = max(vec3(0.0), col + grain);

	// Sin City kill impact frame (stark ink B&W + blazing crimson isolation)
	float sin_amt = clamp(u_impact_sin_city, 0.0, 1.0);
	if (sin_amt > 0.001) {
		float imp_luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
		float ink_bw = smoothstep(0.11, 0.58, imp_luma);
		vec3 bw = mix(vec3(0.025, 0.03, 0.04), vec3(0.92, 0.94, 0.95), ink_bw);
		float red_dom = smoothstep(0.07, 0.28, col.r - max(col.g, col.b));
		vec3 crimson_pop = vec3(max(col.r * 1.48, 0.78), col.g * 0.16, col.b * 0.16);
		col = mix(col, mix(bw, crimson_pop, red_dom), sin_amt);
	}

	// Radial noir vignette
	vec2 centered = SCREEN_UV - vec2(0.5);
	float dist = length(centered) * 1.4142;
	float vig = 1.0 - smoothstep(0.56, 1.12, dist) * u_vignette_strength;
	col *= vig;

	// Return to linear HDR space while preserving full additive light cone / bulb bloom
	ALBEDO = pow(clamp(col, vec3(0.0), vec3(1.0)), vec3(2.2)) + hdr_excess;
}
