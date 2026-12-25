shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

// Water for the sea, lakes, swamp pools and river ribbons.
// Depth colour, shoreline foam and wave normals come from the scene depth buffer and a tiling noise texture.

uniform vec3 shallow_color : source_color = vec3(0.16, 0.36, 0.34);
uniform vec3 deep_color : source_color = vec3(0.02, 0.06, 0.10);
uniform vec3 foam_color : source_color = vec3(0.94, 0.97, 0.99);
uniform vec3 sky_tint : source_color = vec3(0.62, 0.74, 0.90);
uniform float depth_fade = 1.4;
uniform float foam_distance = 0.9;
uniform float foam_strength = 0.75;
uniform float roughness = 0.05;
uniform float wave_strength = 0.35;
uniform float wave_scale = 0.035;
uniform float wave_speed = 0.22;
uniform vec2 flow = vec2(0.0, 0.0);
uniform float flow_speed = 0.0;
uniform float opacity = 1.0;
uniform float wave_foam = 0.2;
uniform float cascade_foam = 0.0;   // steeper river sections (UV2.x) turn to white water

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 world_pos;
varying float cascade;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cascade = UV2.x * cascade_foam;
	float swell = sin(world_pos.x * 0.07 + TIME * wave_speed * 1.7) * 0.5
		+ sin(world_pos.z * 0.09 - TIME * wave_speed * 1.3) * 0.5;
	VERTEX.y += swell * wave_strength * 0.28;
}

float scene_depth(vec2 screen_uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, screen_uv, 0.0).r;
	vec4 ndc = vec4(screen_uv * 2.0 - 1.0, d, 1.0);
	vec4 v = inv_proj * ndc;
	v.xyz /= v.w;
	return -v.z;
}

void fragment() {
	float thickness = max(scene_depth(SCREEN_UV, INV_PROJECTION_MATRIX) - (-VERTEX.z), 0.0);
	vec2 uv1 = world_pos.xz * wave_scale + vec2(0.013, 0.021) * TIME * wave_speed + flow * TIME * flow_speed;
	vec2 uv2 = world_pos.xz * wave_scale * 2.7 - vec2(0.017, 0.009) * TIME * wave_speed * 1.3 + flow * TIME * flow_speed * 1.6;
	vec2 uv3 = world_pos.xz * wave_scale * 0.45 + vec2(-0.009, 0.014) * TIME * wave_speed * 0.7;
	float n1 = texture(noise_tex, uv1).r;
	float n2 = texture(noise_tex, uv2).r;
	float n3 = texture(noise_tex, uv3).r;
	float e = 0.006;
	float n1x = texture(noise_tex, uv1 + vec2(e, 0.0)).r - n1;
	float n1z = texture(noise_tex, uv1 + vec2(0.0, e)).r - n1;
	float n2x = texture(noise_tex, uv2 + vec2(e, 0.0)).r - n2;
	float n2z = texture(noise_tex, uv2 + vec2(0.0, e)).r - n2;
	vec3 n = normalize(vec3(-(n1x * 0.7 + n2x * 0.45) * wave_strength * 30.0, 1.0, -(n1z * 0.7 + n2z * 0.45) * wave_strength * 30.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float deep = 1.0 - exp(-thickness / max(depth_fade, 0.01));
	vec3 wcol = mix(shallow_color, deep_color, deep);

	float shore = 1.0 - smoothstep(0.0, foam_distance, thickness);
	float foam_noise = smoothstep(0.55, 0.82, n1 * 0.5 + n2 * 0.3 + n3 * 0.2);
	float streaks = smoothstep(0.60, 0.86, n2 * 0.55 + n1 * 0.5) * wave_foam * (1.0 - deep * 0.55);
	float foam = clamp(shore * (0.45 + 0.55 * foam_noise) + streaks * (0.6 + 0.4 * n3), 0.0, 1.0) * foam_strength;
	// white water on the cascades: fast streaks along the flow plus a noisy spray
	vec2 cuv = vec2(world_pos.x * 0.07, world_pos.z * 0.07) + vec2(0.0, TIME * 0.9);
	float cstreak = texture(noise_tex, cuv * vec2(1.6, 0.45)).r * 0.65 + n1 * 0.35;
	float white = clamp(cascade * (0.45 + 0.75 * cstreak), 0.0, 1.0);
	foam = max(foam, white * 0.92);

	float fres = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 4.0);
	vec3 col = mix(wcol, sky_tint, fres * 0.55);
	col = mix(col, foam_color, foam);

	ALBEDO = col;
	EMISSION = col * 0.05 + wcol * (1.0 - deep) * 0.10 + foam_color * white * 0.22 + foam_color * foam * 0.08;
	ROUGHNESS = mix(roughness, 0.65, foam);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	ALPHA = clamp(mix(0.62, 0.97, deep) + foam * 0.35 + fres * 0.25, 0.0, 1.0) * opacity;
}
