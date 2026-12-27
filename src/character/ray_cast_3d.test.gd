class_name CharacterRayCastTest
extends GdUnitTestSuite


func test_highlight_sets_and_clears_shader_intensity() -> void:
	var ray_cast: CharacterRayCast = auto_free(CharacterRayCast.new())
	var mesh: MeshInstance3D = auto_free(MeshInstance3D.new())
	mesh.mesh = BoxMesh.new()
	var shader: Shader = Shader.new()
	shader.code = "shader_type spatial; uniform float intensity = 0.0; void fragment() { ALBEDO = vec3(intensity); }"
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	mesh.mesh.material = material

	ray_cast._set_highlight(mesh, 0.75)
	assert_float(material.get_shader_parameter("intensity")).is_equal_approx(0.75, 0.0001)
	assert_bool(mesh.visible).is_true()

	ray_cast.set("last_target", mesh)
	ray_cast._clear_highlight()
	assert_float(material.get_shader_parameter("intensity")).is_equal_approx(0.0, 0.0001)
	assert_bool(mesh.visible).is_false()
	assert_that(ray_cast.get("last_target")).is_null()


func test_raycast_deactivation_disables_query_and_clears_target() -> void:
	var ray_cast: CharacterRayCast = auto_free(CharacterRayCast.new())
	var mesh: MeshInstance3D = auto_free(MeshInstance3D.new())
	mesh.mesh = BoxMesh.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = "shader_type spatial; uniform float intensity = 1.0; void fragment() { ALBEDO = vec3(intensity); }"
	mesh.mesh.material = material
	ray_cast.set("last_target", mesh)

	ray_cast.set_raycast_active(false)

	assert_bool(ray_cast.enabled).is_false()
	assert_bool(ray_cast.is_processing()).is_false()
	assert_that(ray_cast.get("last_target")).is_null()
	assert_float(material.get_shader_parameter("intensity")).is_equal_approx(0.0, 0.0001)