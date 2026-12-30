# Kit de arte para la prueba de Ánima en Godot: modelos hechos por código en Blender
# y convertidos en pixel art (sombreado por bandas, borde de color, paleta limpia).
#
# Convenciones:
#   - 1 unidad de Blender = 1 casilla del mapa. Norte = +Y, arriba = +Z.
#   - Cámara ortográfica mirando al norte, inclinada 38,68° (sen = 0,625):
#     una casilla del suelo mide 32 × 20 píxeles; 1 unidad de altura = 24,98 px.
#   - Cada dibujo se renderiza 4 veces: luz (Cycles), color plano, identidad de pieza
#     y profundidad. Con eso se arma el pixel art en numpy.
import bpy, math, os
import numpy as np
from mathutils import Vector, Matrix, Euler
from PIL import Image

PPU = 32                      # píxeles por unidad (ancho de una casilla)
ELEV = math.asin(0.625)        # inclinación de la cámara para suelo y edificios
CHAR_ELEV = math.radians(27)  # personajes y ánimas se ven más de frente (como en los RPG clásicos)
SUN_DIR = Vector((-0.9, -0.75, 1.55)).normalized()   # luz desde arriba, izquierda y frente

def hexc(h):
    h = h.lstrip('#'); return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))

def lin(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)

# ------------------------------------------------------------------ escena
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 2
    sc.cycles.diffuse_bounces = 1
    sc.cycles.glossy_bounces = 0
    sc.cycles.transmission_bounces = 0
    sc.cycles.transparent_max_bounces = 2
    sc.cycles.pixel_filter_type = 'BOX'
    sc.cycles.filter_width = 0.01          # sin suavizado: píxeles nítidos
    sc.render.film_transparent = True
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'
    sc.render.threads_mode = 'AUTO'
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = lin(hexc('#9fb4d8')) + (1,)
    bg.inputs['Strength'].default_value = 0.0
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'
    cam.rotation_euler = Euler((math.pi / 2 - ELEV, 0, 0))
    cam.data.clip_start = 0.1; cam.data.clip_end = 400
    sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN'))
    sc.collection.objects.link(sun)
    sun.data.energy = 3.2; sun.data.angle = 0.0
    sun.data.color = lin(hexc('#fff1d6'))
    sun.rotation_euler = SUN_DIR.to_track_quat('Z', 'Y').to_euler()
    return sc

# ------------------------------------------------------------------ materiales
MATS = {}   # nombre -> dict(mat, mix, color, id, emit)

