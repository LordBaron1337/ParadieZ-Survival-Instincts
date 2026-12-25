shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool use_normal = false;
uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.62;
uniform float specular : hint_range(0.0, 1.0) = 0.25;
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.35;
uniform float wind_strength : hint_range(0.0, 0.2) = 0.035;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.35;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;

varying vec3 world_pos;
varying float height_factor;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y, 0.0, 1.0);
	height_factor = smoothstep(0.15, 1.0, h);
	float phase = world_pos.x * 0.11 + world_pos.z * 0.09 + TIME * wind_speed;
	float sway = sin(phase) * 0.6 + sin(phase * 2.3 + world_pos.x * 0.07) * 0.4;
	float gust = sin(TIME * 0.37 + world_pos.x * 0.03 + world_pos.z * 0.05) * 0.35 + 0.65;
	VERTEX.x += sway * gust * wind_strength * height_factor;
	VERTEX.z += cos(phase * 1.17) * gust * wind_strength * 0.7 * height_factor;
}

void fragment() {
	vec4 albedo = texture(albedo_tex, UV) * albedo_tint;
	if (albedo.a < alpha_scissor) {
		discard;
	}
	ALBEDO = albedo.rgb;
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	ROUGHNESS = roughness;
	SPECULAR = specular;
	BACKLIGHT = vec3(backlight_strength);
	EMISSION = ALBEDO * backlight_strength * 0.08;
	ALPHA = 1.0;
}
