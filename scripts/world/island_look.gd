class_name IslandLook
extends RefCounted
## How the island (WorldMap) looks past what the engine builds:
##  - the sea: one surface at WorldMap.SEA_LEVEL out to the horizon, and flood volumes over the open
##    water so a car driven off the quay sinks (WaterArea, as the engine's rivers);
##  - the land's colour by region: sand along the beaches, ochre in the Red Flats, pale rock up the
##    Spire, a darker floor under the woods, ash and glowing lava on Ember Isle's volcano (a shader over
##    the engine's terrain, fed a biome map);
##  - the far land: the whole island as one coarse mesh per cell, shown where the streamer has no
##    terrain built, so the Spire and the hills stand on the horizon from anywhere.

## Out past the map the sea runs on this far for the horizon.
const HORIZON := 6000.0
const SEA_COLOUR := Color("4f7f86")
## Flood volumes cover sea this far out from the coast and beyond (m).
const FLOOD_FROM := 12.0
const FLOOD_CELL := 128.0
## Far land: posts this far apart, sunk a little so built terrain always wins where both show.
const FAR_STEP := 32.0
const FAR_SINK := 1.5
## Where a built cell meets a far chunk the cell's 4 m posts and the chunk's 32 m ones part on steep
## ground, and the sea shows through the gap: a wall along that border, from one edge to the other, posts
## WALL_STEP apart, reaching WALL_OVERLAP past the lower, closes it.
const WALL_STEP := 8.0
const WALL_OVERLAP := 0.5
## Biome map pixels (m).
const BIOME_PX := 32.0
## Far land chunks made per frame after start (each ~10 ms on a slow CPU).
const FAR_PER_FRAME := 1
## Land colours.
const SAND := Color("d8c39a")
const OCHRE := Color("c49a5a")
const PALE_ROCK := Color("b8b3a4")
const GRASS_FAR := Color("6f8f55")
const FOREST_FAR := Color("3f5e3c")
const ASH := Color("4a3d38")
const LAVA := Color("e8552c")
## The biome map's alpha: up to ASH_ALPHA is ash, above it lava.
const ASH_ALPHA := 0.5

const _LAND_SHADER := "shader_type spatial;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform float grass_brightness = 0.35;
uniform float furrow_per_uv = 5.0;
// R: dry ochre ground, G: where the shore may be sand, B: woodland floor, A: ash (to 0.5) and lava (above).
uniform sampler2D biome : filter_linear, repeat_disable;
uniform vec2 map_size;
uniform float sea_level;
uniform vec3 sand : source_color;
uniform vec3 ochre : source_color;
uniform vec3 pale_rock : source_color;
uniform vec3 ash : source_color;
uniform vec3 lava : source_color;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 tex = texture(grass, UV).rgb;
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float grain = dot(tex, vec3(0.3, 0.59, 0.11)) / grass_brightness;
	float rows = UV.y * furrow_per_uv;
	float furrow = (0.5 + 0.5 * sin(rows * 6.2832)) * clamp(1.5 - fwidth(rows) * 3.0, 0.0, 1.0);
	vec3 field = tint * mix(1.0, grain, 0.5) * (1.0 - 0.2 * furrow);
	vec3 col = mix(field, tex * tint, COLOR.a);
	vec4 b = texture(biome, world.xz / map_size);
	float soft = mix(1.0, grain, 0.35);
	// Only where the grass shows (fields keep their crop): the rock and soil on slopes stay.
	float green = COLOR.a * smoothstep(0.85, 0.97, COLOR.g);
	col = mix(col, pow(ochre, vec3(2.2)) * soft * (0.85 + 0.15 * tint.r), b.r * green);
	col = mix(col, mix(col, pow(pale_rock, vec3(2.2)) * soft, 0.75), smoothstep(105.0, 150.0, world.y));
	col = mix(col, col * vec3(0.72, 0.8, 0.68), b.b * green);
	// Meadows in patches a hundred metres across: some sun-dried, some lush, so open grass isn't one green.
	float patch = sin(world.x * 0.021 + 2.0 * sin(world.z * 0.017)) * sin(world.z * 0.019 + 2.0 * sin(world.x * 0.013));
	col = mix(col, col * vec3(1.15, 1.06, 0.78), green * (1.0 - b.r) * 0.6 * smoothstep(0.0, 0.8, patch));
	col = mix(col, col * vec3(0.82, 0.95, 0.84), green * 0.5 * smoothstep(0.0, 0.8, -patch));
	float shore = (1.0 - smoothstep(sea_level + 1.5, sea_level + 4.0, world.y)) * b.g;
	col = mix(col, pow(sand, vec3(2.2)) * soft, shore);
	float ashen = smoothstep(0.05, 0.45, b.a);
	float molten = smoothstep(0.65, 0.95, b.a);
	col = mix(col, pow(ash, vec3(2.2)) * soft, ashen);
	col = mix(col, pow(lava, vec3(2.2)), molten);
	ALBEDO = col;
	EMISSION = pow(lava, vec3(2.2)) * molten * 1.5;
	ROUGHNESS = 0.9;
}
"

