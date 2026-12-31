# Figuras 3D construidas desde los dibujos de PixelLab de Ánima (frente, lado y espalda).
#
# Idea: cada píxel del dibujo de frente se vuelve una columna de cubitos; el dibujo de lado
# dice cuánto fondo tiene cada fila. Cada cara de cubito toma el color exacto del dibujo que
# la mira (frente, lado, espalda). Al renderizar quieto se obtiene el mismo dibujo, píxel por
# píxel; luego Blender mueve las piezas (piernas, brazos, cabeza, cola) para animarlo.
import os, sys, math
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
import bpy, bmesh
from mathutils import Vector, Euler, Matrix

ASSETS = '/home/user/Anima/assets'

def frame(path, i=0):
    im = Image.open(path).convert('RGBA'); h = im.height
    return np.asarray(im.crop((i * h, 0, (i + 1) * h, h))).copy()

def bottom_align(img, base):
    """Desplaza la imagen en vertical para que su fila más baja quede en `base`."""
    a = img[..., 3] > 128
    rows = np.nonzero(a.any(1))[0]
    dy = base - rows.max()
    out = np.zeros_like(img)
    if dy >= 0: out[dy:] = img[:img.shape[0] - dy]
    else: out[:dy] = img[-dy:]
    return out

def views(folder, key, action='reposo', i=0, blink=False):
    p = f'{ASSETS}/{folder}/{key}'
    F = frame(f'{p}/{action}_frente.png', i)
    S = frame(f'{p}/{action}_lado.png', i)
    B = frame(f'{p}/{action}_espalda.png', i)
    if blink and os.path.exists(f'{p}/parpadeo_frente.png'):
        F = frame(f'{p}/parpadeo_frente.png', 0)
    base = F.shape[0] - 2
    return bottom_align(F, base), bottom_align(S, base), bottom_align(B, base)

class Model:
    """Volumen de cubitos con colores por cara. Coordenadas: x = columna del frente,
    y = profundidad (columna del lado; 0 = adelante), z = fila desde abajo."""
    def __init__(self, F, S, B):
        self.F, self.S, self.B = F, S, B
        H, W = F.shape[:2]; D = S.shape[1]
        self.H, self.W, self.D = H, W, D
        fa = F[..., 3] > 128; sa = S[..., 3] > 128; ba = B[..., 3] > 128
        # filas del lado: si alguna fila está vacía, usa la más cercana con contenido
        srows = np.nonzero(sa.any(1))[0]
        vox = np.zeros((W, D, H), bool)
        for r in range(H):
            if not fa[r].any(): continue
            rr = r if sa[r].any() else srows[np.argmin(np.abs(srows - r))]
            cols = np.nonzero(sa[rr])[0]
            z = H - 1 - r
            for x in np.nonzero(fa[r])[0]:
                vox[x, cols, z] = True
        self.vox = vox
        self.fa, self.sa, self.ba = fa, sa, ba

    def color_face(self, x, y, z, n):
        H = self.H; r = H - 1 - z
        def pick(img, alpha, col):
            rr = r
            if not alpha[rr].any():
                rows = np.nonzero(alpha.any(1))[0]
                rr = rows[np.argmin(np.abs(rows - rr))]
            row = img[rr]; a = alpha[rr]
            if 0 <= col < len(a) and a[col]: return row[col]
            idx = np.nonzero(a)[0]
            if len(idx) == 0: return np.array([255, 0, 255, 255])
            return row[idx[np.argmin(np.abs(idx - col))]]
        if n == (0, -1, 0) or n == (0, 0, 1) or n == (0, 0, -1):
            return pick(self.F, self.fa, x)
        if n == (0, 1, 0):
            return pick(self.B, self.ba, self.W - 1 - x)
        if n == (1, 0, 0):        # lado izquierdo del personaje: el dibujo «lado» tal cual
            return pick(self.S, self.sa, y)
        if n == (-1, 0, 0):       # lado derecho: el mismo dibujo (es casi simétrico)
            return pick(self.S, self.sa, y)
        return np.array([255, 0, 255, 255])

    def build(self, labels, pivots, name='fig'):
        """Arma un objeto por pieza. labels[x,y,z] = nombre de pieza. pivots: pieza -> (x,y,z, padre)."""
        objs = {}
        mat = flat_material()
        parts = sorted(set(labels[self.vox].tolist()))
        V = self.vox
        W, D, H = V.shape
        dirs = [((1, 0, 0), [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)]),
                ((-1, 0, 0), [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)]),
                ((0, 1, 0), [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)]),
                ((0, -1, 0), [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)]),
                ((0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]),
                ((0, 0, -1), [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)])]
        for part in parts:
            px, py, pz = pivots[part][:3]
            bm = bmesh.new(); cl = bm.loops.layers.color.new('col')
            vcache = {}
            def vert(p):
                if p not in vcache: vcache[p] = bm.verts.new((p[0] - px, p[1] - py, p[2] - pz))
                return vcache[p]
            xs, ys, zs = np.nonzero(V & (labels == part))
            for x, y, z in zip(xs, ys, zs):
                for n, corners in dirs:
                    nx, ny, nz = x + n[0], y + n[1], z + n[2]
                    inside = 0 <= nx < W and 0 <= ny < D and 0 <= nz < H and V[nx, ny, nz] and labels[nx, ny, nz] == part
                    if inside: continue
                    # en el sistema de Blender, y crece hacia atrás: la cara -y del volumen mira al frente
                    c = self.color_face(x, y, z, n)
                    f = bm.faces.new([vert((x + a, y + b, z + cz)) for a, b, cz in corners])
                    col = tuple(c[:3] / 255.0) + (1.0,)
                    for lp in f.loops: lp[cl] = col
            me = bpy.data.meshes.new(part); bm.normal_update(); bm.to_mesh(me); bm.free()
            o = bpy.data.objects.new(part, me); o.data.materials.append(mat)
            bpy.context.scene.collection.objects.link(o)
            objs[part] = o
        root = bpy.data.objects.new('root', None); bpy.context.scene.collection.objects.link(root)
        objs['root'] = root
        for part in parts:
            px, py, pz, parent = pivots[part]
            o = objs[part]
            if parent and parent in objs:
                qx, qy, qz = pivots[parent][:3]
                o.parent = objs[parent]
                o.location = (px - qx, py - qy, pz - qz)
            else:
                o.parent = root
                o.location = (px - W / 2, py - D / 2, pz)
        return objs

