"""ワードシティの建物を、Blender（bpy）でポップな3Dのジオラマ風に描いて PNG にする。

  pip install bpy pillow   （Blender 5 を Python から使う。描いた PNG は WebP にして置く）
  CITY_SIZE=256 CITY_SAMPLES=64 python tool/city_buildings_3d.py assets/city [建物名 ...]

建物ごと・レベルごとに、草地の台座の上に建物を組み立て、斜め上からの平行投影で描く。
道路と川は、となりとつながる向き（0〜15）ごとに描く（road_0.webp 〜 road_15.webp）。
"""
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Vector

OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else sys.argv[1]
ONLY = sys.argv[sys.argv.index('--') + 2:] if '--' in sys.argv else sys.argv[2:]
SIZE = int(os.environ.get('CITY_SIZE', '320'))
SAMPLES = int(os.environ.get('CITY_SAMPLES', '96'))

# ── 色（あざやか・パステル寄り）
C = {
    'grass': (0.20, 0.62, 0.16), 'grass2': (0.36, 0.76, 0.22), 'path': (0.93, 0.88, 0.76),
    'cream': (0.98, 0.93, 0.80), 'white': (0.96, 0.96, 0.95), 'red': (0.90, 0.28, 0.22),
    'roofblue': (0.24, 0.46, 0.86), 'navy': (0.16, 0.22, 0.42), 'glass': (0.45, 0.75, 0.98),
    'wood': (0.62, 0.40, 0.22), 'wooddark': (0.42, 0.26, 0.14), 'pink': (0.98, 0.48, 0.66),
    'yellow': (1.0, 0.80, 0.18), 'orange': (1.0, 0.55, 0.20), 'gray': (0.62, 0.64, 0.68),
    'darkgray': (0.33, 0.35, 0.40), 'brick': (0.78, 0.40, 0.26), 'green': (0.24, 0.66, 0.36),
    'leaf': (0.16, 0.60, 0.24), 'leaf2': (0.40, 0.74, 0.14), 'water': (0.22, 0.62, 0.95),
    'purple': (0.52, 0.40, 0.92), 'mint': (0.55, 0.88, 0.78), 'teal': (0.18, 0.62, 0.66),
    'lightblue': (0.70, 0.86, 0.98), 'gold': (1.0, 0.76, 0.20), 'sand': (0.95, 0.85, 0.62),
}
_mats = {}


def mat(name, glossy=False, emit=0.0):
    key = (name, glossy, emit)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(f'{name}{"_g" if glossy else ""}')
    m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']
    col = C[name]
    p.inputs['Base Color'].default_value = (*col, 1)
    p.inputs['Roughness'].default_value = 0.15 if glossy else 0.6
    if 'Coat Weight' in p.inputs:
        if 'Specular IOR Level' in p.inputs:
            p.inputs['Specular IOR Level'].default_value = 0.5 if glossy else 0.25
        p.inputs['Coat Weight'].default_value = 0.5 if glossy else 0.0
    if emit:
        p.inputs['Emission Color'].default_value = (*col, 1)
        p.inputs['Emission Strength'].default_value = emit
    _mats[key] = m
    return m


def _finish(obj, m, bevel):
    obj.data.materials.append(m)
    if bevel > 0:
        b = obj.modifiers.new('bevel', 'BEVEL')
        b.width = bevel
        b.segments = 3
        b.limit_method = 'ANGLE'
    # 角を丸めない箱はなめらかにすると面が黒ずむので、平らにぬる
    for f in obj.data.polygons:
        f.use_smooth = bevel > 0
    return obj


def box(loc, size, color, bevel=0.04, glossy=False, emit=0.0, rot=0.0):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=(0, 0, rot))
    o = bpy.context.object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    return _finish(o, mat(color, glossy, emit), min(bevel, min(size) / 2.2))


def cyl(loc, r, h, color, bevel=0.03, verts=32, glossy=False, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=h, location=loc)
    return _finish(bpy.context.object, mat(color, glossy), min(bevel, h / 3))


def sphere(loc, r, color, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=24, ring_count=16)
    o = bpy.context.object
    o.scale = scale
    return _finish(o, mat(color), 0)


