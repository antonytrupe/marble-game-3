class_name TerrainMeshTest
extends GdUnitTestSuite


func test_ready_generates_seeded_mesh_and_collision_shape() -> void:
	var game_root: Node = auto_free(Node.new())
	game_root.name = "Game"
	var world: World = auto_free(mock(World))
	world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		var child: Node3D = Node3D.new()
		child.name = child_name
		world.add_child(child)
		child.owner = world
		if child_name != "Items":
			child.unique_name_in_owner = true
	var navigation_region: NavigationRegion3D = NavigationRegion3D.new()
	navigation_region.name = "NavigationRegion3D"
	navigation_region.navigation_mesh = NavigationMesh.new()
	navigation_region.unique_name_in_owner = true
	world.add_child(navigation_region)
	navigation_region.owner = world
	var terrain: MeshInstance3D = auto_free(MeshInstance3D.new())
	terrain.set_script(load("res://src/world/mesh_instance_3d.gd"))
	terrain.size = 2
	terrain.noise_seed = 31
	world.add_child(terrain)
	terrain.owner = world
	game_root.add_child(world)
	get_tree().root.add_child(game_root)

	var mesh: ArrayMesh = terrain.mesh
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var expected_noise: FastNoiseLite = FastNoiseLite.new()
	expected_noise.seed = 31
	expected_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	expected_noise.fractal_octaves = 3
	expected_noise.domain_warp_fractal_lacunarity = 6.0
	var expected_height: float = abs(expected_noise.get_noise_2d(0, 0)) * 32.0 - 10.0

	assert_int(vertices.size()).is_equal(9)
	assert_int(indices.size()).is_equal(24)
	assert_int(colors.size()).is_equal(9)
	assert_float(vertices[0].y).is_equal_approx(expected_height, 0.0001)
	assert_that(colors[0]).is_equal(Color(0.0, 0.4, 0.0, 1.0))
	assert_bool(terrain.material_override.vertex_color_use_as_albedo).is_true()
	assert_that(terrain.position).is_equal(Vector3(-1.0, 0.0, -1.0))

	await get_tree().process_frame
	var static_body: StaticBody3D = navigation_region.get_child(0)
	var collision: CollisionShape3D = static_body.get_child(0)
	assert_object(collision.shape).is_instanceof(ConcavePolygonShape3D)