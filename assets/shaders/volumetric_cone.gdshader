shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

// Soft additive volumetric streetlamp cone with smooth Fresnel edge and vertical falloff.

uniform vec4 cone_color : source_color = vec4(1.0, 0.66, 0.28, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.15;

void fragment() {
	float v_fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.6);
	float fres = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.35);
	ALBEDO = cone_color.rgb * intensity * v_fade * fres;
	ALPHA = clamp(intensity * v_fade * fres, 0.0, 1.0);
}
