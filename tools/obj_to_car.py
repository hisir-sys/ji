#!/usr/bin/env python3
"""Turns the KeyShot Supra OBJ into a rigged GLB for the game: Body, Door_L/R, Wheel_XX(Spin_XX, Caliper_XX).

Usage: python3 tools/obj_to_car.py supra.obj supra.mtl assets/cars/Supra.glb      (needs numpy, shapely)
"""
import json, struct, sys, collections
import numpy as np
import shapely
from shapely.geometry import Polygon

SCALE = 3.85e-4                                  # model units to metres (about 4.5 m long)
AXLE_Y, FRONT_Z, REAR_Z, WHEEL_R = 762.0, 3189.0, -3241.0, 790.0
# door outline seen from the side, (z, y) in model units
DOOR = Polygon([(1530, 2025), (1425, 1750), (1520, 1550), (1538, 1250), (1425, 775), (1338, 540), (-1462, 615),
                (-1588, 662), (-1775, 1100), (-1885, 1475), (-1885, 1725), (-1838, 2000), (-1700, 2150),
                (-1700, 2775), (-1650, 2805), (-1025, 2895), (-590, 2880), (-155, 2800), (1100, 2060)])
HINGE_Z = 1450.0


def load(path):
    v, n, faces, group, mat = [], [], collections.defaultdict(list), "", ""
    for line in open(path, errors="replace"):
        if line.startswith("v "):
            v.append(line.split()[1:4])
        elif line.startswith("vn "):
            n.append(line.split()[1:4])
        elif line.startswith("g "):
            group = line[2:].strip()
        elif line.startswith("usemtl "):
            mat = line[7:].strip()
        elif line.startswith("f "):
            c = []
            for t in line.split()[1:]:
                p = t.split("/")
                a, b = int(p[0]), int(p[2])
                c.append((a - 1 if a > 0 else len(v) + a, b - 1 if b > 0 else len(n) + b))
            for i in range(1, len(c) - 1):
                faces[(group, mat)].append((c[0], c[i], c[i + 1]))
    return np.array(v, float), np.array(n, float), {k: np.array(f) for k, f in faces.items()}


# ------------------------------------------------------------------ materials
def material(group, mat, kd):
    """(glTF material name, colour rgba, metallic, roughness, emissive)"""
    r, g, b = kd
    # the MTL colours are screen colours; glTF wants linear ones
    col, metal, rough, glow, alpha, name = [r ** 2.2, g ** 2.2, b ** 2.2], 0.0, 0.5, None, 1.0, "trim"
    low = mat.lower()
    if group.startswith("window") and "glass basic" in low:
        name, col, alpha, metal, rough = "glass_window", [0.05, 0.08, 0.1], 0.32, 0.6, 0.02
    elif group in ("window3", "black2"):          # the window surrounds
        name, col, rough = "black_gloss", [0.01, 0.01, 0.01], 0.1
    elif "glass (solid) red" in low:
        name, col, rough, metal = "tail_light_red", [0.35, 0.004, 0.004], 0.06, 0.3
    elif "glass (solid) orange" in low:
        name, col, rough = "glass_orange", [0.8, 0.22, 0.0], 0.08
    elif "glass" in low:
        name, col, alpha, metal, rough = "glass_lamp", [0.85, 0.9, 0.95], 0.22, 0.9, 0.02
    elif "emissive" in low:
        name, rough, glow = "light", 0.2, [r * 0.6, g * 0.6, b * 0.6]
    elif group == "mirror" or mat == "mirror":
        name, col, metal, rough = "chrome", [0.9, 0.9, 0.92], 1.0, 0.03
    elif "paint metallic black" in low:
        name, col, metal, rough = "body_color", [0.012, 0.012, 0.015], 0.75, 0.22
    elif "paint metallic" in low:                  # the wheels
        name, col, metal, rough = "rim_paint", [0.6, 0.62, 0.65], 0.9, 0.28
    elif "steel" in low or "silver" in low:
        name, metal, rough = "metal", 0.95, 0.3
    elif "carbon" in low:
        name, col, metal, rough = "carbon", [0.018, 0.018, 0.02], 0.4, 0.22
    elif "leather" in low:
        name, col, rough = "leather", [0.16, 0.012, 0.014], 0.55
    elif "rubber" in low:
        name, col, rough = "tyre", [0.012, 0.012, 0.012], 0.88
    elif "plastic" in low:
        name, rough = "plastic", 0.6
    elif mat == "[Color A07]1":
        name, rough, metal = "caliper", 0.3, 0.3
    return (name, tuple(col) + (alpha,), metal, rough, tuple(glow) if glow else None)