static var _land: ShaderMaterial
static var _biome: Image


## Adds the sea and the far land under `parent`; the far land hides cell by cell as `streamer` builds.
static func add(parent: Node3D, layout: EstateLayout, streamer: WorldStreamer) -> void:
	parent.add_child(sea(layout))
	parent.add_child(far_land(layout, streamer))
	parent.add_child(landmarks(layout))
	if streamer != null:
		IslandScatter.stream(parent, layout, streamer)


## The island's landmarks and one-off pieces, always loaded: seen from across the map.
static func landmarks(layout: EstateLayout) -> Node3D:
	var root := Node3D.new()
	root.name = "Landmarks"
	for spec: Dictionary in WorldMap.landmarks(layout):
		root.add_child(IslandProps.build(spec) if spec.kind in IslandProps.KINDS else Landmarks.build(spec))
	return root


## Swaps the engine's terrain material for the island's on a terrain chunk's meshes (node_added).
static func dress(node: Node) -> void:
	if node is MeshInstance3D and node.get_parent() != null and node.get_parent().name.begins_with("Terrain_"):
		(node as MeshInstance3D).material_override = land_material()


static func dress_tree(root: Node) -> void:
	dress(root)
	for child in root.get_children():
		dress_tree(child)


static func land_material() -> ShaderMaterial:
	if _land == null:
		var shader := Shader.new()
		shader.code = _LAND_SHADER
		var engine := TerrainBuilder.material()
		_land = ShaderMaterial.new()
		_land.shader = shader
		for param: StringName in [&"grass", &"grass_brightness", &"furrow_per_uv"]:
			_land.set_shader_parameter(param, engine.get_shader_parameter(param))
		_land.set_shader_parameter(&"biome", ImageTexture.create_from_image(biome()))
		_land.set_shader_parameter(&"map_size", WorldMap.SIZE)
		_land.set_shader_parameter(&"sea_level", WorldMap.SEA_LEVEL)
		_land.set_shader_parameter(&"sand", SAND)
		_land.set_shader_parameter(&"ochre", OCHRE)
		_land.set_shader_parameter(&"pale_rock", PALE_ROCK)
		_land.set_shader_parameter(&"ash", ASH)
		_land.set_shader_parameter(&"lava", LAVA)
	return _land


## biome_image(), made once: the land's shader and the scatter both read it.
static func biome() -> Image:
	if _biome == null:
		_biome = biome_image()
	return _biome


## The biome map over the island, BIOME_PX a pixel: R dry ground, G sandy shore, B woodland, A ash and lava.
static var _wood_layout: EstateLayout
static var _wood_cells := {}


static func biome_image() -> Image:
	var n := int(WorldMap.SIZE.x / BIOME_PX)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var layout := District.layout()
	for y in n:
		for x in n:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * BIOME_PX
			var a := maxf(WorldMap.ash(p) * ASH_ALPHA, lerpf(ASH_ALPHA, 1.0, WorldMap.lava(p)) if WorldMap.lava(p) > 0.0 else 0.0)
			img.set_pixel(x, y, Color(WorldMap.dryness(p), WorldMap.sandiness(p), _woodland(layout, p), a))
	return img


## 1 where `p` and the ground 8 m round it are wood (so the tint stays inside the treeline), else 0.
static func _woodland(layout: EstateLayout, p: Vector2) -> float:
	if _wood_layout != layout:
		_wood_layout = layout
		_wood_cells.clear()
		for f: Dictionary in layout.forests:
			var r: Rect2 = f.rect
			for y in range(floori(r.position.y / IslandPlaces.WOOD_CELL), ceili(r.end.y / IslandPlaces.WOOD_CELL)):
				for x in range(floori(r.position.x / IslandPlaces.WOOD_CELL), ceili(r.end.x / IslandPlaces.WOOD_CELL)):
					if r.has_point((Vector2(x, y) + Vector2(0.5, 0.5)) * IslandPlaces.WOOD_CELL):
						_wood_cells[Vector2i(x, y)] = true
	for off: Vector2 in [Vector2(8, 8), Vector2(-8, 8), Vector2(8, -8), Vector2(-8, -8)]:
		if not _wood_cells.has(Vector2i(((p + off) / IslandPlaces.WOOD_CELL).floor())):
			return 0.0
	return 1.0


