"""Low-poly street furniture for Come Up (and other games): one .glb per model, a .blend, kit.json and a line-up.

    blender -b --factory-startup --python props/build_props.py -- [out_dir]

Same conventions as ../buildings: 1 unit = 1 m, origin on the ground at the prop's foot, the front (or the side facing the
street) faces +Y in Blender (-Z in Godot), flat-shaded, materials named "<role>_<colour>". Roles: metal, dark, wood,
concrete, glass, light (emissive), sign, red, amber, green. Deterministic.
"""
import json
import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else HERE

PAL = {
	"steel": "7f8b8a", "ink": "1b2630", "wood": "6b4e3a", "concrete": "a7a89c", "glass": "8fb3c0", "lamp": "f6e7b0",
	"sign": "2f6f4f", "red": "c8302a", "amber": "e0a030", "green": "40b060", "white": "ece6d6", "bin": "3f6e5a",
	"dumpster": "3a5a6a", "rust": "8e4a3a",
}
EMISSIVE = ("light", "red", "amber", "green")


def rgba(name):
	h = PAL[name]
	return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)) + (1.0,)


def material(role, colour):
	name = role + "_" + colour
	mat = bpy.data.materials.get(name)
	if mat is None:
		mat = bpy.data.materials.new(name)
		mat.diffuse_color = rgba(colour)
		mat.use_nodes = True
		bsdf = mat.node_tree.nodes.get("Principled BSDF")
		bsdf.inputs["Base Color"].default_value = mat.diffuse_color
		bsdf.inputs["Roughness"].default_value = 0.3 if role == "glass" else 0.8
		if role in EMISSIVE:
			bsdf.inputs["Emission Color"].default_value = mat.diffuse_color
			bsdf.inputs["Emission Strength"].default_value = 1.5
	return mat


class Model:
	def __init__(self, name):
		self.name = name
		self.bm = bmesh.new()
		self.mats = []

	def _tag(self, before, role, colour):
		m = material(role, colour)
		if m not in self.mats:
			self.mats.append(m)
		idx = self.mats.index(m)
		for f in self.bm.faces:
			if f not in before:
				f.material_index = idx
				f.smooth = False

	def box(self, cx, cy, z0, sx, sy, sz, role, colour, rot=None):
		before = set(self.bm.faces)
		m = Matrix.Translation((cx, cy, z0 + sz / 2))
		if rot:
			m = m @ Matrix.Rotation(rot[0], 4, rot[1])
		bmesh.ops.create_cube(self.bm, size=1.0, matrix=m @ Matrix.Diagonal((sx, sy, sz, 1.0)))
		self._tag(before, role, colour)

	def cyl(self, cx, cy, z0, r1, r2, h, role, colour, segs=8, axis=None):
		before = set(self.bm.faces)
		if axis == "y":
			m = Matrix.Translation((cx, cy + h / 2, z0)) @ Matrix.Rotation(math.pi / 2, 4, "X")
		elif axis == "x":
			m = Matrix.Translation((cx + h / 2, cy, z0)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
		else:
			m = Matrix.Translation((cx, cy, z0 + h / 2))
		bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=h, matrix=m)
		self._tag(before, role, colour)

	def build(self):
		mesh = bpy.data.meshes.new(self.name)
		self.bm.to_mesh(mesh)
		self.bm.free()
		for m in self.mats:
			mesh.materials.append(m)
		obj = bpy.data.objects.new(self.name, mesh)
		bpy.context.scene.collection.objects.link(obj)
		return obj


# --- Models -----------------------------------------------------------------------------------------------------

def street_lamp(name):
	"""A 7 m pole; the arm reaches over the street (+Y)."""
	m = Model(name)
	m.cyl(0, 0, 0, 0.18, 0.18, 0.5, "concrete", "concrete")
	m.cyl(0, 0, 0.5, 0.09, 0.06, 6.6, "metal", "steel", 6)
	m.box(0, 0.8, 6.9, 0.1, 1.7, 0.1, "metal", "steel")
	m.box(0, 1.6, 6.72, 0.35, 0.7, 0.2, "metal", "steel")
	m.box(0, 1.6, 6.66, 0.28, 0.55, 0.06, "light", "lamp")
	return m


