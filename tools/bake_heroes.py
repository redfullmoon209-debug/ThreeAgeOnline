"""Run with bpy 5.3, numpy, and a directory of {Child,Preteen,Adult}_{M,F}_Modular.blend.

The *_Body reference is the uncut, weighted equivalent of the six slices.
Use it once to avoid open seams and duplicate skin at elbows and waist.
"""
import sys
import struct
from pathlib import Path
import zlib
import bpy
import bmesh
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "assets/heroes"
AGES = ("Child", "Preteen", "Adult")


def joint(name):
    if name.startswith("DEF-spine"):
        return 0 if name == "DEF-spine" else 2 if name >= "DEF-spine.005" else 1
    if name.startswith("DEF-pelvis"):
        return 0
    if name.startswith(("DEF-shoulder", "DEF-breast")):
        return 1
    base = 3 if ".R" in name else 9
    for index, part in enumerate(("upper_arm", "forearm", "hand", "thigh", "shin", "foot", "toe")):
        if name.startswith("DEF-" + part):
            return base + min(5, index)
    return base + 2  # fingers and palms


def reduce_mesh(source, target):
    obj = source.copy()
    obj.data = source.data.copy()
    bpy.context.scene.collection.objects.link(obj)
    obj.modifiers.clear()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.00001)
    bm.to_mesh(obj.data)
    bm.free()
    mod = obj.modifiers.new('runtime topology', 'DECIMATE')
    mod.ratio = target / len(obj.data.polygons)
    mod.use_collapse_triangulate = True
    geo = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    geo.calc_loop_triangles()
    verts = np.array([obj.matrix_world @ v.co for v in geo.vertices])
    tris = np.array([tuple(t.vertices) for t in geo.loop_triangles], dtype='<i4')
    weight = np.zeros((len(verts), 15))
    groups = [joint(g.name) for g in obj.vertex_groups]
    for i, v in enumerate(geo.vertices):
        for g in v.groups:
            weight[i, groups[g.group]] += g.weight
    assert np.all(weight.sum(axis=1) > 0)
    weight /= weight.sum(axis=1, keepdims=True)
    return verts, tris, weight


def face_depth(vertices, tri, top, width, height):
    # Project the eyes and brows on the actual curved head, including the low LOD.
    grid = np.full((41, 41), -1., dtype='<f4')
    scaled = vertices.copy()
    scaled[:, 0] = 20 + 20 * scaled[:, 0] / width
    scaled[:, 1] = 40 * (top - scaled[:, 1]) / height
    for a, b, c in scaled[tri[scaled[tri, 1].min(axis=1) <= 40]]:
        lower = np.maximum(np.ceil(np.minimum(np.minimum(a,b),c)).astype(int), 0)
        upper = np.minimum(np.floor(np.maximum(np.maximum(a,b),c)).astype(int), 40)
        if (upper[:2] < lower[:2]).any():
            continue
        d, e = b-a, c-a
        denom = d[0]*e[1] - d[1]*e[0]
        if abs(denom) < 1e-9:
            continue
        for row in range(lower[1], upper[1]+1):
            for col in range(lower[0], upper[0]+1):
                u = ((col-a[0])*e[1] - (row-a[1])*e[0])/denom
                v = (d[0]*(row-a[1]) - d[1]*(col-a[0]))/denom
                if u >= -1e-6 and v >= -1e-6 and u+v <= 1.000001:
                    grid[row, col] = max(grid[row, col], a[2]+u*d[2]+v*e[2])
    return grid


