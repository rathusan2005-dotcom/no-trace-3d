shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// True see-through chain-link perimeter fence shader using opacity mask cutout.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D opacity_tex : filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(0.54, 0.62, 0.70, 1.0);
uniform vec2 uv_scale = vec2(2.0, 1.2);

varying vec3 v_world_pos;
varying vec3 v_world_norm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(v_world_norm);
	vec2 world_uv = v_world_pos.xy;
	if (n.x > n.y && n.x > n.z) {
		world_uv = v_world_pos.zy;
	} else if (n.y > n.z) {
		world_uv = v_world_pos.xz;
	}
	vec2 uv = world_uv * uv_scale;
	vec3 col = texture(albedo_tex, uv).rgb * tint.rgb;
	float mask = texture(opacity_tex, uv).r;
	ALBEDO = col;
	METALLIC = 0.65;
	ROUGHNESS = 0.45;
	ALPHA = mask;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}