def mat(name, color, emit=False, tex=None, color2=None, scale=4.0):
    """tex: None, 'planks' (tablas horizontales), 'vplanks' (verticales), 'brick' (piedra/ladrillo),
    'stripes' (rayas verticales de dos colores), 'noise' (manchas suaves)."""
    if name in MATS: return MATS[name]['mat']
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; n = nt.nodes; l = nt.links
    for x in list(n): n.remove(x)
    out = n.new('ShaderNodeOutputMaterial')
    bsdf = n.new('ShaderNodeBsdfDiffuse')
    c = lin(hexc(color))
    c2 = lin(hexc(color2)) if color2 else tuple(x * (0.86 if tex == 'noise' else 0.72) for x in c)
    bsdf.inputs['Color'].default_value = c + (1,)
    flat = n.new('ShaderNodeEmission'); flat.inputs['Color'].default_value = c + (1,)
    texout = None
    if tex:
        tc = n.new('ShaderNodeTexCoord')
        if tex == 'brick':
            t = n.new('ShaderNodeTexBrick'); l.new(tc.outputs['Object'], t.inputs['Vector'])
            t.inputs['Color1'].default_value = c + (1,)
            t.inputs['Color2'].default_value = tuple(x * 0.86 for x in c) + (1,)
            t.inputs['Mortar'].default_value = c2 + (1,)
            t.inputs['Scale'].default_value = scale
            t.inputs['Mortar Size'].default_value = 0.035
            t.offset = 0.5; t.squash = 1.0
            texout = t.outputs['Color']
        elif tex in ('planks', 'vplanks', 'stripes'):
            sep = n.new('ShaderNodeSeparateXYZ'); l.new(tc.outputs['Object'], sep.inputs[0])
            axis = 'Z' if tex == 'planks' else 'X'
            mth = n.new('ShaderNodeMath'); mth.operation = 'MULTIPLY'; mth.inputs[1].default_value = scale
            l.new(sep.outputs[axis], mth.inputs[0])
            fr = n.new('ShaderNodeMath'); fr.operation = 'FRACT'; l.new(mth.outputs[0], fr.inputs[0])
            ramp = n.new('ShaderNodeValToRGB'); l.new(fr.outputs[0], ramp.inputs['Fac'])
            ramp.color_ramp.interpolation = 'CONSTANT'
            e = ramp.color_ramp.elements
            if tex == 'stripes':
                e[0].position = 0.0; e[0].color = c + (1,)
                e[1].position = 0.5; e[1].color = c2 + (1,)
            else:
                e[0].position = 0.0; e[0].color = c2 + (1,)          # junta entre tablas
                e[1].position = 0.12; e[1].color = c + (1,)
                # tablas alternadas un poco más claras/oscuras
                fl2 = n.new('ShaderNodeMath'); fl2.operation = 'FLOOR'; l.new(mth.outputs[0], fl2.inputs[0])
                md = n.new('ShaderNodeMath'); md.operation = 'PINGPONG'; md.inputs[1].default_value = 1.0
                l.new(fl2.outputs[0], md.inputs[0])
                mix = n.new('ShaderNodeMix'); mix.data_type = 'RGBA'
                l.new(md.outputs[0], mix.inputs['Factor'])
                l.new(ramp.outputs['Color'], mix.inputs[6])
                bright = n.new('ShaderNodeMix'); bright.data_type = 'RGBA'; bright.blend_type = 'MULTIPLY'
                bright.inputs['Factor'].default_value = 1.0
                l.new(ramp.outputs['Color'], bright.inputs[6]); bright.inputs[7].default_value = (0.9, 0.9, 0.9, 1)
                l.new(bright.outputs[2], mix.inputs[7])
                texout = mix.outputs[2]
            if texout is None: texout = ramp.outputs['Color']
        elif tex == 'noise':
            t = n.new('ShaderNodeTexNoise'); l.new(tc.outputs['Object'], t.inputs['Vector'])
            t.inputs['Scale'].default_value = scale
            ramp = n.new('ShaderNodeValToRGB'); l.new(t.outputs['Fac'], ramp.inputs['Fac'])
            ramp.color_ramp.interpolation = 'CONSTANT'
            e = ramp.color_ramp.elements
            e[0].position = 0.0; e[0].color = c + (1,)
            e[1].position = 0.56; e[1].color = c2 + (1,)
            texout = ramp.outputs['Color']
        l.new(texout, bsdf.inputs['Color'])
    if emit:
        bsdf = n.new('ShaderNodeEmission'); bsdf.inputs['Color'].default_value = c + (1,)
        bsdf.inputs['Strength'].default_value = 1.0
    mixs = n.new('ShaderNodeMixShader'); mixs.inputs['Fac'].default_value = 0.0
    l.new(bsdf.outputs[0], mixs.inputs[1]); l.new(flat.outputs[0], mixs.inputs[2])
    l.new(mixs.outputs[0], out.inputs['Surface'])
    idx = len(MATS) + 1
    MATS[name] = dict(mat=m, mix=mixs, flat=flat, color=hexc(color), id=idx, emit=emit, nodes=n, links=l, texout=texout)
    return m