def traffic_light(name):
	"""A pole at the kerb with a mast arm over the lane (+Y), lights facing traffic (+X)."""
	m = Model(name)
	m.cyl(0, 0, 0, 0.12, 0.1, 6.0, "metal", "ink", 6)
	m.box(0, 2.2, 5.6, 0.12, 4.4, 0.14, "metal", "ink")
	for y in (0.0, 3.6):
		z = 2.4 if y == 0 else 4.7
		m.box(0.12, y, z, 0.3, 0.32, 0.95, "metal", "ink")
		for i, c in enumerate(("red", "amber", "green")):
			m.box(0.28, y, z + 0.72 - i * 0.3, 0.04, 0.2, 0.2, c, c)
	return m


def power_pole(name):
	m = Model(name)
	m.cyl(0, 0, 0, 0.16, 0.12, 9.5, "wood", "wood", 6)
	m.box(0, 0, 8.6, 2.4, 0.14, 0.14, "wood", "wood")
	for x in (-1.0, 0.0, 1.0):
		m.cyl(x, 0, 8.74, 0.06, 0.05, 0.3, "concrete", "white", 5)
	return m


def bench(name):
	m = Model(name)
	for x in (-0.75, 0.75):
		m.box(x, 0, 0, 0.08, 0.5, 0.42, "metal", "ink")
		m.box(x, -0.22, 0.42, 0.08, 0.06, 0.45, "metal", "ink")
	m.box(0, 0.02, 0.42, 1.8, 0.45, 0.05, "wood", "wood")
	m.box(0, -0.24, 0.6, 1.8, 0.05, 0.28, "wood", "wood")
	return m


def bin_(name):
	m = Model(name)
	m.cyl(0, 0, 0, 0.26, 0.3, 0.9, "metal", "bin", 8)
	m.cyl(0, 0, 0.9, 0.31, 0.25, 0.08, "metal", "ink", 8)
	return m


def hydrant(name):
	m = Model(name)
	m.cyl(0, 0, 0, 0.16, 0.14, 0.6, "red", "red", 8)
	m.cyl(0, 0, 0.6, 0.15, 0.06, 0.14, "red", "red", 8)
	m.cyl(-0.16, 0, 0.38, 0.06, 0.06, 0.32, "metal", "steel", 6, axis="x")
	return m


def bus_stop(name):
	m = Model(name)
	m.box(0, 0, 0, 3.6, 1.6, 0.12, "concrete", "concrete")
	for x in (-1.7, 1.7):
		m.box(x, -0.6, 0.12, 0.08, 0.08, 2.4, "metal", "steel")
		m.box(x, 0.5, 0.12, 0.08, 0.08, 2.4, "metal", "steel")
	m.box(0, -0.62, 0.3, 3.4, 0.04, 1.9, "glass", "glass")
	m.box(0, -0.05, 2.52, 3.8, 1.5, 0.1, "metal", "ink")
	m.box(0, -0.3, 0.12, 2.6, 0.4, 0.45, "wood", "wood")
	m.box(1.95, 0.6, 0.0, 0.08, 0.08, 2.8, "metal", "steel")
	m.box(1.95, 0.6, 2.4, 0.06, 0.6, 0.6, "sign", "sign")
	return m


def fence(name):
	"""A 4 m length of post-and-rail fence along X, centred; place end to end (posts at -2 and 0)."""
	m = Model(name)
	for x in (-2.0, 0.0):
		m.box(x, 0, 0, 0.12, 0.12, 1.3, "wood", "wood")
	for z in (0.45, 0.95):
		m.box(0.0, 0, z, 4.0, 0.06, 0.12, "wood", "wood")
	return m


def road_sign(name):
	m = Model(name)
	m.cyl(0, 0, 0, 0.05, 0.05, 2.6, "metal", "steel", 6)
	m.box(0, 0.06, 2.2, 1.1, 0.05, 0.7, "sign", "sign")
	m.box(0, 0.09, 2.2, 0.95, 0.02, 0.55, "concrete", "white")
	return m


def dumpster(name):
	m = Model(name)
	m.box(0, 0, 0.15, 1.9, 1.1, 1.1, "metal", "dumpster")
	m.box(0, -0.05, 1.25, 2.0, 1.25, 0.08, "metal", "ink", rot=(0.12, "X"))
	for x in (-0.8, 0.8):
		for y in (-0.4, 0.4):
			m.cyl(x, y, 0.0, 0.08, 0.08, 0.15, "metal", "ink", 6)
	return m