# ------------------------------------------------------------------ cutting
def components(tris, weld):
    parent = {}
    def find(a):
        while parent.setdefault(a, a) != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    w = weld[tris[:, :, 0]]
    for t in w:
        for other in t[1:]:
            parent[find(other)] = find(t[0])
    labels = np.array([find(t[0]) for t in w])
    return [np.where(labels == k)[0] for k in np.unique(labels)]


def split_by_door(p, n):
    """Splits one triangle (3x3 positions, 3x3 normals) into the parts inside and outside the door outline."""
    flat = Polygon(p[:, [2, 1]])
    centre_in = DOOR.covers(shapely.Point(p[:, 2].mean(), p[:, 1].mean()))
    if flat.area < 1.0 or DOOR.covers(flat) or not DOOR.intersects(flat):
        return [(centre_in, p, n)]
    a, b, c = p[0][[2, 1]], p[1][[2, 1]], p[2][[2, 1]]
    basis = np.linalg.inv(np.column_stack([b - a, c - a]))
    cross = lambda u, v: u[0] * v[1] - u[1] * v[0]
    turn = cross(b - a, c - a)
    out = []
    for inside, region in ((True, flat.intersection(DOOR)), (False, flat.difference(DOOR))):
        for piece in shapely.get_parts(shapely.constrained_delaunay_triangles(region)):
            q = np.array(piece.exterior.coords)[:3]
            if Polygon(q).area < 0.5:
                continue
            if cross(q[1] - q[0], q[2] - q[0]) * turn < 0:    # keep the original winding
                q = q[::-1]
            uv = (q - a) @ basis.T
            bary = np.column_stack([1 - uv[:, 0] - uv[:, 1], uv[:, 0], uv[:, 1]])
            out.append((inside, bary @ p, bary @ n))
    return out


# ------------------------------------------------------------------ GLB
class Glb:
    def __init__(self):
        self.j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [], "meshes": [],
                  "materials": [], "accessors": [], "bufferViews": [], "buffers": []}
        self.bin = bytearray()
        self.mats = {}

    def material(self, m):
        if m not in self.mats:
            name, rgba, metal, rough, glow = m
            d = {"name": name, "doubleSided": True, "pbrMetallicRoughness":
                 {"baseColorFactor": [float(x) for x in rgba], "metallicFactor": metal, "roughnessFactor": rough}}
            if rgba[3] < 1:
                d["alphaMode"] = "BLEND"
            if glow:
                d["emissiveFactor"] = [float(x) for x in glow]
            if name == "body_color":
                d["extensions"] = {"KHR_materials_clearcoat": {"clearcoatFactor": 1.0, "clearcoatRoughnessFactor": 0.04}}
                self.j["extensionsUsed"] = ["KHR_materials_clearcoat"]
            self.mats[m] = len(self.j["materials"])
            self.j["materials"].append(d)
        return self.mats[m]

    def accessor(self, a, kind, target):
        data = a.tobytes()
        self.j["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data), "target": target})
        self.bin += data + b"\0" * (-len(data) % 4)
        d = {"bufferView": len(self.j["bufferViews"]) - 1, "count": len(a), "type": kind,
             "componentType": 5125 if a.dtype == np.uint32 else 5126}
        if kind == "VEC3":
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        self.j["accessors"].append(d)
        return len(self.j["accessors"]) - 1

    def node(self, name, parts=None, at=(0, 0, 0), parent=None):
        """parts: {material: [(positions 3x3 in model units, normals 3x3)]}; `at` is the pivot in model units."""
        d = {"name": name}
        here = np.array(at, float) * SCALE
        up = np.array(self.world[parent]) if parent is not None else np.zeros(3)
        d["translation"] = (here - up).tolist()
        if parts:
            prims = []
            for m, tris in parts.items():
                p = (np.concatenate([t[0] for t in tris]) * SCALE - here).astype(np.float32)
                n = np.concatenate([t[1] for t in tris])
                n = (n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)).astype(np.float32)
                _, first, index = np.unique(np.hstack([p, n]).round(5), axis=0, return_index=True, return_inverse=True)
                prims.append({"material": self.material(m), "indices": self.accessor(index.ravel().astype(np.uint32), "SCALAR", 34963),
                              "attributes": {"POSITION": self.accessor(p[first], "VEC3", 34962), "NORMAL": self.accessor(n[first], "VEC3", 34962)}})
            self.j["meshes"].append({"name": name, "primitives": prims})
            d["mesh"] = len(self.j["meshes"]) - 1
        self.j["nodes"].append(d)
        i = len(self.j["nodes"]) - 1
        self.world[i] = here.tolist()
        if parent is not None:
            self.j["nodes"][parent].setdefault("children", []).append(i)
        return i

    world = {}

    def save(self, path):
        self.j["buffers"] = [{"byteLength": len(self.bin)}]
        text = json.dumps(self.j, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(self.bin)))
            f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
            f.write(struct.pack("<II", len(self.bin), 0x004E4942) + self.bin)


