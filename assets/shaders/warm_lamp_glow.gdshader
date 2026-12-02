shader_type canvas_item;
render_mode blend_add;

uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.36, 1.0);
uniform float glow_intensity : hint_range(0.0, 2.0) = 0.95;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.4;
uniform float sway_amplitude : hint_range(0.0, 0.1) = 0.025;
uniform float pulse_amplitude : hint_range(0.0, 0.3) = 0.08;
uniform vec4 bay_uv_rect = vec4(0.18, 0.16, 0.64, 0.64);
uniform vec4 sill_uv_rect = vec4(0.02, 0.78, 0.96, 0.22);
uniform bool power_save = false;

void fragment() {
	bool inside_bay = UV.x >= bay_uv_rect.x && UV.x <= bay_uv_rect.x + bay_uv_rect.z
		&& UV.y >= bay_uv_rect.y && UV.y <= bay_uv_rect.y + bay_uv_rect.w;
	bool inside_sill = UV.x >= sill_uv_rect.x && UV.x <= sill_uv_rect.x + sill_uv_rect.z
		&& UV.y >= sill_uv_rect.y && UV.y <= sill_uv_rect.y + sill_uv_rect.w;

	if (!inside_bay && !inside_sill) {
		COLOR = vec4(0.0);
	} else if (power_save) {
		// Low-power fallback (Spec §3.4): static radial additive glow, zero trig animation
		vec2 d = UV - vec2(0.5, 0.35);
		float falloff = pow(clamp(1.0 - length(d) * 1.65, 0.0, 1.0), 2.2);
		COLOR = vec4(glow_color.rgb * glow_intensity * 0.75 * falloff, falloff * glow_color.a);
	} else {
		float sway = sin(TIME * sway_speed) * sway_amplitude;
		float flicker = 1.0 + sin(TIME * 3.1) * pulse_amplitude * 0.6 + sin(TIME * 7.3) * pulse_amplitude * 0.4;

		vec2 origin = vec2(0.5 + sway * UV.y, 0.18);
		vec2 rel = UV - origin;

		// Soft volumetric downward lamp cone + warm bulb core
		float cone_width = mix(0.16, 0.62, clamp(rel.y * 1.2, 0.0, 1.0));
		float cone_x = smoothstep(cone_width, 0.0, abs(rel.x));
		float cone_y = smoothstep(-0.08, 0.08, rel.y) * smoothstep(0.95, 0.05, rel.y);
		float cone = cone_x * cone_y * 0.72;

		float core = pow(clamp(1.0 - length(rel * vec2(1.4, 1.8)), 0.0, 1.0), 2.6);
		float energy = clamp((cone + core) * glow_intensity * flicker, 0.0, 1.8);
		COLOR = vec4(glow_color.rgb * energy, clamp(energy, 0.0, 1.0) * glow_color.a);
	}
}
