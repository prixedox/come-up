"""Pushes what lies under clothing inwards in assets/people/*.gltf, so it never shows through the cloth: skin
under any garment, and trousers under an untucked top. Edits the .bin in place, once (asset.extras.tucked).

    blender -b --factory-startup --python tools/people/tuck_skin.py -- assets/people/*.gltf
Then: godot --headless --import
"""
import json
import sys

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

NOT_CLOTH = ("base", "eyebrow", "eyelashes", "high-poly", "short0", "afro", "bob", "ponytail", "long0")
TROUSERS = ("pants_wool", "cargo_pants")
UNTUCKED = ("sweater_fisherman", "Polo_t-shirt", "crude_male_shirt")
# Bones whose skin is never under cloth: a hand by the hip would count as inside the trousers.
BARE = ("Hand", "Finger", "Thumb", "Head")
# Metres: how far in covered points go, and how far under and over the cloth a point may lie to count as covered.
SKIN_IN, TROUSERS_IN = 0.016, 0.010
UNDER, OVER = 0.05, 0.02


def main(path):
    g = json.load(open(path))
    if g["asset"].get("extras", {}).get("tucked"):
        print("TUCK", path, "already done")
        return
    assert len(g["buffers"]) == 1
    bin_path = path.rsplit("/", 1)[0] + "/" + g["buffers"][0]["uri"]
    data = bytearray(open(bin_path, "rb").read())

    def read(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        kind = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a["componentType"]]
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        assert "byteStride" not in v
        out = np.frombuffer(data, kind, a["count"] * width, start).copy()
        return (out.reshape(-1, width) if width > 1 else out), start

    assert len(g["skins"]) == 1
    bones = [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]
    bare = np.array([any(w in b for w in BARE) for b in bones])
    meshes = {}
    for m in g["meshes"]:
        assert len(m["primitives"]) == 1, m["name"]
        p = m["primitives"][0]
        pos, start = read(p["attributes"]["POSITION"])
        joints, weights = (read(p["attributes"][k])[0] for k in ("JOINTS_0", "WEIGHTS_0"))
        main_bone = joints[np.arange(len(joints)), weights.argmax(1)]
        meshes[m["name"]] = dict(pos=pos, bare=bare[main_bone], start=start, acc=p["attributes"]["POSITION"],
                                 normal=read(p["attributes"]["NORMAL"])[0], tris=read(p["indices"])[0].reshape(-1, 3))

    def tuck(name, over, depth):
        trees = [BVHTree.FromPolygons(meshes[c]["pos"].tolist(), meshes[c]["tris"].tolist()) for c in over]
        m = meshes[name]
        # Points split along texture seams move together, along their shared normal.
        _, group = np.unique(np.round(m["pos"], 5), axis=0, return_inverse=True)
        group = group.reshape(-1)
        shared = np.zeros((group.max() + 1, 3))
        np.add.at(shared, group, m["normal"])
        shared /= np.maximum(np.linalg.norm(shared, axis=1, keepdims=True), 1e-9)
        n = shared[group]
        covered = np.zeros(len(group), bool)
        for i, (p, d) in enumerate(zip(m["pos"], n)):
            covered[i] = not m["bare"][i] and any(t.ray_cast(Vector(p - d * OVER), Vector(d), OVER + UNDER)[0] is not None for t in trees)
        m["pos"][covered] -= (n[covered] * depth).astype(np.float32)
        raw = m["pos"].astype(np.float32).tobytes()
        data[m["start"]:m["start"] + len(raw)] = raw
        a = g["accessors"][m["acc"]]
        a["min"], a["max"] = m["pos"].min(0).tolist(), m["pos"].max(0).tolist()
        return "%s %d/%d" % (name, covered.sum(), len(covered))

    cloth = [n for n in meshes if not n.startswith(NOT_CLOTH)]
    done = [tuck("base", cloth, SKIN_IN)]
    tops = [n for n in cloth if n in UNTUCKED]
    if tops:
        done += [tuck(n, tops, TROUSERS_IN) for n in cloth if n in TROUSERS]
    g["asset"].setdefault("extras", {})["tucked"] = True
    open(bin_path, "wb").write(data)
    json.dump(g, open(path, "w"), indent=1)
    print("TUCK", path, *done)


for f in sys.argv[sys.argv.index("--") + 1:]:
    main(f)