static func sea(layout: EstateLayout) -> Node3D:
	var root := Node3D.new()
	root.name = "Sea"
	var plane := PlaneMesh.new()
	plane.size = WorldMap.SIZE + Vector2(HORIZON, HORIZON) * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SEA_COLOUR
	mat.roughness = 0.25
	mat.metallic_specular = 0.6
	plane.material = mat
	var surface := MeshInstance3D.new()
	surface.name = "Surface"
	surface.mesh = plane
	surface.position = Vector3(WorldMap.SIZE.x / 2.0, WorldMap.SEA_LEVEL, WorldMap.SIZE.y / 2.0)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(surface)
	var area := WaterArea.new()
	area.name = "Flood"
	area.level = WorldMap.SEA_LEVEL
	var t := WorldMap.terrain()
	var cells := int(WorldMap.SIZE.x / FLOOD_CELL)
	for row in cells:
		var run_from := -1
		for col in cells + 1:
			var open := col < cells and _all_sea(t, Rect2(Vector2(col, row) * FLOOD_CELL, Vector2.ONE * FLOOD_CELL))
			if open and run_from < 0:
				run_from = col
			elif not open and run_from >= 0:
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3((col - run_from) * FLOOD_CELL, 14.0, FLOOD_CELL)
				shape.shape = box
				shape.position = Vector3((run_from + col) / 2.0 * FLOOD_CELL, WorldMap.SEA_LEVEL - 6.8, (row + 0.5) * FLOOD_CELL)
				area.add_child(shape)
				run_from = -1
	root.add_child(area)
	return root


static func _all_sea(t: IslandTerrain, r: Rect2) -> bool:
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.get_center()]:
		if t.coast_distance(corner) > -FLOOD_FROM:
			return false
	return true


## The island as coarse chunks, one per streaming cell, each hidden while that cell's own terrain is
## built. With a streamer the chunks are made a few a frame after start (FAR_PER_FRAME), not all at once.
static func far_land(layout: EstateLayout, streamer: WorldStreamer) -> Node3D:
	var root := Node3D.new()
	root.name = "FarLand"
	var t := WorldMap.terrain()
	var cells := Vector2i(WorldMap.SIZE / WorldCells.SIZE)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	var todo: Array[Vector2i] = []
	for cy in cells.y:
		for cx in cells.x:
			if not _all_sea(t, Rect2(Vector2(cx, cy) * WorldCells.SIZE, Vector2.ONE * WorldCells.SIZE)):
				todo.append(Vector2i(cx, cy))
	if streamer == null:
		for cell in todo:
			root.add_child(_far_chunk(layout, t, cell, mat))
		return root
	var chunks := {}
	var loaded := {}
	# Border walls by Vector3i(cell x, cell y, 0 for its east edge or 1 for its south edge).
	var walls := {}
	streamer.cell_loaded.connect(func(cell: Vector2i) -> void:
		loaded[cell] = true
		if chunks.has(cell): chunks[cell].visible = false
		_show_walls(walls, loaded, cell))
	streamer.cell_unloaded.connect(func(cell: Vector2i) -> void:
		loaded.erase(cell)
		if chunks.has(cell): chunks[cell].visible = true
		_show_walls(walls, loaded, cell))
	root.ready.connect(func() -> void: _build_far(root, layout, t, todo, mat, chunks, loaded, walls), CONNECT_ONE_SHOT)
	return root


static func _build_far(root: Node3D, layout: EstateLayout, t: IslandTerrain, todo: Array[Vector2i], mat: Material, chunks: Dictionary, loaded: Dictionary, walls: Dictionary) -> void:
	var land := {}
	for cell in todo:
		land[cell] = true
	var wall_mat := mat.duplicate() as StandardMaterial3D
	wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var k := 0
	for cell in todo:
		if not is_instance_valid(root):
			return
		var mi := _far_chunk(layout, t, cell, mat)
		mi.visible = not loaded.has(cell)
		root.add_child(mi)
		chunks[cell] = mi
		for side in 2:
			var next := cell + (Vector2i(1, 0) if side == 0 else Vector2i(0, 1))
			if land.has(next):
				var wall := _far_wall(layout, t, cell, side, wall_mat)
				wall.visible = loaded.has(cell) != loaded.has(next)
				root.add_child(wall)
				walls[Vector3i(cell.x, cell.y, side)] = wall
		k += 1
		if k % FAR_PER_FRAME == 0:
			await root.get_tree().process_frame