_flat = None
def flat_material():
    global _flat
    if _flat is not None: return _flat
    m = bpy.data.materials.new('plano'); m.use_nodes = True
    n = m.node_tree.nodes; l = m.node_tree.links
    for x in list(n): n.remove(x)
    out = n.new('ShaderNodeOutputMaterial'); em = n.new('ShaderNodeEmission'); at = n.new('ShaderNodeVertexColor')
    at.layer_name = 'col'
    l.new(at.outputs['Color'], em.inputs['Color']); l.new(em.outputs[0], out.inputs['Surface'])
    _flat = m
    return m

def scene(size):
    global _flat
    bpy.ops.wm.read_factory_settings(use_empty=True); _flat = None
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 1
    sc.cycles.use_denoising = False; sc.cycles.pixel_filter_type = 'BOX'; sc.cycles.filter_width = 0.01
    sc.cycles.max_bounces = 0
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.view_settings.view_transform = 'Standard'
    sc.render.image_settings.color_mode = 'RGBA'
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = size
    cam.rotation_euler = Euler((math.pi / 2, 0, 0))
    cam.location = (0, -200, size / 2)
    cam.data.clip_end = 1000
    return sc

def render(path):
    sc = bpy.context.scene; sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return np.asarray(Image.open(path).convert('RGBA')).copy()

def clean(img, outline=None):
    """Alfa sin medias tintas; borde oscuro de 1 píxel donde falte."""
    a = img[..., 3] > 128
    out = img.copy(); out[..., 3] = np.where(a, 255, 0)
    if outline is not None:
        H, W = a.shape
        res = out.copy()
        for y in range(H):
            for x in range(W):
                if a[y, x]: continue
                for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < H and 0 <= xx < W and a[yy, xx]:
                        nb = out[yy, xx, :3].astype(int)
                        if nb.sum() > 150:   # el vecino no es ya borde: se agrega uno
                            res[y, x] = list(outline) + [255]
                        break
        out = res
    return out


# ------------------------------------------------------------------ personas: piezas y poses
# Medidas tomadas a mano de cada dibujo de frente (filas z desde abajo, columnas x):
#   zc = entrepierna (o borde de la falda), zn = barbilla, hb = punta de las manos,
#   brazos = columnas del brazo izquierdo y derecho de la imagen, cx = centro.
HUMAN = {
    'player':    dict(zc=16, zn=34, hb=12, al=(21, 24), ar=(39, 42), cx=32),
    'oldwoman':  dict(zc=8, zn=36, hb=12, al=(19, 23), ar=(41, 45), cx=32),
    'lass':      dict(zc=11, zn=36, hb=15, al=(19, 22), ar=(40, 43), cx=31),
    'youngster': dict(zc=14, zn=34, hb=19, al=(19, 23), ar=(38, 42), cx=30),
    'kid2':      dict(borde=0, zc=10, zn=31, hb=10, al=(17, 21), ar=(38, 43), cx=30),
}

