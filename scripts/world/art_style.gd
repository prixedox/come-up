class_name ArtStyle
extends RefCounted
## Come Up's look: the city printed like a banknote. You climb from nobody to boss, and the city
## looks like the money you climb through.
##  - Each district is a denomination: one ink colour. Docks are the small grey-blue note, Old Town
##    the rust-brown one, the Suburbs green, Downtown gold. Rising through the city reads as rising in value.
##  - The frame is printed in that ink on paper: shadows go to dark ink, light to cream paper.
##    Colours that are already strong (car paint, sirens, neon, cash and markers) keep theirs,
##    so the eye goes to value and danger.
##  - Engraving: ink outlines on depth and normal breaks, hatching in shadow fixed to the world,
##    and faint guilloche lines in the sky, like the background of a note.
##  - The city gains colour as you come up: a Nobody sees a drab print, a Kingpin nearly full colour.
##    The climb shows on every screen, not just in a number.
##  - Cash in flashes the print to full colour with a gold glint round the edges, bigger for a bigger
##    take: the moment money arrives, the world briefly looks like the top.
##  - Loot glints: premium cars, the armoured van and shipments get a slow gold rim, drawn after the
##    print so it stays pure gold. Want is pointed at what pays.
##  - Night is printed in moonlit blue ink, a little lifted, so streets stay readable and every warm
##    light (windows, street lamps, neon, the gold of loot) stands out against it.
##  - Wanted: the print's edges pulse siren red and blue, stronger with each star, so the chase is
##    felt at the corner of the eye without reading the HUD.
##  - Surfaces: engine textures snapped to the WORLD palette, toon shading, a rim on bodies and cars.
## The engine builds a realistic world; this layer restyles it at run time, so the engine stays shared.

## The realistic look (December 2026): the engine's own textured, tone-mapped world, with no print pass, palette
## snap, toon shading or loot glint. The banknote print below stays for when this is false.
const REALISTIC := true

## The city's own colours; textures snap to these.
const WORLD: Array[Color] = [
	Color("1b2630"), # ink
	Color("2e3d48"), # deep slate
	Color("4a5c66"), # slate
	Color("33383d"), # asphalt
	Color("50565a"), # worn asphalt
	Color("7f8b8a"), # concrete
	Color("a7a89c"), # stone
	Color("cfc8b2"), # pale stone
	Color("e6dcc3"), # banknote paper
	Color("6b4e3a"), # wood
	Color("8e4a3a"), # brick
	Color("b5684a"), # terracotta
	Color("c49a5a"), # ochre
	Color("d8c39a"), # sand
	Color("3f6e5a"), # bill green
	Color("4d6b45"), # moss
	Color("7d9a78"), # sage
	Color("4f7f86"), # glass teal
	Color("8fb3c0"), # sky
]
const INK := Color("17202a")
const PAPER := Color("f0e6cc")
## Each district's note colour, cheapest (Districts price) to dearest.
const DENOMINATIONS := {
	"docks": Color("5f7a8c"),
	"old_town": Color("9a5a44"),
	"suburbs": Color("5f8f6e"),
	"downtown": Color("b98a34"),
}
## Interiors, the greybox and anywhere outside a district.
const DEFAULT_NOTE := Color("9a5a44")
## Seconds to blend to a new district's ink, or to a new rank's colour.
const NOTE_BLEND := 2.5
## How much of the world's own colour survives the print, at the lowest and the top street rank.
const KEEP_AT_NOBODY := 0.4
const KEEP_AT_TOP := 0.85
const TOP_RANK := 9
## The cash-in flash: seconds to fade, its strength for the smallest take, and the take ($) that gives full strength.
const FLASH_S := 1.2
const FLASH_MIN := 0.3
const FLASH_FULL_AT := 10000.0
const GOLD := Color("f2c14e")
const HEAT_RED := Color("e2463c")
const SIREN_BLUE := Color("3d7fe0")
## Seconds for the siren edge to come and go.
const HEAT_BLEND := 0.8
## The night's ink: shadows go to this blue instead of the district's dark.
const NIGHT_INK := Color("16223a")

