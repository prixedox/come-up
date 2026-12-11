"""Low-poly vehicles for Come Up (and other games): one .glb per model, a .blend, kit.json and a line-up.

    blender -b --factory-startup --python vehicles/build_vehicles.py -- [out_dir]

Same conventions as ../buildings: 1 unit = 1 m, origin on the ground under the middle of the car, the front faces +Y in
Blender (-Z in Godot), flat-shaded, materials named "<role>_<colour>". Roles: body (a game tints it per car), paint (fixed
livery: taxi, police), glass, tyre, hub, light, tail, trim, siren_red, siren_blue. Deterministic.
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
	"white": "ece6d6", "ink": "1b2630", "glass": "2c3e4a", "tyre": "1e1f22", "hub": "a7a89c", "light": "f2e6b0",
	"tail": "b8322a", "trim": "3a3d42", "yellow": "e8b830", "red": "d8302a", "blue": "2a5ad8", "cargo": "d9d3c8",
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
		bsdf.inputs["Roughness"].default_value = 0.25 if role == "glass" else (0.45 if role in ("body", "paint") else 0.9)
		if role in ("light", "tail", "siren_red", "siren_blue"):
			bsdf.inputs["Emission Color"].default_value = mat.diffuse_color
			bsdf.inputs["Emission Strength"].default_value = 1.0
	return mat


class Model:
	def __init__(self, name):
		self.name = name
		self.bm = bmesh.new()
		self.mats = []

	def _mat(self, role, colour):
		m = material(role, colour)
		if m not in self.mats:
			self.mats.append(m)
		return self.mats.index(m)

	def _tag(self, before, role, colour):
		idx = self._mat(role, colour)
		for f in self.bm.faces:
			if f not in before:
				f.material_index = idx
				f.smooth = False

	def frustum(self, y0, y1, w, z0, z1, top_y0=None, top_y1=None, top_w=None, role="body", colour="white"):
		"""A box from z0 to z1, its top face pulled in to [top_y0, top_y1] x top_w (a cabin, a bonnet)."""
		ty0 = y0 if top_y0 is None else top_y0
		ty1 = y1 if top_y1 is None else top_y1
		tw = w if top_w is None else top_w
		before = set(self.bm.faces)
		v = [self.bm.verts.new(p) for p in (
			(-w / 2, y0, z0), (w / 2, y0, z0), (w / 2, y1, z0), (-w / 2, y1, z0),
			(-tw / 2, ty0, z1), (tw / 2, ty0, z1), (tw / 2, ty1, z1), (-tw / 2, ty1, z1))]
		for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
			self.bm.faces.new([v[i] for i in f])
		self._tag(before, role, colour)

	def part(self, cx, cy, cz, sx, sy, sz, role, colour):
		"""A box anywhere (the frustum helper is centred on x = 0)."""
		before = set(self.bm.faces)
		bmesh.ops.create_cube(self.bm, size=1.0, matrix=Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0)))
		self._tag(before, role, colour)

	def wheel(self, x, y, r, w):
		before = set(self.bm.faces)
		m = Matrix.Translation((x, y, r)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
		bmesh.ops.create_cone(self.bm, cap_ends=True, segments=10, radius1=r, radius2=r, depth=w, matrix=m)
		self._tag(before, "tyre", "tyre")
		before = set(self.bm.faces)
		side = 1 if x > 0 else -1
		m = Matrix.Translation((x + side * (w / 2 + 0.01), y, r)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
		bmesh.ops.create_cone(self.bm, cap_ends=True, segments=8, radius1=r * 0.55, radius2=r * 0.55, depth=0.03, matrix=m)
		self._tag(before, "hub", "hub")

	def build(self):
		mesh = bpy.data.meshes.new(self.name)
		self.bm.to_mesh(mesh)
		self.bm.free()
		for m in self.mats:
			mesh.materials.append(m)
		obj = bpy.data.objects.new(self.name, mesh)
		bpy.context.scene.collection.objects.link(obj)
		return obj


def car(name, length=4.5, width=1.8, ride=0.32, body_h=0.62, cabin_h=0.48, cabin=(-0.30, 0.20), cabin_top=(-0.22, 0.08),
		wheel_r=0.33, paint=None, extras=None):
	"""A car: lower body, a glass cabin with a roof, wheels, lights. `cabin` = cabin base span as fractions of length
	(rear, front); `cabin_top` the roof span."""
	m = Model(name)
	role, colour = ("paint", paint) if paint else ("body", "white")
	L, W = length, width
	z0, z1 = ride, ride + body_h
	m.frustum(-L / 2, L / 2, W, z0, z1, top_y0=-L / 2 + 0.15, top_y1=L / 2 - 0.25, top_w=W - 0.08, role=role, colour=colour)
	# Glass cabin and its roof.
	c0, c1 = cabin[0] * L, cabin[1] * L
	t0, t1 = cabin_top[0] * L, cabin_top[1] * L
	m.frustum(c0, c1, W - 0.12, z1, z1 + cabin_h, top_y0=t0, top_y1=t1, top_w=W - 0.34, role="glass", colour="glass")
	m.frustum(t0 - 0.02, t1 + 0.02, W - 0.3, z1 + cabin_h, z1 + cabin_h + 0.06, role=role, colour=colour)
	# Bumpers, lights.
	m.part(0, L / 2 + 0.03, z0 + 0.12, W - 0.1, 0.12, 0.22, "trim", "trim")
	m.part(0, -L / 2 - 0.03, z0 + 0.12, W - 0.1, 0.12, 0.22, "trim", "trim")
	for s in (-1, 1):
		m.part(s * (W / 2 - 0.25), L / 2 - 0.02, z1 - 0.18, 0.32, 0.08, 0.14, "light", "light")
		m.part(s * (W / 2 - 0.22), -L / 2 + 0.02, z1 - 0.18, 0.3, 0.08, 0.14, "tail", "tail")
	for sx in (-1, 1):
		for sy in (-1, 1):
			m.wheel(sx * (W / 2 - 0.12), sy * (L / 2 - 0.85), wheel_r, 0.26)
	if extras:
		extras(m, L, W, z1 + cabin_h + 0.06)
	return m


def pickup(name):
	m = car(name, length=5.2, width=1.9, ride=0.45, body_h=0.7, cabin_h=0.55, cabin=(0.0, 0.27), cabin_top=(0.03, 0.17), wheel_r=0.4)
	L, W = 5.2, 1.9
	z = 0.45 + 0.7
	for s in (-1, 1):
		m.part(s * (W / 2 - 0.05), -L * 0.25, z + 0.22, 0.1, L * 0.45, 0.45, "body", "white")
	m.part(0, -L / 2 + 0.06, z + 0.22, W, 0.1, 0.45, "body", "white")
	return m


def van(name):
	return car(name, length=4.9, width=1.95, ride=0.35, body_h=1.1, cabin_h=0.7, cabin=(-0.48, 0.32), cabin_top=(-0.48, 0.2), wheel_r=0.36)


def bus(name):
	m = Model(name)
	L, W = 11.0, 2.5
	m.frustum(-L / 2, L / 2, W, 0.45, 1.5, role="body", colour="white")
	m.frustum(-L / 2, L / 2, W, 1.5, 2.5, role="glass", colour="glass")
	m.frustum(-L / 2, L / 2, W, 2.5, 3.1, top_y0=-L / 2 + 0.1, top_y1=L / 2 - 0.1, top_w=W - 0.1, role="body", colour="white")
	for s in (-1, 1):
		m.part(s * (W / 2 - 0.3), L / 2 + 0.02, 0.9, 0.4, 0.08, 0.2, "light", "light")
		m.part(s * (W / 2 - 0.3), -L / 2 - 0.02, 0.9, 0.4, 0.08, 0.2, "tail", "tail")
	m.part(0, L / 2 + 0.03, 2.85, 1.6, 0.06, 0.3, "light", "light")
	for sx in (-1, 1):
		for y in (-L / 2 + 2.2, L / 2 - 2.0):
			m.wheel(sx * (W / 2 - 0.2), y, 0.5, 0.35)
	return m


def truck(name):
	m = Model(name)
	L, W = 8.0, 2.4
	m.frustum(L / 2 - 2.2, L / 2, W, 0.6, 2.0, role="body", colour="white")
	m.frustum(L / 2 - 2.0, L / 2 - 0.15, W - 0.1, 2.0, 3.0, top_y1=L / 2 - 0.6, role="glass", colour="glass")
	m.frustum(L / 2 - 2.05, L / 2 - 0.55, W - 0.2, 3.0, 3.1, role="body", colour="white")
	m.frustum(-L / 2, L / 2 - 2.35, W, 0.9, 3.6, role="paint", colour="cargo")
	m.part(0, 0, 0.75, 0.6, L - 0.5, 0.3, "trim", "trim")
	for s in (-1, 1):
		m.part(s * (W / 2 - 0.3), L / 2 + 0.02, 1.0, 0.4, 0.08, 0.2, "light", "light")
		m.part(s * (W / 2 - 0.3), -L / 2 - 0.02, 1.1, 0.4, 0.08, 0.2, "tail", "tail")
	for sx in (-1, 1):
		for y in (L / 2 - 1.3, -L / 2 + 1.6, -L / 2 + 2.8):
			m.wheel(sx * (W / 2 - 0.2), y, 0.5, 0.35)
	return m


def taxi_sign(m, L, W, top):
	m.part(0, 0, top + 0.12, 0.7, 0.25, 0.24, "light", "light")


def police_bar(m, L, W, top):
	m.part(-0.3, 0, top + 0.08, 0.55, 0.28, 0.16, "siren_red", "red")
	m.part(0.3, 0, top + 0.08, 0.55, 0.28, 0.16, "siren_blue", "blue")
	m.part(0, L / 2 - 0.6, 0.32 + 0.62 + 0.01, W - 0.2, 0.9, 0.02, "paint", "white")


MODELS = [
	("sedan", lambda n: car(n), "car", 1.0),
	("hatchback", lambda n: car(n, length=3.9, width=1.75, cabin=(-0.42, 0.18), cabin_top=(-0.40, 0.05), body_h=0.6, cabin_h=0.52), "car", 1.0),
	("suv", lambda n: car(n, length=4.7, width=1.9, ride=0.45, body_h=0.75, cabin_h=0.6, cabin=(-0.42, 0.2), cabin_top=(-0.42, 0.08), wheel_r=0.4), "car", 1.0),
	("sports", lambda n: car(n, length=4.4, width=1.95, ride=0.22, body_h=0.5, cabin_h=0.4, cabin=(-0.25, 0.12), cabin_top=(-0.18, 0.0), wheel_r=0.33), "car", 1.0),
	("pickup", lambda n: pickup(n), "car", 1.0),
	("van", lambda n: van(n), "van", 1.0),
	("taxi", lambda n: car(n, paint="yellow", extras=taxi_sign), "service", 1.0),
	("police", lambda n: car(n, paint="ink", extras=police_bar), "service", 1.0),
	("bus", lambda n: bus(n), "heavy", 1.0),
	("truck", lambda n: truck(n), "heavy", 1.0),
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
		x = (i % 5) * 6.0
		y = -(i // 5) * 14.0
		obj.location = (x, y, 0)
		curve = bpy.data.curves.new(label, "FONT")
		curve.body = label
		curve.size = 0.6
		curve.align_x = "CENTER"
		text = bpy.data.objects.new(label + "_label", curve)
		text.location = (x, y - 6.5, 0.05)
		scene.collection.objects.link(text)
	ground = bpy.data.meshes.new("ground")
	ground.from_pydata([(-6, -26, 0), (30, -26, 0), (30, 8, 0), (-6, 8, 0)], [], [(0, 1, 2, 3)])
	g = bpy.data.objects.new("ground", ground)
	gm = bpy.data.materials.new("ground_lineup")
	gm.diffuse_color = (0.5, 0.52, 0.5, 1.0)
	ground.materials.append(gm)
	scene.collection.objects.link(g)
	cam_data = bpy.data.cameras.new("cam")
	cam_data.lens = 35
	cam = bpy.data.objects.new("cam", cam_data)
	scene.collection.objects.link(cam)
	centre = Vector((12, -8, 0.5))
	cam.location = centre + Vector((22, 22, 18))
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
	for name, make, kind, _ in MODELS:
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
	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "vehicles.blend"))
	lineup(objs, os.path.join(OUT, "lineup.png"), labels)
	print("built %d models into %s" % (len(entries), OUT))


main()
