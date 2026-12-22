class_name RealGround
extends RefCounted
## The test map's open ground in the realistic look: a photographed lawn (CC0, ambientCG Grass004) over the
## engine's terrain, read at two scales so its tiling does not show, and drifting between lusher and drier
## green over a couple of hundred metres, as real grass does. Put on each terrain chunk as it streams in.

const COLOUR := "res://assets/real/ground/grass_color.jpg"
const NORMAL := "res://assets/real/ground/grass_normal.jpg"
## The photo covers this many metres.
const TILE := 2.5

## Paved ground by district: stone slabs downtown, cobbles in the old town, concrete at the docks.
const SLABS := ["res://assets/real/ground/pavement_color.jpg", "res://assets/real/ground/pavement_normal.jpg"]
const COBBLES := ["res://assets/real/ground/cobbles_color.jpg", "res://assets/real/ground/cobbles_normal.jpg"]
const CONCRETE := ["res://assets/real/tex/Concrete047A_1K-JPG_Color.jpg", "res://assets/real/tex/Concrete047A_1K-JPG_NormalGL.jpg"]

const _SHADER := "shader_type spatial;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slabs : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slabs_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobbles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobbles_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D drift : filter_linear, repeat_enable;
// R downtown, G old town, B docks, over zone_rect (x, z, width, depth) of the world.
uniform sampler2D zones : filter_linear;
uniform vec4 zone_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tile = 2.5;
// 0 dry .. 1 soaked (Wetness): lawn darkens, paving darkens and takes a glossy film.
uniform float wet = 0.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// The engine's terrain UV is a quarter of a metre per unit.
	vec2 m = UV * 4.0;
	vec2 a = m / tile;
	vec2 b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * m / (tile * 3.7);
	float k = texture(drift, m / 37.0).r;
	vec3 grass = mix(texture(albedo, a).rgb, texture(albedo, b).rgb, 0.35 + 0.3 * k);
	float d = texture(drift, m / 230.0).r;
	vec3 dry = vec3(1.04, 0.97, 0.78);
	vec3 lush = vec3(0.78, 0.95, 0.86);
	vec3 lawn = grass * mix(lush, dry, smoothstep(0.3, 0.75, d)) * 0.78;
	vec3 nrm = texture(normal_map, a).rgb;
	// The paving's edge frays with the drift noise, so a district's ground does not end on a grid line.
	vec4 z = texture(zones, (world.xz - zone_rect.xy) / zone_rect.zw);
	float fray = (texture(drift, world.xz / 23.0).r - 0.5) * 0.5;
	float w_slab = smoothstep(0.45, 0.65, z.r + fray);
	// The old town is cobbled only in patches, its yards and slopes left to grass.
	float w_cob = smoothstep(0.45, 0.65, z.g + fray) * smoothstep(0.42, 0.58, texture(drift, world.xz / 61.0).r);
	float w_con = smoothstep(0.45, 0.65, z.b + fray);
	vec2 ws = world.xz / 3.0;
	vec2 wc = world.xz / 2.2;
	vec2 wk = world.xz / 4.0;
	vec3 col = lawn;
	vec3 sl = texture(slabs, ws).rgb;
	col = mix(col, mix(vec3(dot(sl, vec3(0.3, 0.59, 0.11))), sl, 0.35) * 0.62, w_slab);
	nrm = mix(nrm, texture(slabs_n, ws).rgb, w_slab);
	col = mix(col, texture(cobbles, wc).rgb * vec3(0.62, 0.62, 0.66), w_cob);
	nrm = mix(nrm, texture(cobbles_n, wc).rgb, w_cob);
	vec3 ck = texture(concrete, wk).rgb;
	col = mix(col, mix(vec3(dot(ck, vec3(0.3, 0.59, 0.11))), ck, 0.25) * 0.5, w_con);
	nrm = mix(nrm, texture(concrete_n, wk).rgb, w_con);
	float paved = max(w_slab, max(w_cob, w_con));
	ALBEDO = col * (1.0 - wet * mix(0.22, 0.35, paved));
	NORMAL_MAP = nrm;
	ROUGHNESS = mix(mix(0.95, 0.85, paved), mix(0.8, 0.35, paved), wet);
}
"

