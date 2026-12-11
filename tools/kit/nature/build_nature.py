"""Low-poly trees, bushes and cacti for Come Up (and other games): one .glb per model, a .blend, kit.json and a line-up.

    blender -b --factory-startup --python nature/build_nature.py -- [out_dir]

Same conventions as ../buildings: 1 unit = 1 m, origin at the foot of the trunk, flat-shaded, materials named
"<role>_<colour>". Roles: trunk, leaf, leaf2, flower. "leaf" is the main foliage: a game can tint it per instance
(seasons, forest kinds) and keep the trunk's colour. Deterministic: same script, same models.
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else HERE

PAL = {
	"bark": "5a4232", "bark_dark": "3f2f25", "birch": "e6e0d2", "palm": "8a7050",
	"pine": "2f5a3e", "oak": "4f7a42", "birch_leaf": "8fae5a", "palm_leaf": "5f8a3a", "cactus": "5f7a3a",
	"bush": "4a6e3c", "dry": "8a7a5a", "flower": "d9a441",
}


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
		bsdf.inputs["Roughness"].default_value = 0.95
	return mat


class Model:
	"""Parts built in one bmesh, each face tagged with a role material."""

	def __init__(self, name, seed):
		self.name = name
		self.bm = bmesh.new()
		self.mats = []
		self.rng = random.Random(seed)

	def _mat(self, role, colour):
		m = material(role, colour)
		if m not in self.mats:
			self.mats.append(m)
		return self.mats.index(m)

	def _add(self, geom_fn, role, colour, matrix, jitter=0.0):
		before = set(self.bm.faces)
		geom_fn(self.bm, matrix)
		new = [f for f in self.bm.faces if f not in before]
		idx = self._mat(role, colour)
		verts = {v for f in new for v in f.verts}
		for v in verts:
			if jitter:
				v.co += Vector((self.rng.uniform(-jitter, jitter), self.rng.uniform(-jitter, jitter), self.rng.uniform(-jitter, jitter)))
		for f in new:
			f.material_index = idx
			f.smooth = False

	def cone(self, base, r1, r2, h, segs, role, colour, jitter=0.0, tilt=(0.0, 0.0)):
		m = Matrix.Translation(Vector(base) + Vector((0, 0, h / 2))) @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y")
		self._add(lambda bm, mx: bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=h, matrix=mx),
			role, colour, m, jitter)

	def blob(self, centre, r, squash, role, colour, jitter=0.25, subdiv=1):
		m = Matrix.Translation(Vector(centre)) @ Matrix.Diagonal((1.0, 1.0, squash, 1.0))
		self._add(lambda bm, mx: bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r, matrix=mx), role, colour, m, jitter * r)

	def blade(self, base, direction, length, width, droop, role, colour):
		"""A palm frond: a bent, two-sided strip of quads."""
		d = Vector(direction).normalized()
		side = d.cross(Vector((0, 0, 1))).normalized() * width / 2
		pts = []
		for i in range(5):
			t = i / 4
			p = Vector(base) + d * length * t + Vector((0, 0, -droop * t * t))
			w = (1.0 - abs(t - 0.4)) * (1.0 if i < 4 else 0.1)
			pts.append((p - side * w, p + side * w))
		idx = self._mat(role, colour)
		for flip in (False, True):
			vs = [self.bm.verts.new(p) for pair in pts for p in pair]
			for i in range(4):
				face = (vs[i * 2], vs[i * 2 + 1], vs[i * 2 + 3], vs[i * 2 + 2])
				f = self.bm.faces.new(tuple(reversed(face)) if flip else face)
				f.material_index = idx
				f.smooth = False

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

def pine(name, seed, h=14.0, tiers=3, narrow=1.0):
	m = Model(name, seed)
	m.cone((0, 0, 0), 0.35, 0.22, h * 0.45, 6, "trunk", "bark")
	for i in range(tiers):
		t = i / tiers
		r = (3.2 - t * 2.0) * narrow
		z = h * (0.22 + t * 0.55)
		m.cone((0, 0, z), r, 0.0 if i == tiers - 1 else r * 0.25, h * (0.42 - t * 0.08), 7, "leaf", "pine", jitter=0.25)
	return m


def oak(name, seed, h=10.0, spread=4.2):
	m = Model(name, seed)
	m.cone((0, 0, 0), 0.55, 0.35, h * 0.55, 6, "trunk", "bark")
	m.cone((0, 0, h * 0.4), 0.22, 0.12, h * 0.3, 5, "trunk", "bark", tilt=(0.5, 0.2))
	rng = random.Random(seed)
	for i in range(4):
		a = i * math.tau / 4 + rng.uniform(-0.4, 0.4)
		off = spread * 0.45 if i else 0.0
		c = (math.cos(a) * off, math.sin(a) * off, h * 0.62 + rng.uniform(-0.5, 1.2) + (1.2 if i == 0 else 0))
		m.blob(c, spread * (0.75 if i == 0 else 0.55), 0.8, "leaf", "oak", jitter=0.18)
	return m


def birch(name, seed, h=12.0):
	m = Model(name, seed)
	m.cone((0, 0, 0), 0.25, 0.15, h * 0.7, 6, "trunk", "birch")
	for i in range(3):
		m.blob((0.3 * (i - 1), 0.25 * (1 - i), h * (0.55 + i * 0.13)), 1.9 - i * 0.35, 1.3, "leaf", "birch_leaf", jitter=0.2)
	return m


def palm(name, seed, h=11.0):
	m = Model(name, seed)
	rng = random.Random(seed)
	lean = Vector((rng.uniform(0.6, 1.2), rng.uniform(-0.4, 0.4), 0))
	top = Vector((0, 0, 0))
	for i in range(5):
		t = (i + 1) / 5
		nxt = lean * (t * t) + Vector((0, 0, h * t))
		seg = nxt - top
		axis = Vector((0, 0, 1)).rotation_difference(seg.normalized()).to_euler()
		m.cone(tuple(top), 0.32 - i * 0.03, 0.28 - i * 0.03, seg.length, 6, "trunk", "palm", tilt=(axis.x, axis.y))
		top = nxt
	for i in range(7):
		a = i * math.tau / 7 + rng.uniform(-0.2, 0.2)
		m.blade(tuple(top), (math.cos(a), math.sin(a), 0.35), 4.6, 1.3, 2.4, "leaf", "palm_leaf")
	m.blob(tuple(top - Vector((0, 0, 0.3))), 0.5, 1.0, "trunk", "bark_dark", jitter=0.1)
	return m


def cactus(name, seed, h=6.0):
	m = Model(name, seed)
	m.cone((0, 0, 0), 0.55, 0.5, h, 8, "leaf", "cactus")
	m.blob((0, 0, h), 0.5, 0.7, "leaf", "cactus", jitter=0.0)
	for side, z, up in ((1, h * 0.35, h * 0.35), (-1, h * 0.5, h * 0.3)):
		m.cone((side * 0.4, 0, z), 0.32, 0.32, 1.3, 6, "leaf", "cactus", tilt=(0, side * math.pi / 2))
		m.cone((side * 1.25, 0, z - 0.1), 0.32, 0.3, up, 6, "leaf", "cactus")
		m.blob((side * 1.25, 0, z - 0.1 + up), 0.3, 0.8, "leaf", "cactus", jitter=0.0)
	m.blob((0.2, 0.3, h + 0.35), 0.18, 1.0, "flower", "flower", jitter=0.0)
	return m


def bush(name, seed, r=1.4):
	m = Model(name, seed)
	rng = random.Random(seed)
	for i in range(3):
		a = i * math.tau / 3 + rng.uniform(0, 1)
		m.blob((math.cos(a) * r * 0.5, math.sin(a) * r * 0.5, r * 0.55), r * rng.uniform(0.6, 0.85), 0.8, "leaf", "bush", jitter=0.2)
	return m


def dead_tree(name, seed, h=9.0):
	m = Model(name, seed)
	rng = random.Random(seed)
	m.cone((0, 0, 0), 0.4, 0.18, h, 5, "trunk", "dry")
	for i in range(5):
		z = h * rng.uniform(0.4, 0.85)
		a = rng.uniform(0, math.tau)
		m.cone((math.cos(a) * 0.2, math.sin(a) * 0.2, z), 0.13, 0.03, h * 0.35, 4, "trunk", "dry",
			tilt=(math.sin(a) * -0.9, math.cos(a) * 0.9))
	return m


MODELS = [
	("pine_a", lambda n: pine(n, 1, 15.0, 3), "conifer"),
	("pine_b", lambda n: pine(n, 2, 18.0, 4, 0.75), "conifer"),
	("pine_c", lambda n: pine(n, 3, 10.0, 2, 1.1), "conifer"),
	("oak_a", lambda n: oak(n, 4, 10.0, 4.2), "broadleaf"),
	("oak_b", lambda n: oak(n, 5, 12.0, 5.0), "broadleaf"),
	("birch", lambda n: birch(n, 6), "broadleaf"),
	("palm_a", lambda n: palm(n, 7, 11.0), "palm"),
	("palm_b", lambda n: palm(n, 8, 8.0), "palm"),
	("cactus", lambda n: cactus(n, 9), "desert"),
	("bush_a", lambda n: bush(n, 10, 1.4), "bush"),
	("bush_b", lambda n: bush(n, 11, 2.0), "bush"),
	("dead_tree", lambda n: dead_tree(n, 12), "desert"),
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
		x = (i % 6) * 14.0
		y = -(i // 6) * 16.0
		obj.location = (x, y, 0)
		curve = bpy.data.curves.new(label, "FONT")
		curve.body = label
		curve.size = 1.2
		curve.align_x = "CENTER"
		text = bpy.data.objects.new(label + "_label", curve)
		text.location = (x, y + 6.0, 0.05)
		text.rotation_euler = (0, 0, math.pi)
		scene.collection.objects.link(text)
	ground = bpy.data.meshes.new("ground")
	ground.from_pydata([(-10, -30, 0), (85, -30, 0), (85, 12, 0), (-10, 12, 0)], [], [(0, 1, 2, 3)])
	g = bpy.data.objects.new("ground", ground)
	gm = bpy.data.materials.new("ground_lineup")
	gm.diffuse_color = (0.55, 0.62, 0.45, 1.0)
	ground.materials.append(gm)
	scene.collection.objects.link(g)
	cam_data = bpy.data.cameras.new("cam")
	cam_data.lens = 28
	cam = bpy.data.objects.new("cam", cam_data)
	scene.collection.objects.link(cam)
	centre = Vector((35, -8, 4))
	cam.location = centre + Vector((0, 72, 42))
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
	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "nature.blend"))
	lineup(objs, os.path.join(OUT, "lineup.png"), labels)
	print("built %d models into %s" % (len(entries), OUT))


main()
