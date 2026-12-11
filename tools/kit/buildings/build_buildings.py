"""Basic low-poly buildings for Come Up (and other games): one .glb per model, a .blend, kit.json and a line-up.

    blender -b --factory-startup --python buildings/build_buildings.py -- [out_dir]

Deterministic: the same script builds the same models. Conventions (see ../README.md): 1 unit = 1 m, origin at
ground level at the footprint's centre, the front (street side, door) faces +Y in Blender, which is -Z in Godot.
Materials are named "<role>_<colour>" (roles: wall, wall2, roof, trim, window, door, glass, metal, wood, sign), flat
colours, so a game can restyle by the role before the "_".
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else HERE

# The banknote palette (scripts/world/art_style.gd).
PAL = {
	"ink": "1b2630", "slate": "4a5c66", "concrete": "7f8b8a", "stone": "a7a89c", "pale": "cfc8b2", "paper": "e6dcc3",
	"wood": "6b4e3a", "brick": "8e4a3a", "terracotta": "b5684a", "ochre": "c49a5a", "sand": "d8c39a",
	"green": "3f6e5a", "moss": "4d6b45", "sage": "7d9a78", "teal": "4f7f86", "sky": "8fb3c0", "asphalt": "33383d",
	"white": "ece6d6", "red": "a8453a", "blue": "4d6f8c",
}
FLOOR = 3.0


def hex_rgba(h):
	h = PAL.get(h, h)
	return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)) + (1.0,)


class Model:
	"""One model's parts: boxes and prisms joined into a single mesh with role materials."""

	def __init__(self, name, colours):
		self.name = name
		self.colours = colours
		self.verts = []
		self.faces = []
		self.mats = []
		self.roles = []

	def _role(self, role):
		if role not in self.roles:
			self.roles.append(role)
		return self.roles.index(role)

	def poly(self, points, faces, role):
		base = len(self.verts)
		self.verts.extend(points)
		m = self._role(role)
		for f in faces:
			self.faces.append(tuple(base + i for i in f))
			self.mats.append(m)

	def box(self, cx, cy, z0, sx, sy, sz, role):
		x0, x1, y0, y1, z1 = cx - sx / 2, cx + sx / 2, cy - sy / 2, cy + sy / 2, z0 + sz
		p = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
		self.poly(p, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], role)

	def gable(self, cx, cy, z0, sx, sy, rise, role, along_x=True, over=0.4):
		"""A pitched roof over sx x sy, its ridge along X (or Y), eaves `over` past the walls."""
		x0, x1, y0, y1 = cx - sx / 2 - over, cx + sx / 2 + over, cy - sy / 2 - over, cy + sy / 2 + over
		t = z0 + rise
		if along_x:
			p = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, cy, t), (x1, cy, t)]
			self.poly(p, [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)], role)
		else:
			p = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (cx, y0, t), (cx, y1, t)]
			self.poly(p, [(1, 2, 5, 4), (3, 0, 4, 5), (0, 1, 4), (2, 3, 5), (0, 3, 2, 1)], role)

	def hip(self, cx, cy, z0, sx, sy, rise, role, over=0.4):
		x0, x1, y0, y1 = cx - sx / 2 - over, cx + sx / 2 + over, cy - sy / 2 - over, cy + sy / 2 + over
		inset = min(sx, sy) / 2 + over
		t = z0 + rise
		if sx >= sy:
			p = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0 + inset, cy, t), (x1 - inset, cy, t)]
			self.poly(p, [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)], role)
		else:
			p = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (cx, y0 + inset, t), (cx, y1 - inset, t)]
			self.poly(p, [(1, 2, 5, 4), (3, 0, 4, 5), (0, 1, 4), (2, 3, 5), (0, 3, 2, 1)], role)

	def spire(self, cx, cy, z0, size, rise, role):
		h = size / 2
		p = [(cx - h, cy - h, z0), (cx + h, cy - h, z0), (cx + h, cy + h, z0), (cx - h, cy + h, z0), (cx, cy, z0 + rise)]
		self.poly(p, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], role)

	def side_box(self, side, sx, sy, cx, cy, along, out, z, w, d, h, role):
		"""A box on wall `side` (f +Y, b -Y, l -X, r +X): `along` the wall from its middle, `out` from its face."""
		if side == "f":
			self.box(cx + along, cy + sy / 2 + out, z, w, d, h, role)
		elif side == "b":
			self.box(cx - along, cy - sy / 2 - out, z, w, d, h, role)
		elif side == "l":
			self.box(cx - sx / 2 - out, cy + along, z, d, w, h, role)
		else:
			self.box(cx + sx / 2 + out, cy - along, z, d, w, h, role)

	def window(self, side, sx, sy, cx, cy, along, z, w, h, role="window", frame="trim"):
		"""A pane on a frame plate a hand wider all round, a sill under it, a mullion down wide ones."""
		self.side_box(side, sx, sy, cx, cy, along, 0.02, z - 0.08, w + 0.24, 0.04, h + 0.2, frame)
		self.side_box(side, sx, sy, cx, cy, along, 0.05, z, w, 0.04, h, role)
		self.side_box(side, sx, sy, cx, cy, along, 0.1, z - 0.16, w + 0.36, 0.2, 0.1, frame)
		if w >= 0.9:
			self.side_box(side, sx, sy, cx, cy, along, 0.08, z, 0.07, 0.04, h, frame)

	def windows(self, sx, sy, z0, floors, role="window", gap=3.2, w=1.1, h=1.4, sides="fblr", skip_door=False,
			cx=0.0, cy=0.0, floor_h=FLOOR, sill=0.9):
		"""Framed windows on each wall named in `sides` (front +Y, back -Y, left -X, right +X), every `gap`."""
		for f in range(floors):
			z = z0 + f * floor_h + sill
			for side in sides:
				length = sx if side in "fb" else sy
				n = max(1, int((length - 1.0) // gap))
				step = length / n
				for i in range(n):
					a = -length / 2 + step * (i + 0.5)
					door_x = 0.0 if skip_door is True else skip_door
					if skip_door is not False and side == "f" and f == 0 and abs(a - door_x) < max(step * 0.6, 1.4):
						continue
					self.window(side, sx, sy, cx, cy, a, z, w, h, role)

	def drainpipes(self, sx, sy, h, cx=0.0, cy=0.0):
		for x in (-1, 1):
			for y in (-1, 1):
				self.box(cx + x * (sx / 2 + 0.08), cy + y * (sy / 2 - 0.3), 0.0, 0.14, 0.14, h, "metal")

	def roof_clutter(self, sx, sy, z, seed=0, hut=True, tank=False):
		"""What stands on a flat roof: AC units, vent pipes, a stair hut, a water tank."""
		r = (seed * 7919) % 97
		for i in range(2 + r % 3):
			x = (((r + i * 31) % 17) / 17.0 - 0.5) * (sx - 3.0)
			y = (((r + i * 13) % 11) / 11.0 - 0.5) * (sy - 3.0)
			self.box(x, y, z, 1.3, 0.9, 0.9, "metal")
			self.box(x, y, z + 0.9, 0.7, 0.7, 0.1, "trim")
		for i in range(2):
			self.box(-sx / 2 + 1.2 + i * 0.8, sy / 2 - 1.4, z, 0.18, 0.18, 1.2, "metal")
		if hut:
			self.box(sx / 2 - 2.0, -sy / 2 + 1.8, z, 2.6, 2.4, 2.5, "wall2")
			self.box(sx / 2 - 2.0, -sy / 2 + 1.8, z + 2.5, 2.9, 2.7, 0.15, "trim")
			self.box(sx / 2 - 2.0, -sy / 2 + 3.02, z, 0.9, 0.06, 2.0, "door")
		if tank:
			for x in (-0.6, 0.6):
				for y in (-0.6, 0.6):
					self.box(-sx / 4 + x, sy / 4 + y, z, 0.15, 0.15, 1.6, "metal")
			self.box(-sx / 4, sy / 4, z + 1.6, 1.8, 1.8, 1.8, "wood")
			self.spire(-sx / 4, sy / 4, z + 3.4, 1.9, 0.6, "metal")

	def parapet(self, sx, sy, z, hgt=0.9, t=0.3, role="trim", cx=0.0, cy=0.0):
		for (x, y, w, d) in ((0, sy / 2 - t / 2, sx, t), (0, -sy / 2 + t / 2, sx, t), (sx / 2 - t / 2, 0, t, sy),
				(-sx / 2 + t / 2, 0, t, sy)):
			self.box(cx + x, cy + y, z, w, d, hgt, role)

	def railing(self, x, y, z, length, along_x=True):
		"""A balcony railing: a top rail on posts every 0.9 m."""
		n = max(2, int(length / 1.5) + 1)
		for i in range(n):
			a = -length / 2 + length * i / (n - 1)
			self.box(x + (a if along_x else 0), y + (0 if along_x else a), z, 0.06, 0.06, 1.0, "metal")
		self.box(x, y, z + 1.0, length if along_x else 0.08, 0.08 if along_x else length, 0.08, "metal")

	def door(self, x, sy, role="door", w=1.1, h=2.1, cy=0.0, canopy=True):
		"""A door in a frame, a step before it and a small canopy over it."""
		y = cy + sy / 2
		self.box(x, y + 0.03, 0.0, w, 0.08, h, role)
		self.box(x, y + 0.07, h, w + 0.4, 0.14, 0.18, "trim")
		for e in (-1, 1):
			self.box(x + e * (w / 2 + 0.08), y + 0.06, 0.0, 0.16, 0.12, h, "trim")
		self.box(x, y + 0.3, 0.0, w + 0.8, 0.6, 0.16, "trim")
		if canopy:
			self.box(x, y + 0.5, h + 0.35, w + 1.0, 1.0, 0.1, "trim")

	def build(self):
		mesh = bpy.data.meshes.new(self.name)
		mesh.from_pydata(self.verts, [], self.faces)
		mesh.update()
		obj = bpy.data.objects.new(self.name, mesh)
		for role in self.roles:
			mat = bpy.data.materials.get(role + "_" + self.colours.get(role, role))
			if mat is None:
				mat = bpy.data.materials.new(role + "_" + self.colours.get(role, role))
				mat.diffuse_color = hex_rgba(self.colours.get(role, DEFAULT[role]))
				mat.use_nodes = True
				bsdf = mat.node_tree.nodes.get("Principled BSDF")
				bsdf.inputs["Base Color"].default_value = mat.diffuse_color
				bsdf.inputs["Roughness"].default_value = 0.4 if role in ("glass", "window") else 0.9
			mesh.materials.append(mat)
		for poly, m in zip(mesh.polygons, self.mats):
			poly.material_index = m
			poly.use_smooth = False
		bpy.context.scene.collection.objects.link(obj)
		# Role names on the glTF materials: export uses the material name, so rename to the bare role.
		return obj


DEFAULT = {"wall": "paper", "wall2": "pale", "roof": "terracotta", "trim": "white", "window": "ink", "door": "wood",
	"glass": "teal", "metal": "concrete", "wood": "wood", "sign": "ochre"}


# --- Models -----------------------------------------------------------------------------------------------------

def cottage(name, sx, sy, floors, wall, roof, porch=True, chimney=True):
	m = Model(name, {"wall": wall, "roof": roof, "trim": "white", "door": "wood"})
	h = floors * FLOOR
	m.box(0, 0, 0, sx, sy, 0.4, "trim")
	m.box(0, 0, 0.4, sx, sy, h - 0.4, "wall")
	m.gable(0, 0, h, sx, sy, sy * 0.45, "roof")
	m.windows(sx, sy, 0, floors, sides="fblr", skip_door=True, gap=2.8)
	m.door(0, sy)
	if porch:
		m.box(0, sy / 2 + 1.0, 0, 2.6, 2.0, 0.25, "trim")
		m.gable(0, sy / 2 + 1.0, 2.5, 2.4, 1.8, 0.8, "roof", along_x=False, over=0.2)
		for x in (-1.1, 1.1):
			m.box(x, sy / 2 + 1.8, 0.25, 0.18, 0.18, 2.25, "trim")
	if chimney:
		m.box(sx * 0.3, -sy * 0.15, h, 0.8, 0.8, sy * 0.45 + 0.9, "wall2")
		m.box(sx * 0.3, -sy * 0.15, h + sy * 0.45 + 0.9, 1.0, 1.0, 0.15, "trim")
	m.box(0, sy / 2 + 0.5, h - 0.1, sx + 0.8, 0.15, 0.15, "metal")
	m.box(0, -sy / 2 - 0.5, h - 0.1, sx + 0.8, 0.15, 0.15, "metal")
	return m, (sx, sy + (2 if porch else 0)), floors


def terrace(name, sx, sy, floors, wall, roof, shop=False, shutters="green"):
	"""A narrow town house; side walls blank so a row of them joins into a terrace."""
	m = Model(name, {"wall": wall, "roof": roof, "trim": "white", "door": "wood", "wood": shutters, "sign": "ochre"})
	h = floors * FLOOR
	m.box(0, 0, 0, sx, sy, h, "wall")
	m.gable(0, 0, h, sx, sy, sy * 0.55, "roof", over=0.25)
	m.box(0, sy / 2 + 0.15, h - 0.35, sx, 0.3, 0.35, "trim")
	first = 1 if shop else 0
	for f in range(first, floors):
		z = f * FLOOR + 0.9
		for a in (-sx / 4, sx / 4):
			m.box(a, sy / 2 + 0.03, z, 1.0, 0.08, 1.5, "window")
			m.box(a - 0.75, sy / 2 + 0.06, z, 0.4, 0.06, 1.5, "wood")
			m.box(a + 0.75, sy / 2 + 0.06, z, 0.4, 0.06, 1.5, "wood")
	m.windows(sx, sy, first * FLOOR, floors - first, sides="b", gap=2.6)
	if shop:
		m.box(0, sy / 2 + 0.03, 0.3, sx - 1.2, 0.08, 2.4, "glass")
		for i in range(int(sx // 1.6) + 1):
			m.box(-sx / 2 + 0.6 + i * (sx - 1.2) / max(1, int(sx // 1.6)), sy / 2 + 0.07, 0.3, 0.08, 0.1, 2.4, "trim")
		m.box(0, sy / 2 + 0.1, 0.0, sx - 1.0, 0.2, 0.3, "wall2")
		m.box(0, sy / 2 + 0.6, 2.8, sx - 0.4, 1.2, 0.12, "sign")
		m.box(0, sy / 2 + 0.08, 2.75, sx - 0.6, 0.1, 0.5, "sign")
	else:
		m.door(-sx / 4 + 0.2 if sx > 5 else 0, sy)
	return m, (sx, sy), floors


def canal(name, sx, sy, floors, wall, roof):
	m = Model(name, {"wall": wall, "roof": roof, "trim": "white", "door": "wood", "wood": "wood"})
	h = floors * FLOOR
	m.box(0, 0, 0, sx, sy, 0.8, "wall2")
	m.box(0, 0, 0.8, sx, sy, h - 0.8, "wall")
	m.gable(0, 0, h, sx, sy, sy * 0.5, "roof", along_x=False, over=0.3)
	m.windows(sx, sy, 0.8, floors, sides="fb", gap=2.4, floor_h=(h - 0.8) / floors)
	m.door(0, sy)
	for x in (-0.9, 0.9):
		pass
	# A timber balcony on the first floor.
	m.box(0, sy / 2 + 0.7, 3.6, sx * 0.7, 1.4, 0.15, "wood")
	m.box(0, sy / 2 + 1.35, 3.75, sx * 0.7, 0.08, 0.9, "wood")
	# Steps down to the water at the front.
	for i in range(3):
		m.box(0, sy / 2 + 0.3 + i * 0.35, 0, 1.6, 0.35, 0.8 - i * 0.25, "wall2")
	return m, (sx, sy + 1.4), floors


def desert(name, sx, sy, floors, wall, stair=True, tank=False, carport=False):
	m = Model(name, {"wall": wall, "wall2": "ochre", "trim": "sand", "door": "teal", "metal": "concrete", "wood": "wood"})
	h = floors * FLOOR + 0.3
	m.box(0, 0, 0, sx, sy, h, "wall")
	# Parapet round a flat roof.
	for (x, y, w, d) in ((0, sy / 2 - 0.15, sx, 0.3), (0, -sy / 2 + 0.15, sx, 0.3), (sx / 2 - 0.15, 0, 0.3, sy),
			(-sx / 2 + 0.15, 0, 0.3, sy)):
		m.box(x, y, h, w, d, 0.6, "wall")
	m.box(0, 0, h - 0.05, sx - 0.6, sy - 0.6, 0.1, "trim")
	m.roof_clutter(sx, sy, h, seed=len(name), hut=False)
	m.windows(sx, sy, 0, floors, sides="fblr", skip_door=True, gap=3.0, w=0.9, h=1.1)
	m.door(0, sy)
	m.box(0, sy / 2 + 0.6, 2.4, 2.4, 1.2, 0.15, "wall2")
	if stair and floors == 1:
		for i in range(8):
			m.box(sx / 2 + 0.6, -sy / 2 + 1.0 + i * 0.4, 0, 1.0, 0.4, (i + 1) * h / 8, "wall")
	if tank:
		m.box(-sx * 0.25, -sy * 0.2, h, 0.2, 0.2, 1.4, "metal")
		m.box(-sx * 0.25 + 1.2, -sy * 0.2, h, 0.2, 0.2, 1.4, "metal")
		m.box(-sx * 0.25 + 0.6, -sy * 0.2, h + 1.4, 2.0, 2.0, 1.6, "metal")
	if carport:
		m.box(-sx / 2 - 1.6, 0, 2.6, 3.2, sy * 0.8, 0.15, "wood")
		for y in (-sy * 0.35, sy * 0.35):
			m.box(-sx / 2 - 3.0, y, 0, 0.15, 0.15, 2.6, "wood")
	w = sx + (3.2 if carport else 0) + (1.2 if stair and floors == 1 else 0)
	return m, (w, sy + 1.2), floors


def villa(name, sx, sy, wall, roof, pool=False, hip=False):
	m = Model(name, {"wall": wall, "roof": roof, "trim": "white", "glass": "teal", "door": "wood", "metal": "sky",
		"wall2": "stone"})
	m.box(0, 0, 0, sx + 2, sy + 2, 0.5, "wall2")
	m.box(-sx * 0.15, -sy * 0.1, 0.5, sx * 0.7, sy * 0.8, FLOOR, "wall")
	m.box(sx * 0.2, sy * 0.05, 0.5, sx * 0.6, sy * 0.6, 2 * FLOOR, "wall")
	if hip:
		m.hip(-sx * 0.15, -sy * 0.1, 0.5 + FLOOR, sx * 0.7, sy * 0.8, 2.0, "roof")
		m.hip(sx * 0.2, sy * 0.05, 0.5 + 2 * FLOOR, sx * 0.6, sy * 0.6, 2.2, "roof")
	else:
		m.box(-sx * 0.15, -sy * 0.1, 0.5 + FLOOR, sx * 0.7 + 0.6, sy * 0.8 + 0.6, 0.3, "trim")
		m.box(sx * 0.2, sy * 0.05, 0.5 + 2 * FLOOR, sx * 0.6 + 0.6, sy * 0.6 + 0.6, 0.3, "trim")
	# Big glass fronts.
	m.box(sx * 0.2, sy * 0.35 + 0.04, 0.8, sx * 0.5, 0.08, 2.3, "glass")
	m.box(sx * 0.2, sy * 0.35 + 0.04, 0.8 + FLOOR, sx * 0.5, 0.08, 2.3, "glass")
	m.box(-sx * 0.15, sy * 0.3 + 0.04, 0.8, sx * 0.4, 0.08, 2.2, "glass")
	m.windows(sx * 0.6, sy * 0.6, 0.5, 2, sides="blr", cx=sx * 0.2, cy=sy * 0.05)
	if pool:
		m.box(-sx * 0.2, sy / 2 + 0.2, 0.36, sx * 0.45, 3.0, 0.16, "metal")
	return m, (sx + 2, sy + 2), 2


def chapel(name, big=False):
	sx, sy = (10, 20) if big else (7, 12)
	m = Model(name, {"wall": "paper", "roof": "slate", "trim": "stone", "door": "wood", "window": "teal", "wall2": "stone"})
	h = 7.0 if big else 5.0
	m.box(0, 0, 0, sx, sy, 0.5, "wall2")
	m.box(0, 0, 0.5, sx, sy, h - 0.5, "wall")
	m.gable(0, 0, h, sx, sy, sx * 0.6, "roof", along_x=False)
	for i in range(3 if big else 2):
		y = -sy / 2 + sy * (i + 1) / (4 if big else 3)
		for x in (-sx / 2 - 0.03, sx / 2 + 0.03):
			m.box(x, y, 1.6, 0.08, 1.0, 3.0 if big else 2.2, "window")
	tower = 4.5 if big else 2.4
	ty = sy / 2 - tower / 2
	top = h + (9.0 if big else 3.5)
	m.box(0, ty, 0, tower, tower, top, "wall")
	m.box(0, ty, top, tower + 0.3, tower + 0.3, 0.3, "trim")
	m.spire(0, ty, top + 0.3, tower, 9.0 if big else 4.0, "roof")
	m.door(0, sy, w=1.6 if big else 1.2, h=3.0 if big else 2.4)
	m.box(0, sy / 2 + 0.05, (top - 2.5), 1.0, 0.08, 1.0, "trim")
	return m, (sx, sy), 1


def town_shop(name, sx, sy, wall, awning):
	m = Model(name, {"wall": wall, "roof": "slate", "trim": "white", "glass": "teal", "door": "wood", "sign": awning,
		"wall2": "stone"})
	h = 4.2
	m.box(0, 0, 0, sx, sy, h, "wall")
	m.box(0, 0, h, sx + 0.3, sy + 0.3, 0.3, "trim")
	m.box(0, sy / 2 + 0.03, 0.4, sx - 2.0, 0.08, 2.4, "glass")
	m.door(sx / 2 - 1.2, sy)
	# Sloped awning and a sign board above it.
	m.poly([(-sx / 2, sy / 2, 3.2), (sx / 2, sy / 2, 3.2), (sx / 2, sy / 2 + 1.6, 2.6), (-sx / 2, sy / 2 + 1.6, 2.6)],
		[(0, 1, 2, 3)], "sign")
	m.box(0, sy / 2 + 0.1, 3.5, sx * 0.7, 0.15, 0.7, "sign")
	m.windows(sx, sy, 0, 1, sides="b", gap=3.0)
	return m, (sx, sy + 1.6), 1


def tower(name, sx, sy, floors, wall, glass, crown="flat", steps=1):
	m = Model(name, {"wall": wall, "glass": glass, "trim": "pale", "metal": "concrete", "door": "ink", "wall2": "slate"})
	z = 0.0
	ws, wd = sx, sy
	per = floors // steps
	for s in range(steps):
		n = per if s < steps - 1 else floors - per * (steps - 1)
		h = n * 3.4
		m.box(0, 0, z, ws, wd, h, "wall")
		# Glass bands on every floor, on all four sides.
		for f in range(n):
			zz = z + f * 3.4 + 0.9
			m.box(0, wd / 2 + 0.03, zz, ws - 1.2, 0.08, 2.0, "glass")
			m.box(0, -wd / 2 - 0.03, zz, ws - 1.2, 0.08, 2.0, "glass")
			m.box(ws / 2 + 0.03, 0, zz, 0.08, wd - 1.2, 2.0, "glass")
			m.box(-ws / 2 - 0.03, 0, zz, 0.08, wd - 1.2, 2.0, "glass")
		# Vertical fins every 3 m on each face, the facade's rhythm.
		for side in "fblr":
			length = ws if side in "fb" else wd
			nf = max(2, int(length // 3.0))
			for i in range(nf + 1):
				m.side_box(side, ws, wd, 0, 0, -length / 2 + length * i / nf, 0.12, z, 0.22, 0.25, h, "trim")
		z += h
		m.box(0, 0, z, ws + 0.4, wd + 0.4, 0.4, "trim")
		z += 0.4
		ws, wd = ws * 0.72, wd * 0.72
	if crown == "plant":
		m.box(-ws * 0.2, 0, z, ws * 0.5, wd * 0.6, 2.4, "metal")
		m.box(ws * 0.3, wd * 0.2, z, 1.2, 1.2, 4.0, "metal")
		m.parapet(ws, wd, z, 1.0, 0.3, "trim")
		m.box(ws * 0.25, -wd * 0.25, z, 0.2, 0.2, 9.0, "metal")
	elif crown == "spire":
		m.box(0, 0, z, ws * 0.6, wd * 0.6, 3.0, "wall2")
		m.spire(0, 0, z + 3.0, ws * 0.6, 10.0, "metal")
	elif crown == "slant":
		m.poly([(-ws / 2, -wd / 2, z), (ws / 2, -wd / 2, z), (ws / 2, wd / 2, z), (-ws / 2, wd / 2, z),
			(-ws / 2, -wd / 2, z + 1), (ws / 2, -wd / 2, z + 1), (ws / 2, wd / 2, z + 7), (-ws / 2, wd / 2, z + 7)],
			[(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], "glass")
	m.box(0, sy / 2 + 0.05, 0, 3.0, 0.1, 3.0, "door")
	m.box(0, sy / 2 + 1.5, 3.4, 7.0, 3.0, 0.3, "trim")
	for x in (-3.2, 3.2):
		m.box(x, sy / 2 + 2.8, 0, 0.25, 0.25, 3.4, "metal")
	return m, (sx, sy), floors


def apartment(name, sx, sy, floors, wall, shops=False):
	m = Model(name, {"wall": wall, "wall2": "stone", "trim": "white", "glass": "teal", "door": "wood", "metal": "slate",
		"sign": "ochre"})
	h = floors * FLOOR
	m.box(0, 0, 0, sx, sy, h, "wall")
	m.box(0, 0, h, sx + 0.3, sy + 0.3, 0.4, "trim")
	m.parapet(sx + 0.3, sy + 0.3, h + 0.4, 0.6, 0.25, "trim")
	m.roof_clutter(sx, sy, h + 0.4, seed=len(name) + floors, tank=floors >= 6)
	m.drainpipes(sx, sy, h)
	m.box(0, 0, 0, sx + 0.2, sy + 0.2, 0.6, "wall2")
	first = 1 if shops else 0
	m.windows(sx, sy, first * FLOOR, floors - first, sides="fblr", gap=3.0, skip_door=-sx / 2 + 2.0)
	for f in range(max(first, 1), floors):
		m.box(0, sy / 2 + 0.06, f * FLOOR - 0.1, sx, 0.12, 0.12, "trim")
		for a in range(-int(sx // 8) + 1, int(sx // 8), 2):
			x = a * 4.0
			m.box(x, sy / 2 + 0.7, f * FLOOR, 3.0, 1.4, 0.15, "wall2")
			m.railing(x, sy / 2 + 1.36, f * FLOOR + 0.15, 3.0)
			for e in (-1, 1):
				m.railing(x + e * 1.47, sy / 2 + 0.7, f * FLOOR + 0.15, 1.3, along_x=False)
	if shops:
		m.box(0, sy / 2 + 0.03, 0.3, sx - 2.0, 0.08, 2.4, "glass")
		for i in range(int(sx // 2.0)):
			m.box(-sx / 2 + 1.0 + i * (sx - 2.0) / max(1, int(sx // 2.0) - 1), sy / 2 + 0.07, 0.3, 0.1, 0.1, 2.4, "trim")
		m.box(0, sy / 2 + 0.6, 2.9, sx - 1.0, 1.2, 0.12, "sign")
	m.door(-sx / 2 + 2.0, sy, canopy=not shops)
	return m, (sx, sy + 1.4), floors


def oldtown(name, sx, sy, floors, wall, shop=True):
	m = Model(name, {"wall": wall, "wall2": "stone", "trim": "pale", "glass": "teal", "door": "wood", "roof": "slate",
		"sign": "red"})
	h = floors * FLOOR + 0.6
	m.box(0, 0, 0, sx, sy, h, "wall")
	m.box(0, 0, h, sx + 0.6, sy + 0.6, 0.5, "trim")
	m.box(0, 0, h - 0.4, sx + 0.3, sy + 0.3, 0.25, "trim")
	m.box(0, 0, h + 0.5, sx - 0.4, sy - 0.4, 1.2, "roof")
	m.box(sx * 0.3, -sy * 0.2, h + 0.5, 0.9, 0.9, 2.4, "wall2")
	m.box(sx * 0.3, -sy * 0.2, h + 2.9, 1.1, 1.1, 0.15, "trim")
	m.drainpipes(sx, sy, h)
	m.box(0, 0, 0, sx + 0.2, sy + 0.2, 0.5, "wall2")
	for f in range(1, floors):
		m.box(0, sy / 2 + 0.1, f * FLOOR + 0.3, sx, 0.2, 0.2, "trim")
	m.windows(sx, sy, FLOOR + 0.3, floors - 1, sides="fb", gap=2.4, w=1.0, h=1.7)
	if shop:
		m.box(0, sy / 2 + 0.03, 0.3, sx - 1.6, 0.08, 2.5, "glass")
		for i in range(4):
			m.box(-sx / 2 + 0.8 + i * (sx - 1.6) / 3, sy / 2 + 0.07, 0.3, 0.1, 0.1, 2.5, "trim")
		m.box(0, sy / 2 + 0.1, 3.0, sx - 0.4, 0.15, 0.6, "sign")
		# A striped awning over the shopfront.
		m.poly([(-sx / 2 + 0.3, sy / 2 + 0.1, 2.95), (sx / 2 - 0.3, sy / 2 + 0.1, 2.95), (sx / 2 - 0.3, sy / 2 + 1.4, 2.4),
			(-sx / 2 + 0.3, sy / 2 + 1.4, 2.4)], [(0, 1, 2, 3)], "sign")
	m.door(sx / 2 - 1.0, sy, canopy=not shop)
	return m, (sx, sy), floors


def warehouse(name, sx, sy, wall, sawtooth=True):
	m = Model(name, {"wall": wall, "roof": "slate", "trim": "concrete", "door": "teal", "metal": "concrete", "glass": "sky"})
	h = 8.0
	m.box(0, 0, 0, sx, sy, h, "wall")
	if sawtooth:
		n = int(sx // 6)
		step = sx / n
		for i in range(n):
			x0 = -sx / 2 + i * step
			m.poly([(x0, -sy / 2, h), (x0 + step, -sy / 2, h), (x0 + step, sy / 2, h), (x0, sy / 2, h),
				(x0, -sy / 2, h + 2.6), (x0, sy / 2, h + 2.6)], [(0, 1, 4), (3, 5, 2), (1, 2, 5, 4), (0, 4, 5, 3)], "roof")
			m.box(x0 + 0.05, 0, h, 0.1, sy - 1.0, 2.4, "glass")
	else:
		m.gable(0, 0, h, sx, sy, 3.0, "roof", over=0.3)
	for i in range(int(sx // 8)):
		x = -sx / 2 + 4 + i * 8
		m.box(x, sy / 2 + 0.05, 0, 4.0, 0.1, 4.5, "door")
		m.box(x, sy / 2 + 1.0, 4.7, 5.0, 2.0, 0.2, "metal")
	m.box(0, 0, 0, sx + 1, sy + 1, 0.3, "trim")
	m.drainpipes(sx, sy, h)
	for i in range(int(sx // 8)):
		x = -sx / 2 + 4 + i * 8
		for k in range(5):
			m.box(x, sy / 2 + 0.11, 0.6 + k * 0.85, 4.0, 0.04, 0.08, "trim")
	m.box(0, sy / 2 + 0.05, h - 1.6, sx * 0.4, 0.12, 1.0, "sign")
	return m, (sx + 1, sy + 2), 2


def gas_station(name):
	m = Model(name, {"wall": "paper", "roof": "red", "trim": "white", "glass": "teal", "metal": "concrete", "sign": "ochre",
		"door": "ink"})
	m.box(0, 0, 0, 18, 14, 0.2, "metal")
	m.box(0, -4.0, 0.2, 9, 5, 3.6, "wall")
	m.box(0, -1.5 + 0.03, 0.6, 6, 0.08, 2.2, "glass")
	m.box(0, -4.0, 3.8, 9.4, 5.4, 0.3, "trim")
	m.box(0, 3.5, 4.8, 14, 7, 0.8, "roof")
	for x in (-4.5, 4.5):
		m.box(x, 3.5, 0.2, 0.4, 0.4, 4.6, "trim")
	for x in (-3, 3):
		m.box(x, 3.5, 0.2, 0.9, 0.6, 1.5, "metal")
	m.box(7.5, 6.0, 0.2, 0.3, 0.3, 6.0, "metal")
	m.box(7.5, 6.0, 6.2, 2.4, 0.3, 1.6, "sign")
	return m, (18, 14), 1


def motel(name):
	sx, sy = 30, 10
	m = Model(name, {"wall": "sand", "roof": "terracotta", "trim": "white", "door": "teal", "metal": "slate", "sign": "red",
		"wall2": "ochre"})
	m.box(0, 0, 0, sx, sy, 2 * FLOOR, "wall")
	m.gable(0, 0, 2 * FLOOR, sx, sy, 2.2, "roof", over=0.5)
	m.box(0, sy / 2 + 0.9, FLOOR, sx, 1.8, 0.2, "wall2")
	m.box(0, sy / 2 + 1.75, FLOOR + 0.2, sx, 0.08, 1.0, "metal")
	for i in range(8):
		x = -sx / 2 + 2 + i * 3.7
		m.box(x, sy / 2 + 0.04, 0, 1.0, 0.1, 2.1, "door")
		m.box(x, sy / 2 + 0.04, FLOOR, 1.0, 0.1, 2.1, "door")
		m.box(x + 1.4, sy / 2 + 0.04, 0.9, 1.0, 0.08, 1.2, "window")
		m.box(x + 1.4, sy / 2 + 0.04, FLOOR + 0.9, 1.0, 0.08, 1.2, "window")
	m.box(sx / 2 + 2, sy / 2, 0, 0.3, 0.3, 7.0, "metal")
	m.box(sx / 2 + 2, sy / 2, 7.0, 0.3, 3.0, 2.0, "sign")
	return m, (sx + 4, sy + 2), 2


def farm(name, barn=False):
	if barn:
		m = Model(name, {"wall": "red", "roof": "slate", "trim": "white", "door": "wood"})
		sx, sy = 10, 16
		m.box(0, 0, 0, sx, sy, 5.0, "wall")
		m.gable(0, 0, 5.0, sx, sy, 4.0, "roof", along_x=False, over=0.4)
		m.box(0, sy / 2 + 0.05, 0, 4.0, 0.1, 4.2, "door")
		m.box(0, sy / 2 + 0.08, 0, 4.2, 0.06, 4.4, "trim")
		m.box(0, sy / 2 + 0.05, 5.8, 1.6, 0.1, 1.4, "door")
		return m, (sx, sy), 1
	m, fp, fl = cottage(name, 12, 9, 2, "paper", "slate", porch=True)
	return m, fp, fl


MODELS = [
	("cottage_a", lambda n: cottage(n, 8, 7, 1, "paper", "terracotta"), "home", "village"),
	("cottage_b", lambda n: cottage(n, 9, 8, 2, "sand", "brick", porch=False), "home", "village"),
	("farmhouse", lambda n: farm(n), "home", "farm"),
	("barn", lambda n: farm(n, barn=True), "farm", "farm"),
	("harbour_a", lambda n: terrace(n, 6, 10, 3, "ochre", "terracotta", shutters="green"), "home", "harbour"),
	("harbour_b", lambda n: terrace(n, 6, 10, 3, "paper", "terracotta", shutters="blue"), "home", "harbour"),
	("harbour_c", lambda n: terrace(n, 7, 10, 4, "terracotta", "brick", shop=True, shutters="green"), "shop", "harbour"),
	("canal_a", lambda n: canal(n, 7, 9, 2, "brick", "slate"), "home", "delta"),
	("canal_b", lambda n: canal(n, 7, 9, 3, "pale", "terracotta"), "home", "delta"),
	("desert_a", lambda n: desert(n, 10, 9, 1, "sand"), "home", "desert"),
	("desert_b", lambda n: desert(n, 12, 10, 2, "ochre", stair=False, tank=True), "home", "desert"),
	("desert_c", lambda n: desert(n, 10, 10, 1, "paper", stair=False, carport=True), "home", "desert"),
	("villa_a", lambda n: villa(n, 16, 12, "white", "slate", pool=True), "home", "villas"),
	("villa_b", lambda n: villa(n, 15, 12, "sand", "terracotta", hip=True), "home", "villas"),
	("chapel", lambda n: chapel(n), "church", "village"),
	("church", lambda n: chapel(n, big=True), "church", "town"),
	("town_shop_a", lambda n: town_shop(n, 10, 8, "paper", "green"), "shop", "town"),
	("town_shop_b", lambda n: town_shop(n, 9, 8, "brick", "red"), "shop", "town"),
	("tower_a", lambda n: tower(n, 20, 20, 16, "concrete", "teal", "plant", steps=2), "office", "downtown"),
	("tower_b", lambda n: tower(n, 18, 18, 10, "pale", "sky", "spire"), "office", "downtown"),
	("tower_c", lambda n: tower(n, 22, 16, 20, "slate", "teal", "slant", steps=3), "office", "downtown"),
	("apartment_a", lambda n: apartment(n, 24, 12, 5, "sand"), "flats", "city"),
	("apartment_b", lambda n: apartment(n, 20, 12, 6, "brick", shops=True), "flats", "city"),
	("oldtown_a", lambda n: oldtown(n, 10, 12, 3, "terracotta"), "shop", "old_town"),
	("oldtown_b", lambda n: oldtown(n, 9, 12, 4, "ochre"), "shop", "old_town"),
	("warehouse_a", lambda n: warehouse(n, 30, 20, "blue"), "works", "docks"),
	("warehouse_b", lambda n: warehouse(n, 24, 16, "brick", sawtooth=False), "works", "docks"),
	("gas_station", lambda n: gas_station(n), "shop", "road"),
	("motel", lambda n: motel(n), "shop", "road"),
]


def clear():
	bpy.ops.wm.read_factory_settings(use_empty=True)


def export(obj, path):
	bpy.ops.object.select_all(action="DESELECT")
	obj.select_set(True)
	bpy.context.view_layer.objects.active = obj
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
		export_yup=True, export_materials="EXPORT")


def lineup(objs, path, labels):
	"""Every model in rows, names under them, a three-quarter view from the front-right, flat Workbench light."""
	scene = bpy.context.scene
	x, row_y, row_depth, width = 0.0, 0.0, 0.0, 170.0
	for obj, label in zip(objs, labels):
		bb = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
		sx = max(v.x for v in bb) - min(v.x for v in bb)
		sy = max(v.y for v in bb) - min(v.y for v in bb)
		if x + sx > width:
			x = 0.0
			row_y -= row_depth + 14.0
			row_depth = 0.0
		obj.location = (x + sx / 2, row_y, 0)
		row_depth = max(row_depth, sy)
		curve = bpy.data.curves.new(label, "FONT")
		curve.body = label
		curve.size = 2.2
		curve.align_x = "CENTER"
		text = bpy.data.objects.new(label + "_label", curve)
		text.location = (x + sx / 2, row_y + sy / 2 + 2.5, 0.05)
		text.rotation_euler = (0, 0, math.pi)
		scene.collection.objects.link(text)
		x += sx + 8.0
	ground = bpy.data.meshes.new("ground")
	ground.from_pydata([(-20, -260, 0), (200, -260, 0), (200, 60, 0), (-20, 60, 0)], [], [(0, 1, 2, 3)])
	g = bpy.data.objects.new("ground", ground)
	gm = bpy.data.materials.new("ground_lineup")
	gm.diffuse_color = hex_rgba("sage")
	ground.materials.append(gm)
	scene.collection.objects.link(g)
	cam_data = bpy.data.cameras.new("cam")
	cam_data.lens = 32
	cam = bpy.data.objects.new("cam", cam_data)
	scene.collection.objects.link(cam)
	centre = Vector((85, row_y / 2 - 10, 0))
	cam.location = centre + Vector((60, 190, 150))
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
	clear()
	os.makedirs(OUT, exist_ok=True)
	entries, objs, labels = [], [], []
	for name, make, kind, style in MODELS:
		model, footprint, floors = make(name)
		obj = model.build()
		tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
		bb = [Vector(c) for c in obj.bound_box]
		height = max(v.z for v in bb)
		# glTF material names carry the role only, so ArtStyle and the game can restyle by role.
		export(obj, os.path.join(OUT, name + ".glb"))
		entries.append({"name": name, "file": name + ".glb", "kind": kind, "style": style,
			"footprint": [math.ceil(footprint[0]), math.ceil(footprint[1])], "height": round(height, 1), "floors": floors,
			"tris": tris})
		objs.append(obj)
		labels.append("%s  %d tris" % (name, tris))
	with open(os.path.join(OUT, "kit.json"), "w") as f:
		json.dump(entries, f, indent=1)
	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "buildings.blend"))
	lineup(objs, os.path.join(OUT, "lineup.png"), labels)
	print("built %d models into %s" % (len(entries), OUT))


main()
