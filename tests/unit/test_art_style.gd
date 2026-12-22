extends GutTest


func test_snap_moves_every_pixel_to_the_world_palette_and_keeps_alpha() -> void:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.52, 0.31, 0.24, 0.5))
	var out := ArtStyle.snap(img)
	var c := out.get_pixel(1, 1)
	assert_true(ArtStyle.WORLD.any(func(p: Color) -> bool: return p.is_equal_approx(Color(c.r, c.g, c.b))), "a palette colour")
	assert_almost_eq(c.a, 0.5, 0.01)


func test_cash_flash_grows_with_the_take_within_bounds() -> void:
	assert_almost_eq(ArtStyle.flash_for(1), ArtStyle.FLASH_MIN, 0.001)
	assert_lt(ArtStyle.flash_for(50), ArtStyle.flash_for(5000))
	assert_almost_eq(ArtStyle.flash_for(int(ArtStyle.FLASH_FULL_AT) * 10), 1.0, 0.001)


func test_stylize_turns_lit_materials_toon_and_leaves_glass_alone() -> void:
	var wall := StandardMaterial3D.new()
	wall.normal_enabled = true
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ArtStyle.stylize_material(wall, false)
	ArtStyle.stylize_material(glass, false)
	assert_eq(wall.diffuse_mode, BaseMaterial3D.DIFFUSE_TOON)
	assert_false(wall.normal_enabled)
	assert_eq(glass.diffuse_mode, BaseMaterial3D.DIFFUSE_BURLEY)


func test_the_print_follows_rank_and_flashes_on_cash_in() -> void:
	var cash := [100]
	var p := ArtStyle.print_pass(func() -> Variant: return "downtown", func() -> int: return ArtStyle.TOP_RANK,
		func() -> int: return cash[0])
	add_child_autofree(p)
	p._process(0.1)
	cash[0] = 5100
	p._process(0.1)
	var mat := (p.mesh as QuadMesh).material as ShaderMaterial
	assert_gt(float(mat.get_shader_parameter("flash")), ArtStyle.FLASH_MIN)
	for i in 300:
		p._process(0.1)
	assert_almost_eq(float(mat.get_shader_parameter("flash")), 0.0, 0.001)
	assert_almost_eq(float(mat.get_shader_parameter("keep_dull")), ArtStyle.KEEP_AT_TOP, 0.01)
	var note: Color = mat.get_shader_parameter("note")
	var gold: Color = ArtStyle.DENOMINATIONS.downtown
	assert_almost_eq(Vector3(note.r, note.g, note.b).distance_to(Vector3(gold.r, gold.g, gold.b)), 0.0, 0.01)


func test_creases_switch_the_normal_buffer_on_and_off() -> void:
	if ArtStyle.REALISTIC:
		pass_test("the print pass compiles no shader in the realistic look")
		return
	var p := ArtStyle.print_pass(Callable(), Callable(), Callable())
	add_child_autofree(p)
	var mat := (p.mesh as QuadMesh).material as ShaderMaterial
	assert_true(mat.shader.code.contains("#define CREASES"))
	p.set_creases(false)
	assert_false(mat.shader.code.contains("hint_normal_roughness_texture") and mat.shader.code.contains("#define CREASES"))
	assert_true(mat.shader.get_shader_uniform_list().all(func(u: Dictionary) -> bool: return u.name != "normal_tex"))


func test_glint_covers_every_mesh_of_a_car() -> void:
	if ArtStyle.REALISTIC:
		pass_test("no glint in the realistic look")
		return
	var car := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	var wheel := MeshInstance3D.new()
	wheel.mesh = CylinderMesh.new()
	body.add_child(wheel)
	car.add_child(body)
	ArtStyle.glint(car)
	var shell: MeshInstance3D = body.get_node("Glint")
	assert_eq(shell.mesh, body.mesh)
	assert_eq((wheel.get_node("Glint") as MeshInstance3D).material_override, shell.material_override)
	car.free()


func test_wanted_raises_the_siren_edge_and_it_fades_after() -> void:
	var stars := [2]
	var p := ArtStyle.print_pass(Callable(), Callable(), Callable(), Callable(), func() -> float: return stars[0] / 2.0)
	add_child_autofree(p)
	var mat := (p.mesh as QuadMesh).material as ShaderMaterial
	for i in 20:
		p._process(0.1)
	assert_almost_eq(float(mat.get_shader_parameter("heat")), 1.0, 0.001)
	stars[0] = 0
	for i in 20:
		p._process(0.1)
	assert_almost_eq(float(mat.get_shader_parameter("heat")), 0.0, 0.001)
