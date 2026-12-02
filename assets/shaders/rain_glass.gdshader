shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.75;
uniform float refraction_strength : hint_range(0.0, 0.05) = 0.018;
uniform float drop_speed : hint_range(0.1, 3.0) = 0.85;
uniform vec4 bay_uv_rect = vec4(0.18, 0.16, 0.64, 0.64);
uniform bool power_save = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 rain_layer(vec2 uv, float t) {
	vec2 aspect = vec2(2.0, 1.0);
	vec2 st = uv * vec2(14.0, 6.0) * aspect;
	st.y -= t * 0.45;
	vec2 id = floor(st);
	vec2 gv = fract(st) - 0.5;

	float n = hash21(id);
	float local_t = t + n * 6.28318;
	float w = uv.y * 10.0;
	float sw = sin(w);
	float sw2 = sw * sw;
	float sw6 = sw2 * sw2 * sw2;
	float x = (n - 0.5) * 0.7;
	x += (0.35 - abs(x)) * sin(3.0 * w) * sw6 * 0.4;

	float y = -sin(local_t + sin(local_t + sin(local_t) * 0.5)) * 0.42;
	y -= (gv.x - x) * (gv.x - x);

	vec2 drop_pos = (gv - vec2(x, y)) / aspect;
	float drop = smoothstep(0.06, 0.025, length(drop_pos));

	vec2 trail_pos = (gv - vec2(x, t * 0.25)) / aspect;
	trail_pos.y = (fract(trail_pos.y * 8.0) - 0.5) / 8.0;
	float trail = smoothstep(0.028, 0.008, length(trail_pos));
	float fog_trail = smoothstep(-0.04, 0.04, drop_pos.y);
	fog_trail *= smoothstep(0.45, y, gv.y);
	trail *= fog_trail;
	fog_trail *= smoothstep(0.045, 0.035, abs(drop_pos.x));

	float mask = clamp(drop + trail * 0.65, 0.0, 1.0);
	vec2 normal_xy = drop_pos * drop + trail_pos * trail * 0.5;
	return vec3(normal_xy, mask + fog_trail * 0.25);
}

void fragment() {
	bool inside_bay = UV.x >= bay_uv_rect.x && UV.x <= bay_uv_rect.x + bay_uv_rect.z
		&& UV.y >= bay_uv_rect.y && UV.y <= bay_uv_rect.y + bay_uv_rect.w;
	if (!inside_bay || rain_intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else if (power_save) {
		// Low-power fallback (Spec §3.4): skip screen_texture sampling, draw cheap rain streaks
		vec2 st = UV * vec2(28.0, 4.0);
		st.y -= TIME * drop_speed * 2.4;
		float col_rand = hash21(vec2(floor(st.x), 3.0));
		float streak = smoothstep(0.08, 0.0, abs(fract(st.x) - 0.5)) * smoothstep(0.0, 0.6, fract(st.y + col_rand));
		COLOR = vec4(0.84, 0.91, 1.0, streak * 0.22 * rain_intensity);
	} else {
		float t = TIME * drop_speed;
		vec3 l1 = rain_layer(UV, t);
		vec3 l2 = rain_layer(UV * 1.45 + vec2(0.37, 0.19), t * 0.82);

		vec2 offset = (l1.xy + l2.xy * 0.6) * refraction_strength * rain_intensity;
		float highlight = clamp((l1.z + l2.z * 0.5) * 0.28 * rain_intensity, 0.0, 0.45);

		vec4 refracted = texture(screen_texture, clamp(SCREEN_UV + offset, vec2(0.001), vec2(0.999)));
		// Subtle warm-blue rainy glass tint + droplet rim specular
		vec3 glass_rgb = mix(refracted.rgb, vec3(0.76, 0.85, 0.96), 0.06 * rain_intensity);
		glass_rgb += vec3(0.95, 0.92, 0.86) * highlight;
		COLOR = vec4(glass_rgb, refracted.a);
	}
}
