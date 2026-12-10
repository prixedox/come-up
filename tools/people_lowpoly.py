"""Turns a person glTF from make_person.py into Come Up's low-poly, flat-shaded look, in place.

    blender -b --factory-startup --python tools/people_lowpoly.py -- assets/people/man_jacket.gltf [...]

Each mesh is decimated to about its TARGET triangle count (skin weights and UVs carry over),
then shaded flat so the facets show. Blender's glTF import reorders and reorients bones, so the
skeleton is built again as make_person.py builds it: BodyMesh needs BodyParts.BONE_NAMES' order
and straight-up bones with no roll.
"""
import array
import json
import os
import sys

import bpy
from mathutils import Vector

# As in make_person.py and BodyParts.BONE_NAMES.
ENGINE_BONES = [
    "Pelvis", "Spine", "Chest", "Neck", "Head",
    "L_UpperArm", "L_Forearm", "L_Hand", "R_UpperArm", "R_Forearm", "R_Hand",
    "L_Thigh", "L_Shin", "L_Foot", "R_Thigh", "R_Shin", "R_Foot",
]
PARENT = {
    "Spine": "Pelvis", "Chest": "Spine", "Neck": "Chest", "Head": "Neck",
    "L_UpperArm": "Chest", "L_Forearm": "L_UpperArm", "L_Hand": "L_Forearm",
    "R_UpperArm": "Chest", "R_Forearm": "R_UpperArm", "R_Hand": "R_Forearm",
    "L_Thigh": "Pelvis", "L_Shin": "L_Thigh", "L_Foot": "L_Shin",
    "R_Thigh": "Pelvis", "R_Shin": "R_Thigh", "R_Foot": "R_Shin",
}

# Triangles kept per mesh, by the start of its name (MakeHuman's object names); others keep LOOSE.
TARGET = {"base": 1800, "high-poly": 120, "eyebrow": 60, "eyelash": 60}
LOOSE = 700
# Meshes under this many triangles are left as they are.
SMALL = 150


def target_for(name):
    # Blender names the objects "Human.<mesh>"; the body itself is just "Human".
    name = name.split(".", 1)[1] if "." in name else "base"
    for start, tris in TARGET.items():
        if name.lower().startswith(start):
            return tris
    return LOOSE


def rebuild_skeleton(old, meshes):
    heads = {b.name: (old.matrix_world @ b.head_local).copy() for b in old.data.bones}
    for m in meshes:
        world = m.matrix_world.copy()
        m.parent = None
        m.matrix_world = world
        for mod in [mod for mod in m.modifiers if mod.type == "ARMATURE"]:
            m.modifiers.remove(mod)
    bpy.data.objects.remove(old)
    data = bpy.data.armatures.new("Skeleton")
    skeleton = bpy.data.objects.new("Skeleton", data)
    bpy.context.scene.collection.objects.link(skeleton)
    bpy.context.view_layer.objects.active = skeleton
    bpy.ops.object.mode_set(mode="EDIT")
    for name in ENGINE_BONES:
        bone = data.edit_bones.new(name)
        bone.head = heads[name]
        bone.tail = heads[name] + Vector((0, 0, 0.08))
        bone.roll = 0.0
        if name in PARENT:
            bone.parent = data.edit_bones[PARENT[name]]
    bpy.ops.object.mode_set(mode="OBJECT")
    for m in meshes:
        mod = m.modifiers.new("Skeleton", "ARMATURE")
        mod.object = skeleton
        m.parent = skeleton
    return skeleton


