shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Falling water curtain for waterfalls and steep cascades.
// UV.x runs across the fall, UV.y runs down from the top.

uniform vec3 color_a : source_color = vec3(0.72, 0.82, 0.88);
uniform vec3 color_b : source_color = vec3(1.0, 1.0, 1.0);
uniform float speed = 0.75;
uniform float opacity = 0.95;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	float s1 = texture(noise_tex, vec2(uv.x * 0.9, uv.y * 1.8 - t)).r;
	float s2 = texture(noise_tex, vec2(uv.x * 1.9 + 0.37, uv.y * 3.7 - t * 1.6)).r;
	float s3 = texture(noise_tex, vec2(uv.x * 3.7 + 0.11, uv.y * 0.9 - t * 0.8)).r;
	float streak = clamp(s1 * 0.55 + s2 * 0.45 + s3 * 0.25, 0.0, 1.0);
	float alpha = smoothstep(0.18, 0.62, streak);
	float edge = smoothstep(0.0, 0.16, uv.x) * smoothstep(1.0, 0.84, uv.x);
	float top_fade = smoothstep(0.0, 0.05, uv.y);
	float bottom_fade = 1.0 - smoothstep(0.93, 1.0, uv.y);
	ALBEDO = mix(color_a, color_b, streak);
	EMISSION = ALBEDO * 0.28;
	ALPHA = clamp(0.22 + alpha * 0.78, 0.0, 1.0) * edge * top_fade * bottom_fade * opacity;
	ROUGHNESS = 0.30;
	SPECULAR = 0.4;
}