## Engine texture kinds that are surfaces. Signs, plates, posters and markings keep their colours,
## and so does car paint: cars are the loot, so they stand out from the street.
const SNAP_KINDS: Array[StringName] = [&"panel_facade", &"panel_side", &"asphalt", &"pavement", &"concrete",
	&"grass", &"brick", &"garage_door", &"tracksuit", &"bark", &"leaves", &"coat", &"denim", &"panel_facade_lit", &"uniform", &"grass_tuft", &"litter", &"worn_path", &"cobbles",
	&"gravel", &"rail_bed", &"town_facade", &"town_facade_lit", &"town_plinth", &"roof_tiles", &"corrugated",
	&"corrugated_wall", &"render_grime", &"block_wall", &"chain_link", &"modern_facade"]

## Toon band edge: low is a crisp printed edge, high a soft one.
const BAND_SOFTNESS := 0.3
const RIM := 0.35

const PRINT_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#ifdef CREASES
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
#endif
uniform vec3 note : source_color = vec3(0.6, 0.35, 0.27);
uniform vec3 ink : source_color = vec3(0.09, 0.125, 0.165);
uniform vec3 paper : source_color = vec3(0.94, 0.9, 0.8);
uniform float exposure = 1.05;
// How much of a pixel's own colour survives the print: weak colours keep little, strong ones most.
uniform float keep_dull = 0.4;
uniform float keep_vivid = 0.95;
uniform float outline = 0.9;
uniform float hatch = 0.55;
uniform float hatch_per_m = 7.0;
uniform float guilloche = 0.2;
uniform float detail_to = 140.0;
uniform float flash = 0.0;
uniform float night = 0.0;
uniform float heat = 0.0;
uniform vec3 heat_red : source_color = vec3(0.886, 0.275, 0.235);
uniform vec3 siren_blue : source_color = vec3(0.239, 0.498, 0.878);
uniform vec3 night_ink : source_color = vec3(0.086, 0.133, 0.227);
uniform vec3 gold : source_color = vec3(0.95, 0.76, 0.31);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_pos(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.xyz / v.w;
}