def gable(loc, w, d, h, color, axis='x', bevel=0.04):
    """切妻屋根（三角柱）。axis：棟の向き"""
    me = bpy.data.meshes.new('roof')
    bm = bmesh.new()
    if axis == 'x':
        pts = [(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (w / 2, d / 2, 0), (-w / 2, d / 2, 0),
               (-w / 2, 0, h), (w / 2, 0, h)]
        faces = [(0, 1, 2, 3), (0, 1, 5, 4), (3, 2, 5, 4), (0, 4, 3), (1, 2, 5)]
    else:
        pts = [(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (w / 2, d / 2, 0), (-w / 2, d / 2, 0),
               (0, -d / 2, h), (0, d / 2, h)]
        faces = [(0, 1, 2, 3), (0, 3, 5, 4), (1, 2, 5, 4), (0, 1, 4), (3, 2, 5)]
    vs = [bm.verts.new(p) for p in pts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new('roof', me)
    bpy.context.collection.objects.link(o)
    o.location = loc
    return _finish(o, mat(color), bevel)


def windows_front(x0, x1, z0, z1, y, cols, rows, w=0.16, h=0.2, color='glass', frame=True):
    """建物の手前の面（y の位置）に窓を並べる（y はマイナス側が手前）"""
    for i in range(cols):
        for j in range(rows):
            x = x0 + (x1 - x0) * (i + 0.5) / cols
            z = z0 + (z1 - z0) * (j + 0.5) / rows
            if frame:
                box((x, y - 0.006, z), (w + 0.05, 0.02, h + 0.05), 'white', bevel=0.008)
            box((x, y - 0.02, z), (w, 0.02, h), color, bevel=0.006, glossy=True)


def windows_side(y0, y1, z0, z1, x, cols, rows, w=0.16, h=0.2, color='glass', frame=True):
    """建物の右手前の面（x の位置）に窓を並べる"""
    for i in range(cols):
        for j in range(rows):
            y = y0 + (y1 - y0) * (i + 0.5) / cols
            z = z0 + (z1 - z0) * (j + 0.5) / rows
            if frame:
                box((x + 0.006, y, z), (0.02, w + 0.05, h + 0.05), 'white', bevel=0.008)
            box((x + 0.02, y, z), (0.02, w, h), color, bevel=0.006, glossy=True)


def tree(x, y, s=1.0, color='leaf'):
    cyl((x, y, 0.12 + 0.13 * s), 0.05 * s, 0.26 * s, 'wood', bevel=0.01, verts=12)
    sphere((x, y, 0.12 + 0.36 * s), 0.2 * s, color, scale=(1, 1, 1.15))
    sphere((x + 0.08 * s, y - 0.06 * s, 0.12 + 0.46 * s), 0.13 * s, 'leaf2')


def base(water=False):
    """草地の台座（角の丸い板）"""
    box((0, 0, 0.05), (2.0, 2.0, 0.14), 'grass', bevel=0.08)
    box((0, 0, 0.115), (1.86, 1.86, 0.02), 'grass2', bevel=0.02)
    if water:
        box((0.0, -0.45, 0.10), (1.82, 0.9, 0.06), 'water', bevel=0.03, glossy=True)


# ── 建物（level は 1〜3）

def house(level):
    base()
    box((0, 0.72, 0.13), (1.6, 0.18, 0.02), 'path', bevel=0.01)
    w = 0.9 + 0.15 * (level - 1)
    d = 0.8
    floors = 1 if level == 1 else 2
    fh = 0.48
    H = fh * floors
    box((0, 0, 0.12 + H / 2), (w, d, H), 'cream', bevel=0.03)
    gable((0, 0, 0.12 + H), w + 0.16, d + 0.16, 0.42, 'red', axis='x')
    box((w * 0.25, 0.15, 0.12 + H + 0.32), (0.12, 0.12, 0.3), 'brick', bevel=0.015)
    # ドア・窓（手前の面）
    box((-w * 0.22, -d / 2 - 0.01, 0.12 + 0.17), (0.18, 0.03, 0.32), 'wooddark', bevel=0.01)
    box((-w * 0.22 + 0.06, -d / 2 - 0.03, 0.12 + 0.17), (0.025, 0.02, 0.025), 'gold')
    windows_front(0.0, w / 2 - 0.05, 0.12 + 0.1, 0.12 + fh - 0.05, -d / 2, 1, 1)
    windows_side(-d / 2 + 0.1, d / 2 - 0.1, 0.12 + 0.08, 0.12 + H - 0.06, w / 2, 2, floors)
    if floors == 2:
        windows_front(-w / 2 + 0.05, w / 2 - 0.05, 0.12 + fh + 0.06, 0.12 + H - 0.05, -d / 2, 2, 1)
    if level == 3:
        box((-0.62, -0.2, 0.12 + 0.2), (0.4, 0.55, 0.4), 'white', bevel=0.03)
        box((-0.62, -0.48, 0.12 + 0.17), (0.3, 0.02, 0.3), 'gray', bevel=0.01)
        gable((-0.62, -0.2, 0.52), 0.5, 0.65, 0.18, 'red', axis='y')
    tree(0.72, 0.62, 0.8)
    for i in range(3):
        box((-0.75 + i * 0.12, -0.72, 0.17), (0.1, 0.1, 0.1), 'leaf2', bevel=0.04)


def apartment(level):
    base()
    floors = 2 + 2 * level
    fh = 0.22
    H = fh * floors
    w, d = 1.05, 0.9
    box((0, 0, 0.12 + H / 2), (w, d, H), 'lightblue', bevel=0.04)
    box((0, 0, 0.12 + H + 0.03), (w + 0.06, d + 0.06, 0.06), 'white', bevel=0.02)
    box((0.25, 0.15, 0.12 + H + 0.12), (0.3, 0.3, 0.14), 'gray', bevel=0.02)
    windows_front(-w / 2 + 0.05, w / 2 - 0.05, 0.12 + 0.3, 0.12 + H - 0.04, -d / 2, 4, floors - 1, w=0.14, h=0.15)
    windows_side(-d / 2 + 0.05, d / 2 - 0.05, 0.12 + 0.3, 0.12 + H - 0.04, w / 2, 3, floors - 1, w=0.14, h=0.15)
    # 1階の入口
    box((0, -d / 2 - 0.02, 0.12 + 0.13), (0.36, 0.04, 0.24), 'glass', bevel=0.01, glossy=True)
    box((0, -d / 2 - 0.08, 0.12 + 0.27), (0.5, 0.14, 0.03), 'navy', bevel=0.01)
    tree(-0.75, -0.7, 0.7)
    tree(0.75, -0.7, 0.7, 'leaf2')


def shop(level):
    base()
    box((0, -0.75, 0.13), (1.7, 0.3, 0.02), 'path', bevel=0.01)
    n = level
    total = 1.5
    each = total / n
    colors = [('pink', 'white'), ('orange', 'cream'), ('purple', 'white')]
    for k in range(n):
        x = -total / 2 + each * (k + 0.5)
        main, sub = colors[k % 3]
        h = 0.62 + (0.08 if k % 2 else 0)
        box((x, 0.05, 0.12 + h / 2), (each - 0.06, 0.95, h), sub, bevel=0.03)
        box((x, 0.05, 0.12 + h + 0.04), (each - 0.02, 1.0, 0.08), main, bevel=0.02)
        # ガラスの店先
        box((x, -0.43, 0.12 + 0.2), (each - 0.2, 0.03, 0.32), 'glass', bevel=0.01, glossy=True)
        # しましまのひさし
        stripes = max(4, int((each - 0.06) / 0.09))
        sw = (each - 0.06) / stripes
        for s in range(stripes):
            sx = x - (each - 0.06) / 2 + sw * (s + 0.5)
            box((sx, -0.55, 0.12 + 0.43), (sw, 0.26, 0.04), main if s % 2 == 0 else 'white', bevel=0.005,
                rot=0)
        # 看板
        box((x, -0.47, 0.12 + h - 0.08), (each * 0.6, 0.03, 0.12), 'yellow', bevel=0.02, glossy=True)


def factory(level):
    base()
    box((0, 0, 0.12 + 0.3), (1.25, 1.0, 0.6), 'gray', bevel=0.03)
    # のこぎり屋根
    for i in range(3):
        y = -0.33 + i * 0.33
        gable((0, y, 0.72), 1.25, 0.33, 0.18, 'roofblue', axis='x', bevel=0.02)
    box((0.0, -0.51, 0.12 + 0.18), (0.4, 0.03, 0.34), 'darkgray', bevel=0.01)
    for i in range(4):
        box((0, -0.525, 0.12 + 0.05 + i * 0.08), (0.38, 0.01, 0.015), 'gray', bevel=0.003)
    windows_side(-0.4, 0.4, 0.12 + 0.3, 0.12 + 0.5, 0.625, 3, 1, w=0.18, h=0.12)
    windows_front(-0.55, -0.25, 0.12 + 0.3, 0.12 + 0.5, -0.5, 1, 1, w=0.18, h=0.12)
    for i in range(level):
        x = 0.72 - i * 0.0
        y = 0.6 - i * 0.42
        hh = 1.3 + 0.15 * i
        cyl((-0.72, y, 0.12 + hh / 2), 0.11, hh, 'brick', bevel=0.01)
        for s in range(2):
            cyl((-0.72, y, 0.12 + hh - 0.1 - s * 0.22), 0.118, 0.08, 'white', bevel=0.01)
    if level >= 2:
        cyl((0.75, -0.65, 0.12 + 0.25), 0.2, 0.5, 'white', bevel=0.03)
        sphere((0.75, -0.65, 0.62), 0.2, 'white', scale=(1, 1, 0.5))
    if level >= 3:
        cyl((0.75, 0.65, 0.12 + 0.25), 0.2, 0.5, 'mint', bevel=0.03)
        sphere((0.75, 0.65, 0.62), 0.2, 'mint', scale=(1, 1, 0.5))


def school(level):
    base()
    box((0, -0.8, 0.13), (1.8, 0.2, 0.02), 'sand', bevel=0.01)
    wings = level
    w = 0.9 + 0.3 * (wings - 1)
    box((0, 0.15, 0.12 + 0.42), (w, 0.65, 0.84), 'cream', bevel=0.03)
    box((0, 0.15, 0.12 + 0.87), (w + 0.06, 0.71, 0.06), 'brick', bevel=0.02)
    windows_front(-w / 2 + 0.05, w / 2 - 0.05, 0.12 + 0.1, 0.12 + 0.8, -0.175, max(3, int(w / 0.18)), 2, w=0.12, h=0.18)
    windows_side(-0.12, 0.42, 0.12 + 0.1, 0.12 + 0.8, w / 2, 2, 2, w=0.12, h=0.18)
    # 時計台
    box((0, -0.05, 0.12 + 0.65), (0.34, 0.34, 1.3), 'white', bevel=0.03)
    gable((0, -0.05, 0.12 + 1.3), 0.42, 0.42, 0.3, 'green', axis='x', bevel=0.02)
    cyl((0, -0.23, 0.12 + 1.08), 0.11, 0.03, 'white', bevel=0.005).rotation_euler = (math.pi / 2, 0, 0)
    cyl((0, -0.245, 0.12 + 1.08), 0.09, 0.02, 'navy', bevel=0.005).rotation_euler = (math.pi / 2, 0, 0)
    box((0, -0.235, 0.12 + 0.17), (0.2, 0.04, 0.3), 'wooddark', bevel=0.01)
    # 旗
    cyl((-0.75, -0.6, 0.12 + 0.45), 0.015, 0.9, 'gray', bevel=0.004, verts=8)
    box((-0.67, -0.6, 0.12 + 0.82), (0.16, 0.01, 0.1), 'red', bevel=0.003)
    tree(0.75, -0.55, 0.7)


def park(level):
    base()
    # 小道
    box((0, 0, 0.13), (0.26, 1.86, 0.02), 'sand', bevel=0.01)
    box((-0.53, 0, 0.13), (0.8, 0.26, 0.02), 'sand', bevel=0.01)
    box((0.53, 0, 0.13), (0.8, 0.26, 0.02), 'sand', bevel=0.01)
    # 池
    cyl((0.5, -0.5, 0.13), 0.32, 0.03, 'water', bevel=0.01, glossy=True)
    random.seed(level)
    spots = [(-0.55, -0.55), (-0.55, 0.55), (0.55, 0.5), (-0.8, 0.0), (0.0, 0.8), (0.8, 0.1)]
    for i, (x, y) in enumerate(spots[: 2 + level]):
        tree(x, y, 0.9 + 0.2 * random.random(), 'leaf' if i % 2 else 'leaf2')
    # ベンチ
    box((0.25, 0.4, 0.2), (0.3, 0.1, 0.03), 'wood', bevel=0.01)
    box((0.25, 0.44, 0.26), (0.3, 0.02, 0.1), 'wood', bevel=0.01)
    if level >= 2:
        # 噴水
        cyl((0, 0, 0.17), 0.22, 0.08, 'white', bevel=0.02)
        cyl((0, 0, 0.21), 0.18, 0.02, 'water', bevel=0.005, glossy=True)
        cyl((0, 0, 0.3), 0.04, 0.2, 'white', bevel=0.01, verts=16)
        sphere((0, 0, 0.42), 0.06, 'lightblue')
    if level >= 3:
        # 花だん
        for i, col in enumerate(['pink', 'yellow', 'red', 'purple']):
            sphere((-0.35 + i * 0.07, -0.25, 0.17), 0.04, col)
            sphere((0.25 + i * 0.07, 0.25, 0.17), 0.04, col)


def port(level):
    base(water=True)
    # 桟橋
    box((0.25, -0.35, 0.16), (0.35, 1.1, 0.06), 'wood', bevel=0.01)
    for i in range(4):
        cyl((0.1 + (i % 2) * 0.3, -0.75 + (i // 2) * 0.45, 0.1), 0.03, 0.14, 'wooddark', bevel=0.005, verts=8)
    # 倉庫
    box((-0.5, 0.5, 0.12 + 0.22), (0.7, 0.5, 0.44), 'white', bevel=0.03)
    gable((-0.5, 0.5, 0.12 + 0.44), 0.78, 0.58, 0.16, 'roofblue', axis='x', bevel=0.02)
    # コンテナ
    cols = ['red', 'orange', 'teal', 'roofblue', 'yellow', 'green']
    for i in range(1 + level):
        x = 0.4 + (i % 2) * 0.32
        z = 0.12 + 0.09 + (i // 2) * 0.18
        box((x, 0.55, z), (0.3, 0.5, 0.17), cols[i % 6], bevel=0.015)
    # クレーン
    box((-0.05, 0.05, 0.12 + 0.45), (0.08, 0.08, 0.9), 'yellow', bevel=0.01)
    box((-0.05, -0.25, 0.12 + 0.92), (0.07, 0.75, 0.07), 'yellow', bevel=0.01)
    cyl((-0.05, -0.55, 0.12 + 0.75), 0.008, 0.3, 'darkgray', bevel=0.002, verts=6)
    # 船
    if level >= 2:
        box((-0.55, -0.45, 0.14), (0.7, 0.32, 0.12), 'red', bevel=0.05)
        box((-0.55, -0.45, 0.24), (0.66, 0.28, 0.06), 'white', bevel=0.02)
        box((-0.7, -0.45, 0.33), (0.2, 0.2, 0.14), 'white', bevel=0.02)
        windows_front(-0.78, -0.62, 0.3, 0.36, -0.55, 2, 1, w=0.04, h=0.04, frame=False)
    if level >= 3:
        cyl((-0.45, -0.45, 0.42), 0.04, 0.2, 'navy', bevel=0.01)


def tower(level):
    base()
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        box((0.55 * math.cos(a), 0.55 * math.sin(a), 0.17), (0.12, 0.12, 0.08), 'white', bevel=0.02)
    box((0, 0, 0.2), (0.7, 0.7, 0.16), 'white', bevel=0.04)
    cyl((0, 0, 0.12 + 1.0), 0.2, 1.75, 'white', bevel=0.02, r2=0.12)
    for i in range(5):
        cyl((0, 0, 0.12 + 0.3 + i * 0.32), 0.205 - i * 0.016, 0.06, 'orange', bevel=0.01)
    # 展望台
    cyl((0, 0, 0.12 + 1.45), 0.36, 0.2, 'glass', bevel=0.03, glossy=True)
    cyl((0, 0, 0.12 + 1.57), 0.4, 0.05, 'white', bevel=0.02)
    cyl((0, 0, 0.12 + 1.33), 0.4, 0.05, 'white', bevel=0.02)
    cyl((0, 0, 0.12 + 1.95), 0.07, 0.7, 'orange', bevel=0.01, r2=0.01)
    sphere((0, 0, 0.12 + 2.32), 0.04, 'red')
    tree(-0.7, 0.55, 0.7)
    tree(0.65, -0.65, 0.7, 'leaf2')


def empty(level):
    base()


# ── 飾り・地面（level は使わない。道路と川は、つながる向き mask で形が変わる）
# mask：1＝奥右（行−1、+y）、2＝手前右（列+1、+x）、4＝手前左（行+1、−y）、8＝奥左（列−1、−x）
DIRS = [(1, (0, 1)), (2, (1, 0)), (4, (0, -1)), (8, (-1, 0))]


def road(mask):
    base()
    w = 0.86
    box((0, 0, 0.13), (w, w, 0.03), 'darkgray', bevel=0.0)
    for bit, (ux, uy) in DIRS:
        if not mask & bit:
            continue
        # 中央の四角のふちから、台座のふちまで（重ねると黒くなるので重ねない）
        ln = 1.0 - w / 2
        mid = w / 2 + ln / 2
        cx, cy = ux * mid, uy * mid
        sx, sy = (ln, w) if ux else (w, ln)
        box((cx, cy, 0.13), (sx, sy, 0.03), 'darkgray', bevel=0.0)
        # 歩道
        for side in (-1, 1):
            ox, oy = (0, side * (w / 2 + 0.07)) if ux else (side * (w / 2 + 0.07), 0)
            box((cx + ox, cy + oy, 0.135), (sx if ux else 0.14, 0.14 if ux else sy, 0.04), 'path', bevel=0.01)
        # 中央の線（点線）
        for k in range(2):
            t = 0.55 + k * 0.3
            box((ux * t, uy * t, 0.148), (0.22 if ux else 0.04, 0.04 if ux else 0.22, 0.005), 'yellow', bevel=0.002)
    if mask:
        # 歩道の角
        o = w / 2 + 0.07
        for (x, y) in [(o, o), (o, -o), (-o, o), (-o, -o)]:
            near = (2 if x > 0 else 8) | (1 if y > 0 else 4)
            if mask & near:
                box((x, y, 0.136), (0.14, 0.14, 0.042), 'path', bevel=0.0)
    if mask in (0, 1, 2, 4, 8):
        # 行き止まり・ひとつだけ：まるい広場
        cyl((0, 0, 0.14), 0.36, 0.03, 'gray', bevel=0.01)
        tree(0, 0, 0.55)
    if bin(mask).count('1') >= 3:
        # 交差点：横断歩道
        for bit, (ux, uy) in DIRS:
            if mask & bit:
                for k in range(-2, 3):
                    o = k * 0.15
                    x, y = (ux * 0.36, o) if ux else (o, uy * 0.36)
                    box((x, y, 0.149), (0.08 if ux else 0.09, 0.09 if ux else 0.08, 0.005), 'white', bevel=0.002)


def water(mask):
    base()
    w = 1.2
    if mask == 0:
        cyl((0, 0, 0.12), 0.78, 0.05, 'water', bevel=0.02, glossy=True, verts=48)
        cyl((0.3, -0.25, 0.15), 0.1, 0.01, 'leaf2', bevel=0.003, verts=16)
        cyl((-0.25, 0.3, 0.15), 0.08, 0.01, 'leaf2', bevel=0.003, verts=16)
        sphere((-0.6, -0.55, 0.16), 0.08, 'gray', scale=(1.2, 1, 0.6))
        return
    box((0, 0, 0.12), (w, w, 0.05), 'water', bevel=0.0, glossy=True)
    for bit, (ux, uy) in DIRS:
        if mask & bit:
            ln = 1.0 - w / 2
            mid = w / 2 + ln / 2
            sx, sy = (ln, w) if ux else (w, ln)
            box((ux * mid, uy * mid, 0.12), (sx, sy, 0.05), 'water', bevel=0.0, glossy=True)
    # 岸の石
    for bit, (ux, uy) in DIRS:
        if not mask & bit:
            x, y = ux * 0.72, uy * 0.72
            sphere((x + uy * 0.3, y + ux * 0.3, 0.15), 0.06, 'gray', scale=(1.3, 1, 0.6))


def plaza(level):
    base()
    for i in range(4):
        for j in range(4):
            col = 'white' if (i + j) % 2 else 'cream'
            box((-0.69 + i * 0.46, -0.69 + j * 0.46, 0.135), (0.44, 0.44, 0.03), col, bevel=0.01)
    # 街灯とベンチ
    for (x, y) in [(-0.7, -0.7), (0.7, 0.7)]:
        cyl((x, y, 0.12 + 0.3), 0.02, 0.6, 'navy', bevel=0.005, verts=8)
        sphere((x, y, 0.12 + 0.62), 0.06, 'yellow')
    box((0.55, -0.55, 0.2), (0.34, 0.12, 0.03), 'wood', bevel=0.01)
    box((0.55, -0.6, 0.26), (0.34, 0.02, 0.1), 'wood', bevel=0.01)
    box((-0.55, 0.55, 0.2), (0.12, 0.34, 0.03), 'wood', bevel=0.01)
    box((-0.6, 0.55, 0.26), (0.02, 0.34, 0.1), 'wood', bevel=0.01)
    cyl((0, 0, 0.16), 0.24, 0.05, 'pink', bevel=0.02)
    sphere((0, 0, 0.22), 0.16, 'leaf2', scale=(1, 1, 0.6))


def forest(level):
    base()
    random.seed(7)
    spots = [(-0.6, -0.55), (0.1, -0.65), (0.65, -0.3), (-0.65, 0.2), (-0.05, 0.05),
             (0.55, 0.45), (-0.3, 0.65), (0.25, 0.7)]
    for i, (x, y) in enumerate(spots):
        if i % 3 == 0:
            # 針葉樹
            cyl((x, y, 0.12 + 0.1), 0.04, 0.2, 'wood', bevel=0.01, verts=10)
            cyl((x, y, 0.12 + 0.4), 0.22, 0.45, 'green', bevel=0.02, r2=0.0, verts=24)
        else:
            tree(x, y, 0.85 + 0.3 * random.random(), 'leaf' if i % 2 else 'leaf2')
    sphere((0.3, -0.15, 0.15), 0.07, 'gray', scale=(1.3, 1, 0.7))
    sphere((-0.3, -0.2, 0.15), 0.05, 'red')


def flowers(level):
    base()
    cols = ['pink', 'yellow', 'red', 'purple', 'orange', 'white']
    for row in range(6):
        y = -0.72 + row * 0.29
        box((0, y, 0.135), (1.7, 0.2, 0.03), 'wooddark', bevel=0.01)
        for k in range(9):
            x = -0.76 + k * 0.19
            sphere((x, y, 0.19), 0.06, cols[row % len(cols)])
            sphere((x + 0.05, y + 0.04, 0.17), 0.035, 'leaf2')
    # 風車小屋（小さく）
    box((0.78, 0.78, 0.3), (0.2, 0.2, 0.36), 'white', bevel=0.02)


def farm(level):
    base()
    for row in range(5):
        y = -0.7 + row * 0.33
        box((-0.2, y, 0.14), (1.4, 0.22, 0.05), 'wooddark', bevel=0.02)
        for k in range(7):
            x = -0.8 + k * 0.2
            col = 'leaf2' if row % 2 else 'green'
            sphere((x, y, 0.2), 0.065, col, scale=(1, 1, 1.3))
            if row == 2:
                sphere((x, y - 0.02, 0.27), 0.035, 'orange')
    # 小屋
    box((0.75, 0.0, 0.32), (0.32, 0.5, 0.4), 'red', bevel=0.02)
    gable((0.75, 0.0, 0.52), 0.38, 0.56, 0.16, 'white', axis='y', bevel=0.015)


def fountain(level):
    base()
    cyl((0, 0, 0.13), 0.95, 0.03, 'cream', bevel=0.01, verts=48)
    cyl((0, 0, 0.19), 0.7, 0.12, 'white', bevel=0.03, verts=48)
    cyl((0, 0, 0.245), 0.63, 0.02, 'water', bevel=0.005, glossy=True, verts=48)
    cyl((0, 0, 0.38), 0.08, 0.3, 'white', bevel=0.02, verts=20)
    cyl((0, 0, 0.53), 0.32, 0.05, 'white', bevel=0.02, verts=32)
    cyl((0, 0, 0.555), 0.27, 0.015, 'water', bevel=0.004, glossy=True, verts=32)
    cyl((0, 0, 0.66), 0.05, 0.2, 'white', bevel=0.01, verts=16)
    sphere((0, 0, 0.8), 0.09, 'lightblue')
    for i in range(8):
        a = i * math.pi / 4
        sphere((0.42 * math.cos(a), 0.42 * math.sin(a), 0.3), 0.04, 'lightblue')
    for (x, y) in [(-0.8, 0.8), (0.8, -0.8)]:
        tree(x, y, 0.6)


def statue(level):
    base()
    box((0, 0, 0.14), (1.4, 1.4, 0.04), 'cream', bevel=0.02)
    box((0, 0, 0.3), (0.5, 0.5, 0.3), 'white', bevel=0.03)
    box((0, 0, 0.47), (0.58, 0.58, 0.05), 'white', bevel=0.02)
    # 人の像（金）
    cyl((0, 0, 0.7), 0.1, 0.4, 'gold', bevel=0.03, verts=20, r2=0.13)
    sphere((0, 0, 0.98), 0.09, 'gold')
    box((0.08, -0.08, 0.98), (0.05, 0.05, 0.3), 'gold', bevel=0.02, rot=0.6)
    sphere((0.16, -0.16, 1.14), 0.06, 'yellow')
    for (x, y, c) in [(-0.55, -0.55, 'pink'), (0.55, 0.55, 'yellow'), (-0.55, 0.55, 'red'), (0.55, -0.55, 'purple')]:
        cyl((x, y, 0.19), 0.12, 0.06, 'wooddark', bevel=0.01, verts=16)
        sphere((x, y, 0.24), 0.09, c, scale=(1, 1, 0.7))


BUILDINGS = {
    'empty': (empty, 1),
    'house': (house, 3), 'apartment': (apartment, 3), 'shop': (shop, 3), 'factory': (factory, 3),
    'school': (school, 3), 'park': (park, 3), 'port': (port, 3), 'tower': (tower, 1),
    'plaza': (plaza, 1), 'forest': (forest, 1), 'flowers': (flowers, 1), 'farm': (farm, 1),
    'fountain': (fountain, 1), 'statue': (statue, 1),
}

# つながる向きで形が変わるもの（road_0.webp 〜 road_15.webp）
CONNECTED = {'road': road, 'water': water}


def scene_setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.render.resolution_x = SIZE
    sc.render.resolution_y = SIZE
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.look = 'None'
    sc.view_settings.exposure = -0.15
    # 空の光（やわらかい環境光）
    w = bpy.data.worlds.new('w')
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = (0.78, 0.88, 1.0, 1)
    bg.inputs['Strength'].default_value = 0.45
    # 太陽（左上から、少し暖かい色。影はやわらかめ）
    bpy.ops.object.light_add(type='SUN', rotation=(math.radians(50), math.radians(-12), math.radians(-35)))
    sun = bpy.context.object.data
    sun.energy = 4.8
    sun.angle = math.radians(14)
    sun.color = (1.0, 0.95, 0.86)
    # カメラ（斜め上からの平行投影）
    bpy.ops.object.camera_add()
    cam = bpy.context.object
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = 3.0
    ang_z = math.radians(45)
    tilt = math.radians(58)
    dist = 12
    cam.rotation_euler = (tilt, 0, ang_z)
    direction = Vector((0, 0, 1))
    direction.rotate(cam.rotation_euler)
    cam.location = direction * dist + Vector((0, 0, 0.75))
    sc.camera = cam


def render(name, level, path):
    scene_setup()
    fn = CONNECTED[name] if name in CONNECTED else BUILDINGS[name][0]
    fn(level)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    # アプリでは WebP を使う（PNG の 1/10 くらいの大きさで、見た目は同じ）
    from PIL import Image
    Image.open(path).save(path[:-4] + '.webp', 'WEBP', quality=88, method=6)
    os.remove(path)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for name, (fn, levels) in BUILDINGS.items():
        if ONLY and name not in ONLY:
            continue
        for lv in range(1, levels + 1):
            p = os.path.join(OUT, f'{name}_{lv}.png')
            render(name, lv, p)
            print('wrote', p, flush=True)
    for name in CONNECTED:
        if ONLY and name not in ONLY:
            continue
        for mask in range(16):
            p = os.path.join(OUT, f'{name}_{mask}.png')
            render(name, mask, p)
            print('wrote', p, flush=True)
