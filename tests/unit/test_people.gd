extends GutTest
## The generated people must fit the engine's body: its bones, and feet where BodyMesh
## expects the soles (BodyParts.ANKLE_HEIGHT under the ankle).


func after_each() -> void:
	BodyMesh.use_people([])


func test_every_person_builds_on_the_engine_skeleton_with_feet_on_the_ground() -> void:
	for scene in Main.PEOPLE:
		BodyMesh.use_people([scene])
		var body := BodyMesh.build(0)
		assert_not_null(body, scene.resource_path)
		if body == null:
			continue
		add_child_autofree(body)
		var meshes := body.skeleton.find_children("*", "MeshInstance3D", false, false)
		assert_gt(meshes.size(), 3, "%s has body, eyes, hair and clothes" % scene.resource_path)
		for foot: int in [BodyParts.Bone.L_FOOT, BodyParts.Bone.R_FOOT]:
			var ankle := body.skeleton.get_bone_global_rest(foot).origin.y
			assert_almost_eq(ankle, BodyParts.ANKLE_HEIGHT, 0.03, "%s ankle height" % scene.resource_path)