def set_pass(kind, depth_range=None):
    """kind: 'lit' (luz real), 'albedo' (color plano), 'id', 'depth'."""
    for name, d in MATS.items():
        if kind == 'lit':
            d['mix'].inputs['Fac'].default_value = 0.0
        else:
            d['mix'].inputs['Fac'].default_value = 1.0
            fl = d['flat']
            for lk in list(fl.inputs['Color'].links): d['links'].remove(lk)
            if kind == 'albedo':
                fl.inputs['Color'].default_value = lin(d['color']) + (1,)
                if d.get('texout') is not None: d['links'].new(d['texout'], fl.inputs['Color'])
            elif kind == 'id':
                i = d['id']
                fl.inputs['Color'].default_value = ((i % 16) / 15, ((i // 16) % 16) / 15, 0, 1)
            elif kind == 'depth':
                cd = d.get('camdata')
                if cd is None:
                    cd = d['nodes'].new('ShaderNodeCameraData'); d['camdata'] = cd
                    mr = d['nodes'].new('ShaderNodeMapRange'); d['maprange'] = mr
                    d['links'].new(cd.outputs['View Z Depth'], mr.inputs['Value'])
                mr = d['maprange']
                mr.inputs['From Min'].default_value = depth_range[0]
                mr.inputs['From Max'].default_value = depth_range[1]
                d['links'].new(mr.outputs['Result'], fl.inputs['Color'])
    sc = bpy.context.scene
    sc.cycles.samples = 192 if kind == 'lit' else 1
    sc.view_settings.view_transform = 'Standard'
    # los pases planos deben salir sin corrección de color
    sc.view_settings.view_transform = 'Standard' if kind in ('lit', 'albedo') else 'Raw'

# ------------------------------------------------------------------ figuras
def link(o, parent=None):
    bpy.context.scene.collection.objects.link(o)
    if parent is not None: o.parent = parent
    return o

def empty(name, loc=(0, 0, 0), parent=None):
    e = bpy.data.objects.new(name, None); e.location = loc
    return link(e, parent)

def _mesh_obj(name, bm_fn, material, loc, rot, scale, parent, smooth=True):
    import bmesh
    me = bpy.data.meshes.new(name); bm = bmesh.new(); bm_fn(bm); bm.to_mesh(me); bm.free()
    if smooth:
        for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    o.data.materials.append(material)
    o.location = loc; o.rotation_euler = Euler(rot); o.scale = scale
    return link(o, parent)

def ball(name, r, material, loc=(0, 0, 0), scale=(1, 1, 1), parent=None, seg=24, rot=(0, 0, 0)):
    import bmesh
    return _mesh_obj(name, lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r),
                     material, loc, rot, scale, parent)

def box(name, size, material, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bevel=0.0):
    import bmesh
    def fn(bm):
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts: v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if bevel:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect='EDGES')
    return _mesh_obj(name, fn, material, loc, rot, (1, 1, 1), parent, smooth=False)

def cyl(name, r, h, material, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, r2=None, seg=16, smooth=True):
    import bmesh
    def fn(bm):
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
    return _mesh_obj(name, fn, material, loc, rot, (1, 1, 1), parent, smooth)

def capsule(name, r, length, material, parent=None, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Cápsula que cuelga hacia -Z desde su origen (útil para brazos y piernas)."""
    g = empty(name, loc, parent); g.rotation_euler = Euler(rot)
    cyl(name + '_c', r, length, material, loc=(0, 0, -length / 2), parent=g)
    ball(name + '_a', r, material, loc=(0, 0, 0), parent=g, seg=12)
    ball(name + '_b', r, material, loc=(0, 0, -length), parent=g, seg=12)
    return g

def prism_roof(name, w, d, h, material, loc, parent=None, overhang=0.15):
    """Techo a dos aguas: la cumbrera va de oeste a este."""
    import bmesh
    W, D = w / 2 + overhang, d / 2 + overhang
    def fn(bm):
        vs = [bm.verts.new(p) for p in [(-W, -D, 0), (W, -D, 0), (W, D, 0), (-W, D, 0), (-W, 0, h), (W, 0, h)]]
        f = bm.faces.new
        f([vs[0], vs[1], vs[5], vs[4]]); f([vs[2], vs[3], vs[4], vs[5]])
        f([vs[0], vs[4], vs[3]]); f([vs[1], vs[2], vs[5]]); f([vs[0], vs[3], vs[2], vs[1]])
        bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.08)
    return _mesh_obj(name, fn, material, loc, (0, 0, 0), (1, 1, 1), parent, smooth=False)

# ------------------------------------------------------------------ render
def point_camera(W, H, anchor, origin=(0, 0, 0), elev=None):
    """Coloca la cámara para que `origin` caiga exacto en el píxel `anchor` (desde arriba a la izquierda)."""
    sc = bpy.context.scene; cam = sc.camera
    sc.render.resolution_x, sc.render.resolution_y = W, H
    cam.data.ortho_scale = max(W, H) / PPU
    cam.rotation_euler = Euler((math.pi / 2 - (ELEV if elev is None else elev), 0, 0))
    cam.location = (0, 0, 0); bpy.context.view_layer.update()
    mw = cam.rotation_euler.to_matrix()
    right, up, fwd = mw.col[0], mw.col[1], -mw.col[2]
    dx = (W / 2 - anchor[0]) / PPU
    dy = (anchor[1] - H / 2) / PPU
    cam.location = Vector(origin) + right * dx + up * dy - fwd * 60
    bpy.context.view_layer.update()

def _render_to_array(path):
    sc = bpy.context.scene
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return np.asarray(Image.open(path).convert('RGBA')).astype(np.float32) / 255.0

TMP = '/tmp/claude-0/s/846284419936/scratchpad/rtmp'
os.makedirs(TMP, exist_ok=True)

def render_passes():
    set_pass('lit');    lit = _render_to_array(TMP + '/lit.png')
    set_pass('albedo'); alb = _render_to_array(TMP + '/alb.png')
    set_pass('id');     idp = _render_to_array(TMP + '/id.png')
    set_pass('depth', (40, 80)); dep = _render_to_array(TMP + '/dep.png')
    return lit, alb, idp, dep

# ------------------------------------------------------------------ pixel art
def rgb2hsv(c):
    import colorsys; return colorsys.rgb_to_hsv(*c)

def hsv2rgb(h, s, v):
    import colorsys; return colorsys.hsv_to_rgb(h % 1.0, max(0, min(1, s)), max(0, min(1, v)))

def ramp(c):
    """4 tonos por color: sombra (fría), medio, luz y brillo (cálido)."""
    h, s, v = rgb2hsv(c)
    def shift(target, amt):
        d = ((target - h + 0.5) % 1.0) - 0.5
        return h + d * amt
    dark = hsv2rgb(shift(0.70, 0.10), s * 1.08 + 0.06, v * 0.60)
    mid = hsv2rgb(shift(0.70, 0.04), s * 1.02, v * 0.82)
    light = c
    hi = hsv2rgb(shift(0.14, 0.08), s * 0.82, v * 1.10 + 0.06)
    outline = hsv2rgb(shift(0.75, 0.25), s * 0.55 + 0.15, v * 0.17 + 0.03)
    return [np.array(x) for x in (dark, mid, light, hi, outline)]

def pixelize(lit, alb, idp, dep, bands=(0.42, 0.78, 1.08), inner_lines=True, outline=True, shade_gain=1.0):
    A = lit[..., 3] > 0.5
    H, W = A.shape
    out = np.zeros((H, W, 4), np.float32)
    # identidad de pieza -> color base exacto
    ids = np.round(idp[..., 0] * 15).astype(int) + 16 * np.round(idp[..., 1] * 15).astype(int)
    by_id = {d['id']: d for d in MATS.values()}
    lum = lambda x: 0.30 * x[..., 0] + 0.59 * x[..., 1] + 0.11 * x[..., 2]
    shade = lum(lit) / np.maximum(lum(alb), 0.02) * shade_gain
    from scipy.ndimage import median_filter
    shade = median_filter(shade, size=5)
    ramps = {}
    for y in range(H):
        for x in range(W):
            if not A[y, x]: continue
            d = by_id.get(ids[y, x])
            if d is None: continue
            if d['id'] not in ramps: ramps[d['id']] = ramp(d['color'])
            r = ramps[d['id']]
            if d.get('texout') is not None:
                key = (d['id'],) + tuple(np.round(alb[y, x, :3] * 24).astype(int))
                if key not in ramps: ramps[key] = ramp(tuple(np.round(alb[y, x, :3] * 24) / 24))
                r = ramps[key]
            if d['emit']:
                out[y, x, :3] = r[3] if lit[y, x, :3].mean() > 0.6 else r[2]
            else:
                s = shade[y, x]
                b = 0 if s < bands[0] else 1 if s < bands[1] else 2 if s < bands[2] else 3
                out[y, x, :3] = r[b]
            out[y, x, 3] = 1
    if inner_lines:
        z = dep[..., 0]
        res = out.copy()
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                if not A[y, x]: continue
                for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                    yy, xx = y + dy, x + dx
                    if A[yy, xx] and ids[yy, xx] != ids[y, x] and z[y, x] - z[yy, xx] > 0.012:
                        d = by_id.get(ids[y, x])
                        if d is not None and not d['emit']:
                            res[y, x, :3] = ramps[d['id']][0] * 0.62
                        break
        out = res
    if outline:
        res = out.copy()
        for y in range(H):
            for x in range(W):
                if A[y, x]: continue
                best = None
                for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < H and 0 <= xx < W and A[yy, xx]:
                        d = by_id.get(ids[yy, xx])
                        if d is not None:
                            best = ramps[d['id']][4]; break
                if best is not None:
                    res[y, x, :3] = best; res[y, x, 3] = 1
        out = res
    return out

def save(arr, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), 'RGBA').save(path)

def render_sprite(path, W, H, anchor, origin=(0, 0, 0), elev=None, **kw):
    point_camera(W, H, anchor, origin, elev)
    p = pixelize(*render_passes(), **kw)
    if path: save(p, path)
    return p