vec3 to_display(vec3 c) {
	c *= exposure;
	c = clamp((c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0);
	return pow(c, vec3(1.0 / 2.2));
}

// Ink, the district's note colour and paper, by lightness.
vec3 print_tone(float l) {
	vec3 dark = mix(mix(ink, note, 0.35), mix(night_ink, note, 0.15), night);
	return l < 0.4 ? mix(dark, note, smoothstep(0.0, 0.4, l)) : mix(note, paper, smoothstep(0.4, 0.95, l));
}

// Thin anti-aliased lines where `f` crosses whole numbers.
float lines(float f, float width) {
	float a = abs(fract(f) - 0.5) * 2.0;
	float w = fwidth(f) * 2.0;
	return 1.0 - smoothstep(1.0 - width - w, 1.0 - width + w, 1.0 - a);
}

void fragment() {
	vec3 src = to_display(texture(screen_tex, SCREEN_UV).rgb);
	// Lift the floor: night stays readable as dark ink, never black.
	src = src * 0.92 + 0.05 + night * 0.035;
	float l = dot(src, vec3(0.299, 0.587, 0.114));
	float mx = max(src.r, max(src.g, src.b));
	float sat = mx > 0.0 ? (mx - min(src.r, min(src.g, src.b))) / mx : 0.0;
	vec3 tone = print_tone(l);
	vec3 col = mix(tone, src, mix(keep_dull, keep_vivid, smoothstep(0.35, 0.7, sat)));
	vec3 dark = mix(mix(ink, note, 0.15), night_ink, night);

	float raw_d = texture(depth_tex, SCREEN_UV).r;
	vec3 vp = view_pos(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 world = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float dist = -vp.z;
	if (raw_d <= 0.0) {
		// Sky: guilloche, two crossing waves round the horizon, fading up and down.
		// By day the sky is the note's paper, faintly tinted; at night it stays ink.
		col = mix(col, mix(paper, note, 0.12), smoothstep(0.45, 0.8, l) * 0.6);
		vec3 dir = normalize(world - cam);
		float az = atan(dir.z, dir.x) * 4.0;
		float el = asin(clamp(dir.y, -1.0, 1.0));
		float wave = sin(el * 9.0) * 0.9;
		float g = max(lines(az + wave, 0.06), lines(az - wave + 0.5, 0.06));
		g *= smoothstep(0.0, 0.08, el) * (1.0 - smoothstep(0.5, 1.1, el));
		col = mix(col, dark, g * guilloche);
	} else if (dist < detail_to) {
		vec2 px = 1.0 / VIEWPORT_SIZE;
		float c = dist;
		float le = -view_pos(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX).z;
		float ri = -view_pos(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX).z;
		float up = -view_pos(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX).z;
		float dn = -view_pos(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX).z;
		// The second difference ignores slopes (a road seen flat) and catches steps and creases.
		float dd = (abs(le + ri - 2.0 * c) + abs(up + dn - 2.0 * c)) / c;
		float edge = smoothstep(0.04, 0.09, dd);
#ifdef CREASES
		// Creases need the normal buffer, an extra pass unless SSAO already draws it.
		vec3 n = texture(normal_tex, SCREEN_UV).xyz * 2.0 - 1.0;
		vec3 nr = texture(normal_tex, SCREEN_UV + vec2(px.x, 0.0)).xyz * 2.0 - 1.0;
		vec3 nd = texture(normal_tex, SCREEN_UV + vec2(0.0, px.y)).xyz * 2.0 - 1.0;
		edge = max(edge, smoothstep(0.35, 0.6, max(1.0 - dot(n, nr), 1.0 - dot(n, nd))));
#endif
		float near = 1.0 - smoothstep(detail_to * 0.3, detail_to, dist);
		// Hatching in shade, fixed to the world so it does not swim; a second pass crosses the darkest.
		float shade = 1.0 - smoothstep(0.1, 0.26, l);
		float h = lines(dot(world, vec3(0.7, 0.55, 0.45)) * hatch_per_m, 0.18) * shade;
		h = max(h, lines(dot(world, vec3(-0.45, 0.6, 0.66)) * hatch_per_m, 0.18) * (1.0 - smoothstep(0.08, 0.16, l)));
		h *= 1.0 - smoothstep(8.0, 35.0, dist);
		col = mix(col, dark, h * hatch * (1.0 - night * 0.6));
		col = mix(col, dark, edge * near * outline);
	}
	if (flash > 0.0) {
		float rim = smoothstep(0.3, 0.75, length((SCREEN_UV - 0.5) * vec2(1.0, 0.8)));
		col = mix(col, src, flash * 0.8);
		col = mix(col, gold, flash * rim * 0.45);
	}
	if (heat > 0.0) {
		float edge_band = smoothstep(0.35, 0.8, length((SCREEN_UV - 0.5) * vec2(1.0, 0.8)));
		float s = sin(TIME * 5.0);
		vec3 siren = mix(heat_red, siren_blue, step(0.0, s));
		col = mix(col, siren, heat * edge_band * (0.35 + 0.25 * abs(s)));
	}
	ALBEDO = pow(col, vec3(2.2));
	ALPHA = 1.0;
}
"""


## The print pass: a screen-filling quad drawn first among see-through things, so glass, rain,
## markers and particles land on top of the print in their own colours.
class Print:
	extends MeshInstance3D

	## Returns where the player is, or null indoors / with no city.
	var where: Callable
	## Returns the crew's street rank (Rep, 0 to TOP_RANK).
	var rank: Callable
	## Returns the player's dirty cash; a rise flashes the print.
	var cash: Callable
	## Returns how much it is night, 0 to 1 (GameClock.night_factor).
	var night: Callable
	## Returns how hard the police want the player, 0 to 1.
	var wanted: Callable
	var _heat := 0.0
	var _last_cash := -1
	var _flash := 0.0
	var _mat: ShaderMaterial
	var _note := DEFAULT_NOTE
	var _keep := KEEP_AT_NOBODY

	func _init() -> void:
		name = "BanknotePrint"
		if REALISTIC:
			visible = false
			set_process(false)
		_mat = ShaderMaterial.new()
		set_creases(true)
		_mat.render_priority = Material.RENDER_PRIORITY_MIN
		_mat.set_shader_parameter("ink", INK)
		_mat.set_shader_parameter("paper", PAPER)
		_mat.set_shader_parameter("gold", GOLD)
		_mat.set_shader_parameter("night_ink", NIGHT_INK)
		_mat.set_shader_parameter("heat_red", HEAT_RED)
		_mat.set_shader_parameter("siren_blue", SIREN_BLUE)
		_mat.set_shader_parameter("note", _note)
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 2)
		quad.material = _mat
		mesh = quad
		extra_cull_margin = 16384.0
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	## Outlines on creases as well as on depth steps. They read the normal buffer, which costs a pass
	## of its own unless SSAO draws it anyway: a game turns them off where SSAO is off.
	func set_creases(on: bool) -> void:
		# Hidden in the realistic look: its shader needs Forward+ and would only fail to compile on Compatibility.
		if REALISTIC:
			return
		if _mat.shader != null and _mat.shader.code.contains("#define CREASES") == on:
			return
		var shader := Shader.new()
		shader.code = PRINT_SHADER.replace("shader_type spatial;", "shader_type spatial;\n#define CREASES") if on else PRINT_SHADER
		_mat.shader = shader

	func _process(delta: float) -> void:
		var target := DEFAULT_NOTE
		if where.is_valid():
			var district = where.call()
			if district is String and DENOMINATIONS.has(district):
				target = DENOMINATIONS[district]
		var step := clampf(delta / NOTE_BLEND, 0.0, 1.0)
		_note = _note.lerp(target, step)
		_mat.set_shader_parameter("note", _note)
		var r: int = rank.call() if rank.is_valid() else 0
		_keep = lerpf(_keep, lerpf(KEEP_AT_NOBODY, KEEP_AT_TOP, clampf(float(r) / TOP_RANK, 0.0, 1.0)), step)
		_mat.set_shader_parameter("keep_dull", _keep)
		var c: int = cash.call() if cash.is_valid() else -1
		if _last_cash >= 0 and c > _last_cash:
			_flash = maxf(_flash, ArtStyle.flash_for(c - _last_cash))
		_last_cash = c
		_flash = move_toward(_flash, 0.0, delta / FLASH_S)
		_mat.set_shader_parameter("flash", _flash)
		_mat.set_shader_parameter("night", night.call() if night.is_valid() else 0.0)
		var want: float = wanted.call() if wanted.is_valid() else 0.0
		_heat = move_toward(_heat, want, delta / HEAT_BLEND)
		_mat.set_shader_parameter("heat", _heat)


static var _done_meta := &"art_style"


## Swaps the engine's surface textures for palette-snapped ones. Call before the world builds.
static func install() -> void:
	if REALISTIC:
		return
	for kind in SNAP_KINDS:
		TexCache.register(kind, func(seed: int) -> Image: return snap(TexGen.make(kind, seed)))


## `img` with every pixel moved to the nearest WORLD colour, keeping its alpha.
static func snap(img: Image) -> Image:
	if img == null:
		return null
	var out := img.duplicate() as Image
	if out.is_compressed():
		out.decompress()
	var had_mips := out.has_mipmaps()
	out.clear_mipmaps()
	out.convert(Image.FORMAT_RGBA8)
	var cache := {}
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			# Quantise the lookup key: neighbouring shades share an answer and the work.
			var key := (int(c.r * 31.0) << 10) | (int(c.g * 31.0) << 5) | int(c.b * 31.0)
			if not cache.has(key):
				cache[key] = nearest(c, WORLD)
			var p: Color = cache[key]
			out.set_pixel(x, y, Color(p.r, p.g, p.b, c.a))
	if had_mips:
		out.generate_mipmaps()
	return out


## The colour of `palette` closest to `c`, weighted by how the eye sees red, green and blue.
static func nearest(c: Color, palette: Array[Color]) -> Color:
	var best := palette[0]
	var best_d := INF
	for p in palette:
		var dr := c.r - p.r
		var dg := c.g - p.g
		var db := c.b - p.b
		var d := 2.0 * dr * dr + 4.0 * dg * dg + 3.0 * db * db
		if d < best_d:
			best_d = d
			best = p
	return best


const GLINT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 gold : source_color = vec3(0.95, 0.76, 0.31);
uniform float strength = 1.0;
uniform float fade_from = 15.0;
uniform float fade_to = 60.0;

// A centimetre proud of the car's own surface, which it would otherwise fight in the depth buffer.
void vertex() {
	VERTEX += NORMAL * 0.01;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float pulse = 0.7 + 0.3 * sin(TIME * 2.2);
	float near = 1.0 - smoothstep(fade_from, fade_to, length(VERTEX));
	ALBEDO = gold * rim * pulse * near * strength;
}
"""

static var _glint: ShaderMaterial


## Puts the gold loot glint over every mesh of `node` (a car worth taking).
static func glint(node: Node) -> void:
	if REALISTIC:
		return
	if _glint == null:
		var shader := Shader.new()
		shader.code = GLINT_SHADER
		_glint = ShaderMaterial.new()
		_glint.shader = shader
		_glint.set_shader_parameter("gold", GOLD)
	# A shell over each visible mesh, not material_overlay: an overlay beside a car's own paint
	# override errors when the car is freed (seen with the headless renderer).
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible or mi.name == "Glint":
			continue
		var shell := MeshInstance3D.new()
		shell.name = "Glint"
		shell.mesh = mi.mesh
		shell.material_override = _glint
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(shell)


## The print pass does the tone curve and grade itself, so the environment's are switched off.
static func apply_environment(env: Environment) -> void:
	if REALISTIC:
		return
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = false


## How strong the cash-in flash is for a take of `gain` dollars: FLASH_MIN at $1, full at FLASH_FULL_AT.
static func flash_for(gain: int) -> float:
	return lerpf(FLASH_MIN, 1.0, clampf(log(maxf(gain, 1.0)) / log(FLASH_FULL_AT), 0.0, 1.0))


## The print pass; `where` returns the district id the camera is in, `rank` the street rank, `cash` the
## dirty cash, `night` how much it is night and `wanted` how hard the police want the player (both 0 to 1).
static func print_pass(where: Callable, rank: Callable, cash: Callable, night := Callable(), wanted := Callable()) -> Print:
	var p := Print.new()
	p.night = night
	p.wanted = wanted
	p.where = where
	p.rank = rank
	p.cash = cash
	return p


## Restyles every mesh under `root` now and every one added to `tree` from now on.
static func watch(tree: SceneTree, root: Node) -> void:
	if REALISTIC:
		return
	stylize_tree(root)
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)


static func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D:
		# Builders often set materials right after add_child: look once they are done. A weak
		# reference, as short-lived nodes (shells, sparks) are often freed before then.
		_stylize_later.call_deferred(weakref(node))


static func _stylize_later(ref: WeakRef) -> void:
	var node: Object = ref.get_ref()
	if node != null:
		stylize_node(node as Node)


static func stylize_tree(root: Node) -> void:
	if root is GeometryInstance3D:
		stylize_node(root)
	for child in root.get_children():
		stylize_tree(child)


static func stylize_node(node: Node) -> void:
	if not is_instance_valid(node) or not node is GeometryInstance3D:
		return
	var gi := node as GeometryInstance3D
	var lively := _is_lively(gi)
	stylize_material(gi.material_override, lively)
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		mesh = mi.mesh
		if mesh != null:
			for i in mesh.get_surface_count():
				stylize_material(mi.get_surface_override_material(i), lively)
	elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
		mesh = (gi as MultiMeshInstance3D).multimesh.mesh
	if mesh != null:
		for i in mesh.get_surface_count():
			stylize_material(mesh.surface_get_material(i), lively)


## People and cars: skinned meshes and anything inside a vehicle get a rim of light.
static func _is_lively(gi: GeometryInstance3D) -> bool:
	if gi is MeshInstance3D and (gi as MeshInstance3D).skin != null:
		return true
	var n: Node = gi.get_parent()
	for i in 4:
		if n == null:
			return false
		if n is VehicleBody3D or n is Skeleton3D:
			return true
		n = n.get_parent()
	return false


## Toon bands, no normal map, a rim on bodies and cars. Shared materials change once.
static func stylize_material(material: Material, lively: bool) -> void:
	var m := material as BaseMaterial3D
	if m == null or m.has_meta(_done_meta):
		return
	m.set_meta(_done_meta, true)
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.normal_enabled = false
	if m.metallic > 0.3:
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
		m.metallic = 0.0
		m.roughness = 0.25
	else:
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		# Wetness puts the roads' own roughness back on every change of rain; flat ground loses nothing by it.
		m.roughness = minf(m.roughness, BAND_SOFTNESS)
	if lively:
		m.rim_enabled = true
		m.rim = RIM
		m.rim_tint = 0.6