def guard_rail(name):
	"""A 4 m length of road guard rail along X."""
	m = Model(name)
	for x in (-2.0, 0.0):
		m.box(x, 0, 0, 0.1, 0.1, 0.75, "metal", "steel")
	m.box(0.0, 0.08, 0.45, 4.0, 0.06, 0.3, "metal", "steel")
	return m


def barrel(name):
	m = Model(name)
	m.cyl(0, 0, 0, 0.3, 0.3, 0.9, "metal", "rust", 10)
	for z in (0.2, 0.68):
		m.cyl(0, 0, z, 0.31, 0.31, 0.04, "metal", "ink", 10)
	return m


MODELS = [
	("street_lamp", street_lamp, "street"),
	("traffic_light", traffic_light, "street"),
	("power_pole", power_pole, "road"),
	("bench", bench, "street"),
	("bin", bin_, "street"),
	("hydrant", hydrant, "street"),
	("bus_stop", bus_stop, "road"),
	("fence", fence, "rural"),
	("road_sign", road_sign, "road"),
	("dumpster", dumpster, "alley"),
	("guard_rail", guard_rail, "road"),
	("barrel", barrel, "alley"),
]


def export(obj, path):
	bpy.ops.object.select_all(action="DESELECT")
	obj.select_set(True)
	bpy.context.view_layer.objects.active = obj
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
		export_yup=True, export_materials="EXPORT")


def lineup(objs, path, labels):
	scene = bpy.context.scene
	for i, (obj, label) in enumerate(zip(objs, labels)):
		x = (i % 6) * 5.0
		y = -(i // 6) * 7.0
		obj.location = (x, y, 0)
		curve = bpy.data.curves.new(label, "FONT")
		curve.body = label
		curve.size = 0.4
		curve.align_x = "CENTER"
		text = bpy.data.objects.new(label + "_label", curve)
		text.location = (x, y - 2.2, 0.02)
		text.rotation_euler = (0, 0, math.pi)
		scene.collection.objects.link(text)
	ground = bpy.data.meshes.new("ground")
	ground.from_pydata([(-4, -12, 0), (29, -12, 0), (29, 4, 0), (-4, 4, 0)], [], [(0, 1, 2, 3)])
	g = bpy.data.objects.new("ground", ground)
	gm = bpy.data.materials.new("ground_lineup")
	gm.diffuse_color = (0.5, 0.52, 0.5, 1.0)
	ground.materials.append(gm)
	scene.collection.objects.link(g)
	cam_data = bpy.data.cameras.new("cam")
	cam_data.lens = 30
	cam = bpy.data.objects.new("cam", cam_data)
	scene.collection.objects.link(cam)
	centre = Vector((12.5, -4, 1.5))
	cam.location = centre + Vector((4, 20, 11))
	cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
	scene.camera = cam
	scene.render.engine = "BLENDER_WORKBENCH"
	scene.display.shading.light = "STUDIO"
	scene.display.shading.color_type = "MATERIAL"
	scene.display.shading.show_shadows = True
	scene.display.shading.show_cavity = True
	scene.display.shading.show_object_outline = True
	scene.render.resolution_x = 1920
	scene.render.resolution_y = 1080
	scene.render.filepath = path
	bpy.ops.render.render(write_still=True)


def main():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	os.makedirs(OUT, exist_ok=True)
	entries, objs, labels = [], [], []
	for name, make, kind in MODELS:
		obj = make(name).build()
		tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
		bb = [Vector(c) for c in obj.bound_box]
		export(obj, os.path.join(OUT, name + ".glb"))
		entries.append({"name": name, "file": name + ".glb", "kind": kind,
			"size": [round(max(v.x for v in bb) - min(v.x for v in bb), 1), round(max(v.y for v in bb) - min(v.y for v in bb), 1)],
			"height": round(max(v.z for v in bb), 1), "tris": tris})
		objs.append(obj)
		labels.append("%s  %d tris" % (name, tris))
	with open(os.path.join(OUT, "kit.json"), "w") as f:
		json.dump(entries, f, indent=1)
	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "props.blend"))
	lineup(objs, os.path.join(OUT, "lineup.png"), labels)
	print("built %d models into %s" % (len(entries), OUT))


main()