static func _far_chunk(layout: EstateLayout, t: IslandTerrain, cell: Vector2i, mat: Material) -> MeshInstance3D:
	var per := int(WorldCells.SIZE / FAR_STEP)
	var origin := Vector2(cell) * WorldCells.SIZE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in per:
		for i in per:
			var quad: Array[Vector3] = []
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var p := origin + Vector2(i + k.x, j + k.y) * FAR_STEP
				quad.append(Vector3(p.x, _far_height(layout, t, p), p.y))
			var colour := _far_colour(layout, t, Vector2(quad[0].x + quad[2].x, quad[0].z + quad[2].z) / 2.0, quad)
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(colour)
				st.add_vertex(quad[v])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Far_%d_%d" % [cell.x, cell.y]
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Shows each border wall of `cell` where one side of it is built and the other is far land.
static func _show_walls(walls: Dictionary, loaded: Dictionary, cell: Vector2i) -> void:
	for key: Vector3i in [Vector3i(cell.x, cell.y, 0), Vector3i(cell.x, cell.y, 1), Vector3i(cell.x - 1, cell.y, 0), Vector3i(cell.x, cell.y - 1, 1)]:
		if walls.has(key):
			var a := Vector2i(key.x, key.y)
			var b := a + (Vector2i(1, 0) if key.z == 0 else Vector2i(0, 1))
			walls[key].visible = loaded.has(a) != loaded.has(b)


## The wall along `cell`'s east (`side` 0) or south (1) edge: between the far chunk's edge, straight
## from post to post, and the ground as a built cell draws it.
static func _far_wall(layout: EstateLayout, t: IslandTerrain, cell: Vector2i, side: int, mat: Material) -> MeshInstance3D:
	var along := Vector2(0, 1) if side == 0 else Vector2(1, 0)
	var start := (Vector2(cell) + (Vector2(1, 0) if side == 0 else Vector2(0, 1))) * WorldCells.SIZE
	var coarse := PackedFloat32Array()
	for k in int(WorldCells.SIZE / FAR_STEP) + 1:
		coarse.append(_far_height(layout, t, start + along * k * FAR_STEP))
	var tops := PackedVector3Array()
	var bottoms := PackedVector3Array()
	for i in int(WorldCells.SIZE / WALL_STEP) + 1:
		var s := i * WALL_STEP
		var p := start + along * s
		var k := mini(int(s / FAR_STEP), coarse.size() - 2)
		var far := lerpf(coarse[k], coarse[k + 1], s / FAR_STEP - k)
		var near := t.rough_height_at(p)
		tops.append(Vector3(p.x, maxf(far, near), p.y))
		bottoms.append(Vector3(p.x, minf(far, near) - WALL_OVERLAP, p.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in tops.size() - 1:
		var quad: Array[Vector3] = [tops[i], tops[i + 1], bottoms[i + 1], bottoms[i]]
		var colour := _far_colour(layout, t, Vector2(tops[i].x, tops[i].z), quad)
		for v: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(colour)
			st.add_vertex(quad[v])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Wall_%d_%d_%d" % [cell.x, cell.y, side]
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _far_height(layout: EstateLayout, t: IslandTerrain, p: Vector2) -> float:
	var h := t._ground(p, true)
	var level := t.water_level_at(p)
	if not is_nan(level):
		h = minf(h, level - 2.0)
	return h - FAR_SINK


static func _far_colour(layout: EstateLayout, t: IslandTerrain, p: Vector2, quad: Array[Vector3]) -> Color:
	var h := (quad[0].y + quad[1].y + quad[2].y + quad[3].y) / 4.0 + FAR_SINK
	var slope := absf(quad[0].y - quad[2].y) / (FAR_STEP * 1.41)
	var c := GRASS_FAR.lerp(OCHRE, WorldMap.dryness(p))
	if _woodland(layout, p) > 0.0:
		c = FOREST_FAR
	c = c.lerp(Color("8a7a62"), smoothstep(0.35, 0.8, slope))
	c = c.lerp(PALE_ROCK, smoothstep(105.0, 150.0, h))
	c = c.lerp(ASH, WorldMap.ash(p))
	c = c.lerp(LAVA, WorldMap.lava(p))
	if h < WorldMap.SEA_LEVEL + 3.0 and WorldMap.sandiness(p) > 0.5:
		c = SAND
	return c
