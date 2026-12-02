extends GutTest


func _uniform_names(shader: Shader) -> Array[String]:
	var names: Array[String] = []
	for entry in shader.get_shader_uniform_list():
		if entry is Dictionary and entry.has("name"):
			names.append(str(entry["name"]))
	return names


func test_rain_glass_shader_loads_and_exposes_power_save_uniforms() -> void:
	var shader := load("res://assets/shaders/rain_glass.gdshader") as Shader
	assert_not_null(shader, "rain_glass.gdshader must load")
	assert_ne(shader.code.strip_edges(), "")

	var uniforms := _uniform_names(shader)
	for expected_name in ["rain_intensity", "refraction_strength", "drop_speed", "bay_uv_rect", "power_save"]:
		assert_has(uniforms, expected_name, "rain_glass.gdshader must declare uniform " + expected_name)

	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("rain_intensity", 0.8)
	mat.set_shader_parameter("refraction_strength", 0.018)
	mat.set_shader_parameter("drop_speed", 0.9)
	mat.set_shader_parameter("bay_uv_rect", Vector4(0.12, 0.14, 0.72, 0.68))
	mat.set_shader_parameter("power_save", true)
	assert_almost_eq(float(mat.get_shader_parameter("rain_intensity")), 0.8, 0.001)
	assert_almost_eq(float(mat.get_shader_parameter("refraction_strength")), 0.018, 0.0001)
	assert_almost_eq(float(mat.get_shader_parameter("drop_speed")), 0.9, 0.001)
	var bay_rect: Variant = mat.get_shader_parameter("bay_uv_rect")
	assert_true(bay_rect is Vector4, "bay_uv_rect should round-trip as Vector4")
	var rect_v4: Vector4 = bay_rect as Vector4
	assert_almost_eq(rect_v4.x, 0.12, 0.001)
	assert_almost_eq(rect_v4.y, 0.14, 0.001)
	assert_almost_eq(rect_v4.z, 0.72, 0.001)
	assert_almost_eq(rect_v4.w, 0.68, 0.001)
	assert_true(bool(mat.get_shader_parameter("power_save")))

	# Verify GL Compatibility safe syntax: declares canvas_item + hint_screen_texture + bay_uv_rect + power_save branch
	assert_true(shader.code.contains("shader_type canvas_item;"))
	assert_true(shader.code.contains("hint_screen_texture"))
	assert_true(shader.code.contains("bay_uv_rect"))
	assert_true(shader.code.contains("if (power_save)"))
	assert_false(shader.code.contains("pow(sin("), "Avoid GLSL ES 3.00 undefined pow(negative, y)")


func test_warm_lamp_glow_shader_loads_and_exposes_power_save_uniforms() -> void:
	var shader := load("res://assets/shaders/warm_lamp_glow.gdshader") as Shader
	assert_not_null(shader, "warm_lamp_glow.gdshader must load")
	assert_ne(shader.code.strip_edges(), "")

	var uniforms := _uniform_names(shader)
	for expected_name in ["glow_color", "glow_intensity", "sway_speed", "sway_amplitude", "pulse_amplitude", "bay_uv_rect", "sill_uv_rect", "power_save"]:
		assert_has(uniforms, expected_name, "warm_lamp_glow.gdshader must declare uniform " + expected_name)

	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("glow_color", Color(1.0, 0.72, 0.36, 1.0))
	mat.set_shader_parameter("glow_intensity", 1.1)
	mat.set_shader_parameter("sway_speed", 1.4)
	mat.set_shader_parameter("sway_amplitude", 0.025)
	mat.set_shader_parameter("pulse_amplitude", 0.08)
	mat.set_shader_parameter("bay_uv_rect", Vector4(0.08, 0.08, 0.84, 0.64))
	mat.set_shader_parameter("sill_uv_rect", Vector4(0.02, 0.70, 0.96, 0.30))
	mat.set_shader_parameter("power_save", true)
	assert_almost_eq(float(mat.get_shader_parameter("glow_intensity")), 1.1, 0.001)
	var bay_rect: Variant = mat.get_shader_parameter("bay_uv_rect")
	assert_true(bay_rect is Vector4, "bay_uv_rect on warm_lamp_glow should round-trip as Vector4")
	var bay_v4: Vector4 = bay_rect as Vector4
	assert_almost_eq(bay_v4.x, 0.08, 0.001)
	assert_almost_eq(bay_v4.z, 0.84, 0.001)
	var sill_rect: Variant = mat.get_shader_parameter("sill_uv_rect")
	assert_true(sill_rect is Vector4, "sill_uv_rect on warm_lamp_glow should round-trip as Vector4")
	var sill_v4: Vector4 = sill_rect as Vector4
	assert_almost_eq(sill_v4.y, 0.70, 0.001)
	assert_almost_eq(sill_v4.w, 0.30, 0.001)
	assert_true(bool(mat.get_shader_parameter("power_save")))

	assert_true(shader.code.contains("render_mode blend_add;"))
	assert_true(shader.code.contains("bay_uv_rect"))
	assert_true(shader.code.contains("sill_uv_rect"))
	assert_true(shader.code.contains("inside_bay"))
	assert_true(shader.code.contains("inside_sill"))
	assert_true(shader.code.contains("vec4(0.0)"))
	assert_true(shader.code.contains("if (power_save)"))