def human_parts(m, key):
    c = HUMAN[key]
    V = m.vox
    X, Y, Z = np.indices(V.shape)
    zs = np.nonzero(V.any(axis=(0, 1)))[0]
    zb = zs.min()
    zc, zn, hb, cx = c['zc'], c['zn'], c['hb'], c['cx']
    zk = zb + max(2, (zc - zb) // 2)
    sh = zn - 2
    labels = np.full(V.shape, 'torso', dtype=object)
    labels[Z >= zn] = 'cabeza'
    # una columna más hacia afuera: el borde oscuro del brazo, si no, queda flotando al levantarlo
    w = c.get('borde', 1)
    armR = (Z <= sh) & (Z >= hb) & (X >= c['al'][0] - w) & (X <= c['al'][1])
    armL = (Z <= sh) & (Z >= hb) & (X >= c['ar'][0]) & (X <= c['ar'][1] + w)
    labels[armR] = 'brazoR'
    labels[armL] = 'brazoL'
    legs = (Z <= zc) & ~armR & ~armL
    labels[legs & (X < cx)] = 'musloR'
    labels[legs & (X >= cx)] = 'musloL'
    labels[legs & (Z < zk) & (X < cx)] = 'piernaR'
    labels[legs & (Z < zk) & (X >= cx)] = 'piernaL'
    occ = np.nonzero(V.any(axis=(0, 2)))[0]
    ym = (occ.min() + occ.max() + 1) / 2
    def mid_y(lbl):
        ys = np.nonzero((V & (labels == lbl)).any(axis=(0, 2)))[0]
        return (ys.min() + ys.max() + 1) / 2 if len(ys) else ym
    lx = (c['al'][1] + cx) / 2 + 0.5; rx = (cx + c['ar'][0]) / 2 + 0.5
    pivots = {
        'torso': (cx, ym, zc, None),
        'cabeza': (cx, ym, zn, 'torso'),
        'brazoR': ((c['al'][0] + c['al'][1] + 1) / 2, mid_y('brazoR'), sh, 'torso'),
        'brazoL': ((c['ar'][0] + c['ar'][1] + 1) / 2, mid_y('brazoL'), sh, 'torso'),
        'musloR': (lx, mid_y('musloR'), zc, 'torso'),
        'musloL': (rx, mid_y('musloL'), zc, 'torso'),
        'piernaR': (lx, mid_y('piernaR'), zk, 'musloR'),
        'piernaL': (rx, mid_y('piernaL'), zk, 'musloL'),
    }
    return labels, pivots

def human_pose(objs, act, f, n):
    for k in ('torso', 'cabeza', 'brazoR', 'brazoL', 'musloR', 'musloL', 'piernaR', 'piernaL'):
        if k in objs: objs[k].rotation_euler = Euler((0, 0, 0))
    root = objs['root']; root.location.z = 0
    p = 2 * math.pi * f / max(1, n)
    if act == 'caminar':
        a = math.sin(p)
        objs['musloR'].rotation_euler.x = -0.42 * a
        objs['musloL'].rotation_euler.x = 0.42 * a
        objs['piernaR'].rotation_euler.x = 0.75 * max(0.0, a) + 0.1
        objs['piernaL'].rotation_euler.x = 0.75 * max(0.0, -a) + 0.1
        objs['brazoR'].rotation_euler.x = 0.38 * a
        objs['brazoL'].rotation_euler.x = -0.38 * a
        root.location.z = round(abs(math.cos(p)))
    elif act == 'hablar':
        objs['cabeza'].rotation_euler.x = (0.1, -0.03, 0.08, 0.0)[f % 4]
        objs['brazoL'].rotation_euler = Euler((-0.9 - 0.25 * (f % 2), 0, -0.2))
    elif act == 'mirar':
        objs['cabeza'].rotation_euler.z = 0.4 if f == 0 else -0.4
    elif act == 'animar':
        objs['brazoL'].rotation_euler = Euler((-2.8 if f == 0 else -2.5, 0, -0.25))
        objs['brazoR'].rotation_euler = Euler((-2.8 if f == 0 else -2.5, 0, 0.25))
        root.location.z = 2 if f == 0 else 0
    elif act == 'lanzar':
        k = [(1.1, 0.12), (2.5, 0.05), (-1.5, -0.12), (-0.5, 0.0)][f]
        objs['brazoL'].rotation_euler = Euler((-k[0] * -1, 0, 0))
        objs['torso'].rotation_euler.x = -k[1]