## Metres one copy of the pavement photo covers.
const PAVEMENT_SPAN := 2.0

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		var shader := Shader.new()
		shader.code = _SHADER
		# The engine's own terrain material, every chunk near and far shares it: re-shaded, not replaced.
		_material = TerrainBuilder.material()
		_material.shader = shader
		_material.set_shader_parameter(&"albedo", _texture(COLOUR))
		_material.set_shader_parameter(&"normal_map", _texture(NORMAL))
		var noise := FastNoiseLite.new()
		noise.frequency = 0.02
		noise.fractal_octaves = 3
		var drift := NoiseTexture2D.new()
		drift.width = 256
		drift.height = 256
		drift.seamless = true
		drift.noise = noise
		_material.set_shader_parameter(&"drift", drift)
		_material.set_shader_parameter(&"tile", TILE)
		for pair: Array in [[&"slabs", SLABS], [&"cobbles", COBBLES], [&"concrete", CONCRETE]]:
			_material.set_shader_parameter(pair[0], _texture(pair[1][0]))
			_material.set_shader_parameter(StringName(pair[0] + "_n"), _texture(pair[1][1]))
	Wetness.register_shader(_material)
	return _material


## Where the ground is paved: `img` R downtown, G old town, B docks, stretched over `rect` (world XZ).
static func set_zones(img: Image, rect: Rect2) -> void:
	material().set_shader_parameter(&"zones", ImageTexture.create_from_image(img))
	material().set_shader_parameter(&"zone_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))


## A texture with mipmaps (a far lawn would shimmer without them), read from the imported file or the raw one.
static func _texture(path: String) -> Texture2D:
	var img: Image = (load(path) as Texture2D).get_image() if ResourceLoader.exists(path) else Image.load_from_file(path)
	if img.is_compressed():
		img.decompress()
	if not img.has_mipmaps():
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The engine's own grass (verges, the stadium's pitch, gardens) becomes the same photographed lawn, a little
## darker to sit with the terrain: its one shared texture is swapped, so every material on it follows.
static func restyle_engine() -> void:
	var img := _texture(COLOUR).get_image()
	img.adjust_bcs(0.62, 0.8, 1.0)
	img.generate_mipmaps()
	TexCache.texture(&"grass", 0).set_image(img)
	# Pavements: photographed 50 cm sidewalk slabs, toned down from the procedural near-white tiles.
	var slabs := _texture("res://assets/real/ground/pavement_color.jpg").get_image()
	slabs.adjust_bcs(0.66, 1.0, 0.35)
	slabs.generate_mipmaps()
	TexCache.texture(&"pavement", 0).set_image(slabs)
	# Roads: photographed fine-grained asphalt, a worn mid grey rather than the speckled near-black.
	var tar := _texture("res://assets/real/ground/asphalt_color.jpg").get_image()
	tar.adjust_bcs(0.95, 1.0, 0.3)
	tar.generate_mipmaps()
	TexCache.texture(&"asphalt", 0).set_image(tar)
	# Road paint: an off-white worn thin, not punched through to the tar in hard holes.
	var paint := TexCache.texture(&"road_paint", 0).get_image()
	paint.clear_mipmaps()
	paint.convert(Image.FORMAT_RGBA8)
	for y in paint.get_height():
		for x in paint.get_width():
			var c := paint.get_pixel(x, y)
			paint.set_pixel(x, y, Color(c.r * 0.86, c.g * 0.86, c.b * 0.84, 0.9 if c.a > 0.5 else 0.55))
	paint.generate_mipmaps()
	TexCache.texture(&"road_paint", 0).set_image(paint)


## Puts the lawn on a terrain chunk's meshes (node_added).
static func dress(node: Node) -> void:
	if not node is MeshInstance3D:
		return
	if node.get_parent() != null and node.get_parent().name.begins_with("Terrain_"):
		(node as MeshInstance3D).material_override = material()
		return
	# Pavement slabs: the photo spans PAVEMENT_SPAN metres, not the procedural tile's two.
	var mesh := (node as MeshInstance3D).mesh
	if mesh == null:
		return
	var pavement := TexCache.texture(&"pavement", 0)
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as StandardMaterial3D
		if m != null and m.albedo_texture == pavement:
			m.uv1_scale = Vector3.ONE * (2.0 / PAVEMENT_SPAN)


static func dress_tree(root: Node) -> void:
	dress(root)
	for child in root.get_children():
		dress_tree(child)