def convert(key, age, lod):
    obj = bpy.data.objects[key + "_Body"]
    rig = bpy.data.objects[key + "_rig"]
    v, t, w = reduce_mesh(obj, 3700 if lod else 18200)
    bones = ["spine", "spine.001", "spine.005"]
    for side in "RL":
        bones += [b + "." + side for b in ("upper_arm", "forearm", "hand", "thigh", "shin", "foot")]
    rest = np.array([rig.matrix_world @ rig.data.bones['DEF-' + b].head_local for b in bones])
    factor = (.705, .915, 1.065)[age] / rest[0, 2]
    origin = np.array([0, rest[0, 1], 0])
    def game(a):
        return (a-origin)[:, [0, 2, 1]] * [factor, factor, -factor]
    v, rest = game(v), game(rest)
    h = v[:, 1].max()
    tags = np.full(len(v), 1, dtype='u1')  # tunic
    x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
    shoulder = rest[3, 1]
    waist = rest[1, 1]
    tags[y < waist] = 2  # trousers
    tags[y > rest[2, 1] - .035] = 0  # neck and face
    tags[y < rest[7, 1]*.67] = 3  # boots
    tags[(y > waist) & (y < shoulder) & (x < (y-waist)*.165)] = 6
    tags[(y > waist) & (y < shoulder) & (x > (y-waist)*.165) & (x < (y-waist)*.216)] = 7
    # Drop the T pose using the original upper arm and elbow pivots and weights.
    # Move the wrist pivot to the middle of the palm so a grip rotates on the hilt.
    posed = v.copy()
    for side, base in [(-1, 3), (1, 9)]:
        arm, elbow, wrist = rest[base:base+3].copy()
        influence = w[:, base:base+3].sum(axis=1)
        mask = influence > .48
        tags[mask] = 1
        tags[mask & (x > abs(elbow[0])*.88)] = 6
        tags[mask & (x > abs(elbow[0])*.47 + abs(wrist[0])*.53)] = 4  # cuffs
        tags[mask & (x > abs(wrist[0]))] = 5
        delta = np.array([side*.023, -.003, .008])
        def lowered(a):
            return np.column_stack([arm[0]+side*(a[:, 1]-arm[1]),
                                    arm[1]-side*(a[:, 0]-arm[0]), a[:, 2]]) + delta
        folded = lowered(v)
        palm = (x-abs(wrist[0]))
        length = palm[mask].max()
        # Bend the fingers around the local Z axis, preserve the thumb and palm.
        arc = np.clip((palm/length-.43)*4.9, 0, 2.8)
        radius = .205*length
        bend = arc > 0
        folded[bend, 1] += palm[bend] - length*.43 - radius*np.sin(arc[bend])
        folded[bend, 0] -= side*radius*(1-np.cos(arc[bend]))
        posed += (folded-v)*influence[:, None]
        rest[base:base+3] = lowered(rest[base:base+3])
        rest[base+2] += [-side*radius*.6, -.42*length, 0]
    # Rigid skull down to the chin. Keep the blended neck below it.
    neck = rest[2, 1]
    rigid = np.clip((y-neck+.004)/.033, 0, 1)
    w *= 1-rigid[:, None]
    w[:, 2] += rigid
    normal = np.zeros_like(posed)
    a, b, c = posed[t].transpose(1, 0, 2)
    face = np.cross(b-a, c-a)
    for index in t.T:
        np.add.at(normal, index, face)
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)
    ids = np.argsort(-w, axis=1, kind='stable')[:, :4]
    weights = np.take_along_axis(w, ids, axis=1)
    weights /= weights.sum(axis=1, keepdims=True)
    weights = np.rint(weights*4096)/4096
    weights[:, 0] += 1 - weights.sum(axis=1)
    ids[weights == 0] = 0
    # Fit face accessories against the actual head in the supplied sculpt.
    head = v[v[:, 1] > h-.185*factor]
    crown = [h, head[:, 0].max(), head[:, 2].min(), head[:, 2].max(), factor]
    # A compact little-endian payload. Winding is clockwise in Godot.
    raw = struct.pack('<II5f', len(v), t.size, *crown)
    for data, dtype in [(rest, '<f4'), (posed.round(5), '<f4'), (normal.round(4), '<f4'),
                        (ids, '<i4'), (weights, '<f4'), (t[:, ::-1], '<i4'), (tags, 'u1')]:
        raw += np.asarray(data, dtype=dtype).tobytes()
    raw += face_depth(posed, t, h, crown[1], h-neck).tobytes()
    dest = OUT / (key + ('_far' if lod else '') + '.bin')
    dest.write_bytes(b'TA01' + struct.pack('<I', len(raw)) + zlib.compress(raw, 9))
    print(dest.name, len(v), len(t), dest.stat().st_size, np.round(crown, 3), flush=True)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    for idx, age in enumerate(AGES):
        for gender in "MF":
            name = age + "_" + gender
            src = Path(sys.argv[-1]).resolve() / (name + "_Modular.blend")
            bpy.ops.wm.open_mainfile(filepath=str(src), load_ui=False, use_scripts=False)
            for far in [False, True]:
                convert(name, idx, far)