def lowpoly(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    old = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    # Only the skinned meshes: the importer adds an Icosphere for drawing bones.
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.find_armature() == old]
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o not in meshes]:
        bpy.data.objects.remove(o)
    skeleton = rebuild_skeleton(old, meshes)
    for m in meshes:
        tris = sum(len(p.vertices) - 2 for p in m.data.polygons)
        if tris > SMALL:
            if m.data.shape_keys:
                m.shape_key_clear()
            mod = m.modifiers.new("Decimate", "DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = min(1.0, target_for(m.name) / tris)
            mod.use_symmetry = True
            mod.symmetry_axis = "X"
            bpy.context.view_layer.objects.active = m
            bpy.ops.object.modifier_apply(modifier=mod.name)
        for p in m.data.polygons:
            p.use_smooth = False
        after = sum(len(p.vertices) - 2 for p in m.data.polygons)
        print("LOWPOLY %s %s: %d -> %d" % (path, m.name, tris, after))
    bpy.ops.object.select_all(action="DESELECT")
    skeleton.select_set(True)
    for m in meshes:
        m.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLTF_SEPARATE",
                              export_texture_dir="textures", export_animations=False, export_skins=True,
                              export_yup=True, export_apply=False)
    engine_joint_order(path)


def engine_joint_order(path):
    """Blender's exporter lists joints child-by-name; Godot numbers bones in joint order, so put
    them back in ENGINE_BONES order: the joint list, the inverse binds and every vertex's joints."""
    with open(path) as f:
        gltf = json.load(f)
    bin_path = os.path.join(os.path.dirname(path), gltf["buffers"][0]["uri"])
    with open(bin_path, "rb") as f:
        data = bytearray(f.read())
    skin = gltf["skins"][0]
    names = [gltf["nodes"][j]["name"] for j in skin["joints"]]
    order = [names.index(n) for n in ENGINE_BONES]  # new index -> old index
    new_of = {old: new for new, old in enumerate(order)}
    skin["joints"] = [skin["joints"][old] for old in order]
    # Godot numbers a skeleton's bones by node index: put the bone nodes first, in ENGINE_BONES order.
    rank = {n: i for i, n in enumerate(ENGINE_BONES)}
    nodes = gltf["nodes"]
    new_order = sorted(range(len(nodes)), key=lambda i: (rank.get(nodes[i]["name"], len(rank)), i))
    index_of = {old: new for new, old in enumerate(new_order)}
    gltf["nodes"] = [nodes[old] for old in new_order]
    for node in gltf["nodes"]:
        if "children" in node:
            node["children"] = sorted(index_of[c] for c in node["children"])
    for scene in gltf["scenes"]:
        scene["nodes"] = [index_of[n] for n in scene["nodes"]]
    skin["joints"] = [index_of[j] for j in skin["joints"]]
    if "skeleton" in skin:
        skin["skeleton"] = index_of[skin["skeleton"]]

    def view(accessor_index):
        acc = gltf["accessors"][accessor_index]
        bv = gltf["bufferViews"][acc["bufferView"]]
        return bv.get("byteOffset", 0) + acc.get("byteOffset", 0), acc, bv

    start, acc, _ = view(skin["inverseBindMatrices"])
    mats = array.array("f", data[start:start + acc["count"] * 64])
    out = array.array("f")
    for old in order:
        out.extend(mats[old * 16:old * 16 + 16])
    data[start:start + acc["count"] * 64] = out.tobytes()
    done = set()
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            joints = prim["attributes"].get("JOINTS_0")
            if joints is None or joints in done:
                continue
            done.add(joints)
            start, acc, bv = view(joints)
            kind = "B" if acc["componentType"] == 5121 else "H"
            size = 1 if kind == "B" else 2
            stride = bv.get("byteStride", 4 * size)
            for i in range(acc["count"]):
                at = start + i * stride
                vals = array.array(kind, data[at:at + 4 * size])
                data[at:at + 4 * size] = array.array(kind, [new_of[v] for v in vals]).tobytes()
    with open(bin_path, "wb") as f:
        f.write(data)
    with open(path, "w") as f:
        json.dump(gltf, f, indent=1)


for arg in sys.argv[sys.argv.index("--") + 1:]:
    lowpoly(arg)