def main(obj, mtl, out):
    kd, name = {}, ""
    for line in open(mtl, errors="replace"):
        if line.startswith("newmtl "):
            name = line[7:].strip()
        elif line.startswith("Kd "):
            kd[name] = [float(x) for x in line.split()[1:4]]
    v, n, faces = load(obj)
    weld = np.unique(v.round(1), axis=0, return_inverse=True)[1].ravel()
    bins = collections.defaultdict(lambda: collections.defaultdict(list))
    for (group, mat), tris in faces.items():
        m = material(group, mat, kd[mat])
        for comp in components(tris, weld):
            pts = v[tris[comp][:, :, 0]].reshape(-1, 3)
            lo, hi = pts.min(0), pts.max(0)
            mid = (lo + hi) / 2
            # anything that lies wholly inside a wheel's cylinder belongs to that wheel
            corner = None
            for z, end in ((FRONT_Z, "F"), (REAR_Z, "R")):
                far = np.hypot(pts[:, 2] - z, pts[:, 1] - AXLE_Y).max()
                if far < WHEEL_R and abs(mid[0]) > 1500 and (lo[0] > 1000 or hi[0] < -1000):
                    corner = end + ("L" if mid[0] > 0 else "R")
            for t in tris[comp]:
                p, nn = v[t[:, 0]], n[t[:, 1]]
                if corner:
                    part = ("caliper_" if m[0] == "caliper" else "spin_") + corner
                    bins[part][m].append((p, nn))
                    continue
                x = p[:, 0].mean()
                limit = 1650 if group in ("in", "[Leather Red Brown]") else 1300
                if abs(x) > limit:
                    side = "L" if x > 0 else "R"
                    for inside, q, qn in split_by_door(p, nn):
                        bins["door_" + side if inside else "body"][m].append((q, qn))
                else:
                    bins["body"][m].append((p, nn))

    glb = Glb()
    root = glb.node("Supra")
    glb.node("Body", bins["body"], parent=root)
    for side, sign in (("L", 1), ("R", -1)):
        glb.node("Door_" + side, bins["door_" + side], at=(sign * 2150, 0, HINGE_Z), parent=root)
    for corner in ("FL", "FR", "RL", "RR"):
        tyre = np.concatenate([t[0] for m, ts in bins["spin_" + corner].items() if m[0] == "tyre" for t in ts])
        centre = (tyre.min(0) + tyre.max(0)) / 2
        wheel = glb.node("Wheel_" + corner, at=centre, parent=root)
        glb.node("Spin_" + corner, bins["spin_" + corner], at=centre, parent=wheel)
        glb.node("Caliper_" + corner, bins.get("caliper_" + corner), at=centre, parent=wheel)
        print(corner, "centre (m)", (centre * SCALE).round(3))
    glb.save(out)
    print({k: sum(len(t) for t in d.values()) for k, d in bins.items()})


if __name__ == "__main__":
    main(*sys.argv[1:4])
