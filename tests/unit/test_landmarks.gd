extends GutTest

const AT := Vector3(40, 12, -25)
const YAW := 0.7
## Triangle budget per kind: cheap enough to stay loaded all the time.
const BUDGET := {&"ferris_wheel": 6000, &"dam": 6000}


func _spec(kind: StringName, extra := {}) -> Dictionary:
	var spec := {kind = kind, at = AT, yaw = YAW, seed = 3}
	spec.merge(extra)
	return spec


func _triangles(root: Node) -> int:
	var total := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		total += mi.mesh.get_faces().size() / 3
	return total


func _world_shapes(root: Node) -> int:
	var count := 0
	for shape: CollisionShape3D in root.find_children("*", "CollisionShape3D", true, false):
		var body := shape.get_parent() as CollisionObject3D
		if body != null and body.collision_layer & Layers.WORLD and body.collision_mask == 0:
			count += 1
	return count


func test_every_kind_builds_in_place_with_colliders_within_budget() -> void:
	for kind: StringName in Landmarks.KINDS:
		var node := Landmarks.build(_spec(kind))
		assert_not_null(node, String(kind))
		if node == null:
			continue
		add_child_autofree(node)
		assert_eq(String(node.name), String(kind).to_pascal_case())
		assert_almost_eq(node.global_position, AT, Vector3.ONE * 0.001, "%s at its base" % kind)
		assert_almost_eq(node.rotation.y, YAW, 0.001, "%s turned by yaw" % kind)
		assert_gt(_world_shapes(node), 0, "%s collides on WORLD" % kind)
		var tris := _triangles(node)
		assert_gt(tris, 0, String(kind))
		assert_lt(tris, BUDGET.get(kind, 3000), "%s has %d triangles" % [kind, tris])


func test_repeats_share_their_meshes() -> void:
	var a := Landmarks.build(_spec(&"wind_turbine"))
	var b := Landmarks.build(_spec(&"wind_turbine", {at = Vector3(90, 0, 0)}))
	add_child_autofree(a)
	add_child_autofree(b)
	assert_same((a.get_node("Mesh") as MeshInstance3D).mesh, (b.get_node("Mesh") as MeshInstance3D).mesh)


func test_turbine_rotor_turns() -> void:
	var turbine := Landmarks.build(_spec(&"wind_turbine"))
	add_child_autofree(turbine)
	var rotor := turbine.get_node("Rotor") as Node3D
	var before := rotor.basis
	turbine.get_node("Spin")._process(1.0)
	assert_false(rotor.basis.is_equal_approx(before))


func test_ferris_wheel_turns_and_gondolas_stay_upright() -> void:
	var wheel := Landmarks.build(_spec(&"ferris_wheel"))
	add_child_autofree(wheel)
	var gondola := wheel.get_node("Gondola0") as Node3D
	var before := gondola.position
	var angle: float = (wheel.get_node("Wheel") as Node3D).rotation.z
	wheel.get_node("Turn")._process(5.0)
	assert_ne((wheel.get_node("Wheel") as Node3D).rotation.z, angle)
	assert_gt(gondola.position.distance_to(before), 0.5)
	assert_true(gondola.basis.is_equal_approx(Basis()), "gondola hangs level")


func test_aviation_lights_blink() -> void:
	var mast := Landmarks.build(_spec(&"mast"))
	add_child_autofree(mast)
	var blink := mast.get_node("Blink")
	var mat := Landmarks.material(&"blink")
	blink._process(0.0)
	var energy := mat.emission_energy_multiplier
	blink._process(1.0)
	assert_ne(mat.emission_energy_multiplier, energy)


func test_lighthouse_beam_boat_and_steam_move() -> void:
	var lighthouse := Landmarks.build(_spec(&"lighthouse"))
	add_child_autofree(lighthouse)
	var beam := lighthouse.get_node("Beam") as Node3D
	var turned := beam.basis
	lighthouse.get_node("Spin")._process(1.0)
	assert_false(beam.basis.is_equal_approx(turned), "beam sweeps")
	var boat := Landmarks.build(_spec(&"boat"))
	add_child_autofree(boat)
	var hull := boat.get_node("Hull") as Node3D
	var rest := hull.transform
	boat.get_node("Bob")._process(0.7)
	assert_false(hull.transform.is_equal_approx(rest), "boat bobs")
	assert_lt(hull.position.y, 0.5)
	var tower := Landmarks.build(_spec(&"cooling_tower"))
	add_child_autofree(tower)
	var steam := tower.get_node("Steam") as Node3D
	var blob := steam.get_child(0) as Node3D
	var at := blob.position
	steam._process(2.0)
	assert_ne(blob.position, at, "steam drifts")
	assert_gt(blob.position.y, 50.0, "over the rim")


func test_pier_head_centre_is_length_out_at_deck_height() -> void:
	var spec := _spec(&"pier", {length = 150.0, deck = 4.0})
	var centre := Landmarks.pier_head_centre(spec)
	var expected := AT + Vector3(0, 0, -150.0).rotated(Vector3.UP, YAW) + Vector3(0, 4.0, 0)
	assert_almost_eq(centre, expected, Vector3.ONE * 0.001)
	var pier := Landmarks.build(spec)
	add_child_autofree(pier)
	# A ray straight down onto the head lands on its deck.
	var space := pier.get_world_3d().direct_space_state
	await wait_physics_frames(2)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(centre + Vector3.UP * 5.0, centre - Vector3.UP * 5.0, Layers.WORLD))
	assert_false(hit.is_empty(), "the head is solid")
	if not hit.is_empty():
		assert_almost_eq(float(hit.position.y), centre.y, 0.01)


func test_dam_crest_is_flat_at_its_height() -> void:
	var dam := Landmarks.build(_spec(&"dam", {yaw = 0.0, height = 60.0, thickness_top = 8.0}))
	add_child_autofree(dam)
	var aabb := (dam.get_node("Mesh") as MeshInstance3D).mesh.get_aabb()
	assert_almost_eq(aabb.end.y, 60.0, 0.001)
	assert_almost_eq(aabb.position.y, Landmarks.DAM_FOOT, 0.001)
	assert_almost_eq(aabb.position.z, 0.0, 0.001, "upstream face at z = 0")
