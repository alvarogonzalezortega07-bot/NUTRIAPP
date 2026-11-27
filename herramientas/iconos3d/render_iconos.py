"""Iconos 3D realistas de NUTRIAPP renderizados con Blender (Cycles).

Se ejecuta en CI con el módulo `bpy` (pip). Cada icono se modela con
primitivas, modificadores y materiales PBR (cerámica, cristal, plástico
brillante con barniz, metal), iluminación de estudio suave y sombra de
contacto sobre fondo transparente. Tonos claros y luminosos para que
destaquen sobre los recuadros de color de la app.

Uso: python render_iconos.py <carpeta_salida> [tamaño]
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector

SALIDA = sys.argv[1] if len(sys.argv) > 1 else "salida"
TAM = int(sys.argv[2]) if len(sys.argv) > 2 else 512
MUESTRAS = int(os.environ.get("MUESTRAS", "160"))
os.makedirs(SALIDA, exist_ok=True)


# ---------------------------------------------------------------- utilidades

def escena_nueva():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = MUESTRAS
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.render.resolution_x = TAM
    sc.render.resolution_y = TAM
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - High Contrast"
    except Exception:
        sc.view_settings.view_transform = "Filmic"
    sc.view_settings.exposure = 0.0
    w = bpy.data.worlds.new("mundo")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.92, 0.95, 1.0, 1)
    bg.inputs[1].default_value = 0.55
    return sc


def color(h, vivo=False):
    h = h.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    if vivo:
        # Colores más intensos y naturales (aspecto realista, no pastel).
        import colorsys
        hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
        if ss > 0.08:
            ss = min(1.0, ss * 1.55 + 0.08)
            vv = vv * 0.9
        r, g, b = colorsys.hsv_to_rgb(hh, ss, vv)
    # sRGB → lineal
    f = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (f(r), f(g), f(b), 1.0)


def entrada(bsdf, nombres, valor):
    for n in nombres:
        if n in bsdf.inputs:
            bsdf.inputs[n].default_value = valor
            return


def material(nombre, base, rugosidad=0.3, metal=0.0, barniz=0.0, transmision=0.0,
             sss=0.0, emision=None, fuerza=0.0, ior=1.45):
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    entrada(b, ["Base Color"], color(base, vivo=emision is None and transmision < 0.5))
    entrada(b, ["Roughness"], rugosidad)
    entrada(b, ["Metallic"], metal)
    entrada(b, ["Coat Weight", "Clearcoat"], barniz)
    entrada(b, ["Coat Roughness", "Clearcoat Roughness"], 0.05)
    entrada(b, ["Transmission Weight", "Transmission"], transmision)
    entrada(b, ["IOR"], ior)
    if sss:
        entrada(b, ["Subsurface Weight", "Subsurface"], sss)
        entrada(b, ["Subsurface Radius"], (0.4, 0.25, 0.15))
    if emision:
        entrada(b, ["Emission Color", "Emission"], color(emision))
        entrada(b, ["Emission Strength"], fuerza)
    return m


def suavizar(o, subdiv=0, bisel=0.0, segmentos=4):
    if bisel:
        md = o.modifiers.new("bisel", "BEVEL")
        md.width = bisel
        md.segments = segmentos
        md.limit_method = "ANGLE"
    if subdiv:
        md = o.modifiers.new("subdiv", "SUBSURF")
        md.levels = subdiv
        md.render_levels = subdiv
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def poner(o, m):
    o.data.materials.clear()
    o.data.materials.append(m)
    return o


def cubo(tam, pos, m, rot=(0, 0, 0), bisel=0.06, subdiv=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos, rotation=rot)
    o = bpy.context.object
    o.scale = tam
    bpy.ops.object.transform_apply(scale=True)
    return poner(suavizar(o, subdiv=subdiv, bisel=bisel), m)


def esfera(r, pos, m, escala=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=pos, rotation=rot, segments=48, ring_count=24)
    o = bpy.context.object
    o.scale = escala
    bpy.ops.object.transform_apply(scale=True)
    return poner(suavizar(o), m)


def cilindro(r, alto, pos, m, rot=(0, 0, 0), bisel=0.02, vertices=48):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=alto, location=pos, rotation=rot, vertices=vertices)
    o = bpy.context.object
    return poner(suavizar(o, bisel=bisel), m)


def toro(r1, r2, pos, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=r1, minor_radius=r2, location=pos, rotation=rot,
                                     major_segments=64, minor_segments=24)
    return poner(suavizar(bpy.context.object), m)


def cono(r1, r2, alto, pos, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=alto, location=pos, rotation=rot, vertices=48)
    return poner(suavizar(bpy.context.object, bisel=0.01), m)


def objetos_malla():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def normalizar(tam=2.1):
    """Escala y centra todo el modelo (base en z=0)."""
    objs = objetos_malla()
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    dim = max(mx - mn)
    centro = (mn + mx) / 2
    bpy.ops.object.empty_add(location=(0, 0, 0))
    raiz = bpy.context.object
    for o in objs:
        o.parent = raiz
    raiz.location = (-centro.x, -centro.y, -mn.z)
    bpy.context.view_layer.update()
    s = tam / dim
    raiz.scale = (s, s, s)
    raiz.location = (-centro.x * s, -centro.y * s, -mn.z * s)


def estudio(altura_obj=2.1):
    sc = bpy.context.scene
    # Sin suelo: la sombra suave la dibuja la app bajo cada icono.
    # Luces de estudio: principal suave, relleno, contra y cenital.
    def luz(nombre, pos, energia, tam, col=(1, 1, 1)):
        d = bpy.data.lights.new(nombre, "AREA")
        d.energy = energia
        d.size = tam
        d.color = col
        o = bpy.data.objects.new(nombre, d)
        sc.collection.objects.link(o)
        o.location = pos
        dirc = Vector((0, 0, altura_obj * 0.45)) - Vector(pos)
        o.rotation_euler = dirc.to_track_quat("-Z", "Y").to_euler()
    luz("principal", (-3.2, -3.6, 5.2), 900, 4.0, (1.0, 0.97, 0.93))
    luz("relleno", (4.2, -2.8, 2.6), 380, 5.0, (0.92, 0.96, 1.0))
    luz("contra", (0.5, 4.5, 4.2), 600, 3.0, (1.0, 1.0, 1.0))
    luz("cenital", (0, 0, 7.5), 260, 6.0)
    # Cámara 3/4 ligeramente desde arriba.
    cam_d = bpy.data.cameras.new("cam")
    cam_d.lens = 78
    cam = bpy.data.objects.new("cam", cam_d)
    sc.collection.objects.link(cam)
    cam.location = (4.2, -6.6, 4.1)
    objetivo = Vector((0, 0, altura_obj * 0.46))
    cam.rotation_euler = (objetivo - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam


def escenario_holografico(acento="#22E6FF"):
    """Escena tecnológica tipo holograma: plataforma de cristal con bordes de
    neón, circuitos luminosos en el suelo, anillo holográfico, paneles HUD
    flotantes, partículas de luz y resplandor (glare)."""
    sc = bpy.context.scene
    sc.render.film_transparent = False
    w = sc.world.node_tree.nodes["Background"]
    w.inputs[0].default_value = color("#050C22")
    w.inputs[1].default_value = 0.6
    cian = material("neon_cian", "#22E6FF", 0.3, emision="#22E6FF", fuerza=9)
    naranja = material("neon_naranja", "#FF8A2A", 0.3, emision="#FF8A2A", fuerza=8)
    acento_m = material("neon_acento", acento, 0.3, emision=acento, fuerza=7)
    suelo = material("suelo", "#0B1633", 0.22, metal=0.85)
    cristal = material("plataforma", "#9FF3FF", 0.04, transmision=0.92, ior=1.45)
    panel = material("panel", "#7FE9FF", 0.05, transmision=0.95, emision="#0E5A7A", fuerza=0.6)
    cubo((16, 16, 0.02), (0, 0, -0.2), suelo, bisel=0)
    cubo((3.0, 3.0, 0.18), (0, 0, -0.09), cristal, bisel=0.03)
    for (dx, dy, lx, ly) in ((0, 1.5, 3.0, 0.035), (0, -1.5, 3.0, 0.035), (1.5, 0, 0.035, 3.0), (-1.5, 0, 0.035, 3.0)):
        cubo((lx, ly, 0.035), (dx, dy, 0.0), cian, bisel=0)
    toro(1.85, 0.018, (0, 0, -0.17), acento_m)
    # Circuitos que salen de la plataforma (trazas en ángulo recto con nodos).
    random.seed(11)
    for i in range(14):
        lado = random.choice((-1, 1))
        eje = random.choice(("x", "y"))
        m = cian if random.random() < 0.6 else naranja
        p0 = random.uniform(-1.3, 1.3)
        largo1 = random.uniform(0.6, 2.8)
        quiebro = random.uniform(-1.2, 1.2)
        largo2 = random.uniform(0.5, 2.5)
        if eje == "x":
            x0 = lado * 1.5
            cubo((largo1, 0.016, 0.006), (x0 + lado * largo1 / 2, p0, -0.185), m, bisel=0)
            x1 = x0 + lado * largo1
            cubo((0.016, abs(quiebro), 0.006), (x1, p0 + quiebro / 2, -0.185), m, bisel=0)
            cubo((largo2, 0.016, 0.006), (x1 + lado * largo2 / 2, p0 + quiebro, -0.185), m, bisel=0)
            cilindro(0.045, 0.02, (x1 + lado * largo2, p0 + quiebro, -0.18), m, bisel=0, vertices=16)
        else:
            y0 = lado * 1.5
            cubo((0.016, largo1, 0.006), (p0, y0 + lado * largo1 / 2, -0.185), m, bisel=0)
            y1 = y0 + lado * largo1
            cubo((abs(quiebro), 0.016, 0.006), (p0 + quiebro / 2, y1, -0.185), m, bisel=0)
            cubo((0.016, largo2, 0.006), (p0 + quiebro, y1 + lado * largo2 / 2, -0.185), m, bisel=0)
            cilindro(0.045, 0.02, (p0 + quiebro, y1 + lado * largo2, -0.18), m, bisel=0, vertices=16)
    # Paneles HUD flotantes detrás, con barras de datos luminosas.
    for (x, y, rz) in ((2.0, 2.0, math.radians(-30)),):
        cubo((1.3, 0.02, 0.95), (x, y, 1.55), panel, rot=(0, 0, rz), bisel=0.01)
        for k, h in enumerate((0.25, 0.45, 0.35, 0.6, 0.5)):
            dx = (-0.45 + k * 0.22)
            cubo((0.12, 0.025, h), (x + dx * math.cos(rz), y - 0.02 + dx * math.sin(rz), 1.15 + h / 2),
                 naranja if k % 2 else cian, rot=(0, 0, rz), bisel=0)
        for z in (1.07, 2.03):
            cubo((1.3, 0.025, 0.02), (x, y - 0.01, z), cian, rot=(0, 0, rz), bisel=0)
    # Partículas de luz.
    for i in range(70):
        esfera(random.uniform(0.008, 0.028),
               (random.uniform(-3, 3), random.uniform(-2.5, 3), random.uniform(0.1, 3.2)),
               cian if i % 3 else naranja)
    # Resplandor (glare) en composición.
    sc.use_nodes = True
    nt = sc.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    rl = nt.nodes.new("CompositorNodeRLayers")
    gl = nt.nodes.new("CompositorNodeGlare")
    gl.glare_type = "FOG_GLOW"
    gl.quality = "HIGH"
    gl.threshold = 0.9
    gl.size = 7
    co = nt.nodes.new("CompositorNodeComposite")
    nt.links.new(rl.outputs["Image"], gl.inputs["Image"])
    nt.links.new(gl.outputs["Image"], co.inputs["Image"])


ACENTOS = {
    "inicio": "#7CFFB2", "perfil": "#FF5C8A", "informes": "#6FA8FF", "dietaActual": "#FFB02E",
    "misDietas": "#FFD24A", "suplementacion": "#C08CFF", "evolucion": "#3FF2E0", "escaner": "#FF6FB0",
    "compra": "#FFA640",
}


def renderizar(nombre):
    normalizar()
    if os.environ.get("ESTILO", "holo") == "holo":
        escenario_holografico(ACENTOS.get(nombre, "#22E6FF"))
    estudio()
    sc = bpy.context.scene
    sc.render.filepath = os.path.join(SALIDA, f"{nombre}.png")
    bpy.ops.render.render(write_still=True)
    print("renderizado", nombre, flush=True)


# ----------------------------------------------------------------- modelos

def inicio():
    crema = material("crema", "#FFF4E2", 0.45, barniz=0.3)
    teja = material("teja", "#FF8A7A", 0.35, barniz=0.6)
    madera = material("madera", "#C98B5B", 0.5, barniz=0.4)
    cristal = material("cristal", "#BFE8FF", 0.03, transmision=0.6, emision="#FFE7A8", fuerza=1.6)
    cesped = material("cesped", "#8BE0A4", 0.6, sss=0.1)
    cubo((2.0, 1.6, 1.3), (0, 0, 0.75), crema, bisel=0.09)
    # Tejado a dos aguas (dos losas biseladas).
    for s in (1, -1):
        cubo((2.35, 1.12, 0.16), (0, s * 0.42, 1.68), teja, rot=(s * math.radians(38), 0, 0), bisel=0.06)
    cubo((0.28, 0.28, 0.55), (0.6, 0.35, 1.95), teja, bisel=0.04)
    cubo((0.46, 0.08, 0.8), (-0.35, -0.82, 0.5), madera, bisel=0.05)
    esfera(0.04, (-0.2, -0.88, 0.5), material("pomo", "#FFD36B", 0.2, metal=1))
    for x in (0.45,):
        cubo((0.5, 0.06, 0.46), (x, -0.81, 0.85), cristal, bisel=0.04)
        cubo((0.58, 0.05, 0.06), (x, -0.84, 0.85), crema, bisel=0.02)
        cubo((0.06, 0.05, 0.54), (x, -0.84, 0.85), crema, bisel=0.02)
    cilindro(1.55, 0.14, (0, 0, 0.07), cesped, bisel=0.06)
    for i in range(5):
        a = i * 1.3 + 0.4
        esfera(0.2, (1.25 * math.cos(a), 1.2 * math.sin(a), 0.28), cesped, escala=(1, 1, 0.9))
    renderizar("inicio")


def perfil():
    rosa = material("corazon", "#F2304F", 0.14, barniz=1.0, sss=0.15)
    brillo = material("pulso", "#FFFFFF", 0.2, emision="#FFFFFF", fuerza=2.5)
    # Corazón «hinchado»: dos lóbulos elipsoidales en V (técnica clásica de
    # modelado), con superficie lisa y barniz.
    for sgn in (1, -1):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=64, ring_count=32,
                                             location=(sgn * 0.3, 0, 1.25))
        o = bpy.context.object
        o.scale = (0.48, 0.36, 0.86)
        o.rotation_euler = (0, math.radians(sgn * 38), 0)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        poner(suavizar(o), rosa)
    # Línea de pulso (cardiograma) brillante sobre la cara frontal.
    puntos = [(-0.62, 0.05), (-0.28, 0.05), (-0.16, 0.32), (0.0, -0.28), (0.13, 0.45), (0.26, 0.05), (0.62, 0.05)]
    ry = math.radians(-12)
    for (x1, y1), (x2, y2) in zip(puntos, puntos[1:]):
        lx, ly = x2 - x1, y2 - y1
        largo = math.hypot(lx, ly)
        cx, cz = (x1 + x2) / 2, 1.1 + (y1 + y2) / 2
        cubo((largo + 0.05, 0.06, 0.06), (cx, -0.4, cz + 0.12), brillo,
             rot=(0, -math.atan2(ly, lx), 0), bisel=0.025)
    renderizar("perfil")


def informes():
    a = material("hebra_a", "#6FB7FF", 0.15, barniz=1.0)
    b = material("hebra_b", "#FF8FC7", 0.15, barniz=1.0)
    p1 = material("par1", "#8CF0C8", 0.25, barniz=0.6)
    p2 = material("par2", "#FFE07A", 0.25, barniz=0.6)
    n = 13
    for i in range(n):
        t = i / (n - 1)
        z = 0.2 + t * 2.6
        ang = t * math.pi * 2.2
        r = 0.62
        pa = Vector((r * math.cos(ang), r * math.sin(ang), z))
        pb = Vector((-r * math.cos(ang), -r * math.sin(ang), z))
        esfera(0.19, pa, a)
        esfera(0.19, pb, b)
        mid = (pa + pb) / 2
        d = pb - pa
        for k, m in ((0.25, p1), (0.75, p2)):
            q = pa + d * k
            o = cilindro(0.075, d.length / 2 - 0.12, q, m, bisel=0.01)
            o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        # hebras entre nodos consecutivos
        if i < n - 1:
            t2 = (i + 1) / (n - 1)
            ang2 = t2 * math.pi * 2.2
            z2 = 0.2 + t2 * 2.6
            for s, m in ((1, a), (-1, b)):
                q1 = Vector((s * r * math.cos(ang), s * r * math.sin(ang), z))
                q2 = Vector((s * r * math.cos(ang2), s * r * math.sin(ang2), z2))
                dd = q2 - q1
                o = cilindro(0.09, dd.length, (q1 + q2) / 2, m, bisel=0.0, vertices=24)
                o.rotation_euler = dd.to_track_quat("Z", "Y").to_euler()
    renderizar("informes")


def dieta():
    ceramica = material("ceramica", "#FFFFFF", 0.12, barniz=0.8)
    borde = material("borde", "#8EDDC4", 0.2, barniz=0.8)
    hoja = material("hoja", "#9BE36B", 0.35, sss=0.25, barniz=0.3)
    hoja2 = material("hoja2", "#5FCB6E", 0.35, sss=0.25, barniz=0.3)
    tomate = material("tomate", "#FF5F57", 0.12, barniz=1.0, sss=0.1)
    limon = material("limon", "#FFE36E", 0.3, sss=0.3)
    aguacate = material("aguacate", "#CDEB8B", 0.4, sss=0.2)
    hueso = material("hueso", "#B9794A", 0.3, barniz=0.5)
    huevo = material("clara", "#FFFDF7", 0.3, sss=0.2)
    yema = material("yema", "#FFC23D", 0.2, barniz=0.6, sss=0.2)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1.4, location=(0, 0, 1.4), segments=64, ring_count=32)
    cuenco = bpy.context.object
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for v in cuenco.data.vertices:
        v.select = v.co.z > -0.15
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.delete(type="VERT")
    bpy.ops.object.mode_set(mode="OBJECT")
    cuenco.scale = (1, 1, 0.78)
    sol = cuenco.modifiers.new("grosor", "SOLIDIFY")
    sol.thickness = 0.09
    poner(suavizar(cuenco, subdiv=2), ceramica)
    toro(1.38, 0.05, (0, 0, 1.28), borde)
    poner(bpy.context.object, borde)
    random.seed(3)
    for i in range(16):
        a = random.uniform(0, math.tau)
        r = random.uniform(0.1, 1.0)
        esfera(0.42, (r * math.cos(a), r * math.sin(a), 1.25 + random.uniform(0, 0.25)),
               hoja if i % 2 else hoja2, escala=(1, 0.55, 0.12),
               rot=(random.uniform(-0.6, 0.6), random.uniform(-0.6, 0.6), a))
    for (x, y) in ((0.55, -0.35), (0.2, -0.75), (0.75, 0.2)):
        esfera(0.2, (x, y, 1.55), tomate)
        cilindro(0.025, 0.06, (x, y, 1.76), hoja2, bisel=0)
    for (x, y, rz) in ((-0.6, -0.4, 0.4), (-0.35, -0.8, -0.3)):
        cilindro(0.3, 0.07, (x, y, 1.58), limon, rot=(math.radians(60), 0, rz), bisel=0.02)
    esfera(0.42, (-0.3, 0.45, 1.55), aguacate, escala=(1, 0.75, 0.3), rot=(0.3, 0, 0.6))
    esfera(0.17, (-0.3, 0.45, 1.66), hueso)
    esfera(0.34, (0.45, 0.6, 1.58), huevo, escala=(1, 1, 0.35))
    esfera(0.16, (0.45, 0.6, 1.68), yema, escala=(1, 1, 0.6))
    renderizar("dietaActual")


def mis_dietas():
    papel = material("papel", "#FFFFFF", 0.4, sss=0.05)
    tapa = material("tapa", "#FFB067", 0.25, barniz=0.8)
    anilla = material("anilla", "#E9EEF5", 0.12, metal=1.0)
    casilla = material("casilla", "#EEF2F8", 0.5)
    verde = material("verde", "#6EE7A8", 0.25, barniz=0.7)
    rojo = material("marca", "#FF7E87", 0.25, barniz=0.7)
    cubo((2.2, 0.35, 2.3), (0, 0, 1.15), papel, bisel=0.12)
    cubo((2.24, 0.4, 0.55), (0, 0, 2.12), tapa, bisel=0.14)
    for x in (-0.6, 0.6):
        toro(0.16, 0.045, (x, -0.02, 2.45), anilla, rot=(math.radians(90), 0, 0))
        poner(bpy.context.object, anilla)
    for f in range(3):
        for c in range(4):
            m = casilla
            if (f, c) in ((0, 1), (1, 3), (2, 0)):
                m = verde
            if (f, c) == (1, 1):
                m = rojo
            cubo((0.36, 0.06, 0.3), (-0.72 + c * 0.48, -0.19, 1.45 - f * 0.45), m, bisel=0.06)
    renderizar("misDietas")


def suplementos():
    lila = material("lila", "#B79CFF", 0.12, barniz=1.0)
    blanco = material("blanco", "#FFFFFF", 0.15, barniz=1.0)
    ambar = material("omega", "#FFC94D", 0.02, transmision=0.85, ior=1.47)
    menta = material("menta", "#8EF0D2", 0.3, barniz=0.5)

    def capsula(pos, rz, m1, m2, r=0.32, largo=0.9):
        eje = Vector((math.cos(rz), math.sin(rz), 0))
        for s, m in ((1, m1), (-1, m2)):
            cilindro(r, largo / 2, Vector(pos) + eje * (s * largo / 4), m, rot=(0, math.radians(90), rz), bisel=0.0)
            esfera(r, Vector(pos) + eje * (s * largo / 2), m)
    capsula((0, 0, 0.45), math.radians(25), lila, blanco)
    esfera(0.28, (-1.05, 0.35, 0.28), ambar, escala=(1.3, 0.9, 0.9), rot=(0, 0, 0.6))
    esfera(0.25, (1.0, 0.55, 0.25), ambar, escala=(1.3, 0.9, 0.9), rot=(0, 0, -0.4))
    cilindro(0.3, 0.16, (-0.4, -0.95, 0.09), menta, bisel=0.06)
    cilindro(0.26, 0.14, (0.75, -0.75, 0.08), blanco, bisel=0.06)
    renderizar("suplementacion")


def evolucion():
    cols = ["#9BE7FF", "#7FD8F0", "#5FC7E8", "#3FB1DD"]
    base = material("base", "#FFFFFF", 0.3, barniz=0.5)
    flecha = material("flecha", "#FF9F6E", 0.15, barniz=1.0)
    cubo((2.6, 1.3, 0.14), (0, 0, 0.07), base, bisel=0.06)
    for i, h in enumerate((0.7, 1.1, 1.55, 2.1)):
        cubo((0.42, 0.42, h), (-0.9 + i * 0.6, 0, 0.14 + h / 2),
             material(f"barra{i}", cols[i], 0.12, barniz=1.0), bisel=0.1)
    puntos = [Vector((-1.1, -0.45, 1.1)), Vector((-0.3, -0.45, 1.45)), Vector((0.2, -0.45, 1.35)),
              Vector((1.0, -0.45, 2.3))]
    for p1, p2 in zip(puntos, puntos[1:]):
        d = p2 - p1
        o = cilindro(0.075, d.length, (p1 + p2) / 2, flecha, bisel=0.0)
        o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        esfera(0.075, p2, flecha)
    d = puntos[-1] - puntos[-2]
    o = cono(0.2, 0.0, 0.4, puntos[-1] + d.normalized() * 0.15, flecha)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    renderizar("evolucion")


def escaner():
    aro = material("aro", "#FF8FB1", 0.18, barniz=1.0)
    cristal = material("lente", "#EAF7FF", 0.0, transmision=1.0, ior=1.33)
    mango = material("mango", "#FFD27A", 0.2, barniz=1.0)
    manzana = material("manzana", "#A6E86E", 0.15, barniz=1.0, sss=0.15)
    rabo = material("rabo", "#9B6A43", 0.5)
    hoja = material("hoja", "#3FCB6B", 0.3, sss=0.2)
    rayo = material("rayo", "#7CF5FF", 0.2, emision="#7CF5FF", fuerza=3)
    esfera(0.8, (-0.35, 0.4, 0.78), manzana, escala=(1, 1, 0.9))
    cilindro(0.04, 0.35, (-0.33, 0.4, 1.58), rabo, rot=(0.2, 0.15, 0), bisel=0)
    esfera(0.26, (-0.12, 0.4, 1.62), hoja, escala=(1, 0.5, 0.12), rot=(0, -0.5, 0.3))
    # Lupa delante, mirando a cámara.
    rot_lupa = (math.radians(78), 0, math.radians(30))
    centro = Vector((0.45, -0.5, 1.05))
    poner(toro(0.6, 0.1, centro, aro, rot=rot_lupa), aro)
    cilindro(0.56, 0.06, centro, cristal, rot=rot_lupa, bisel=0.02)
    d = Vector((0.55, -0.15, -0.75)).normalized()
    p1 = centro + d * 0.68
    p2 = centro + d * 1.65
    o = cilindro(0.11, (p2 - p1).length, (p1 + p2) / 2, mango, bisel=0.04)
    o.rotation_euler = (p2 - p1).to_track_quat("Z", "Y").to_euler()
    esfera(0.11, p2, mango)
    renderizar("escaner")


def compra():
    kraft = material("kraft", "#F6D3A6", 0.55, sss=0.05)
    asa = material("asa", "#FF9E6B", 0.25, barniz=0.6)
    naranja = material("naranja", "#FFA53D", 0.25, barniz=0.6, sss=0.1)
    pan = material("pan", "#E7B27A", 0.55, sss=0.1)
    verde = material("verde", "#7EDB6A", 0.35, sss=0.25)
    leche = material("leche", "#FFFFFF", 0.25, barniz=0.5)
    tapon = material("tapon", "#6FC3FF", 0.2, barniz=0.8)
    etiqueta = material("etiqueta", "#8FE3B0", 0.3, barniz=0.5)
    # Bolsa de papel abierta por arriba.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.8))
    bolsa = bpy.context.object
    bolsa.scale = (1.7, 1.0, 1.6)
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for f in bolsa.data.polygons:
        f.select = f.normal.z > 0.9
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.delete(type="FACE")
    bpy.ops.object.mode_set(mode="OBJECT")
    sol = bolsa.modifiers.new("grosor", "SOLIDIFY")
    sol.thickness = 0.05
    poner(suavizar(bolsa, bisel=0.04, segmentos=3), kraft)
    cubo((1.74, 1.04, 0.14), (0, 0, 1.55), kraft, bisel=0.03)  # doblez del borde
    cubo((0.9, 0.02, 0.5), (0, -0.52, 0.75), etiqueta, bisel=0.05)
    for x in (-0.45, 0.45):
        t = toro(0.28, 0.04, (x, -0.42, 1.62), asa, rot=(math.radians(90), 0, 0))
        poner(t, asa)
    # Productos que asoman.
    esfera(0.36, (0.45, 0.1, 1.75), naranja)
    cilindro(0.18, 1.5, (-0.45, 0.15, 1.9), pan, rot=(math.radians(18), math.radians(-14), 0), bisel=0.16)
    cubo((0.38, 0.38, 0.9), (0.05, 0.25, 1.75), leche, bisel=0.07)
    cilindro(0.11, 0.12, (0.05, 0.25, 2.26), tapon, bisel=0.03)
    for i in range(6):
        esfera(0.3, (-0.2 + i * 0.1, -0.15, 1.75 + (i % 2) * 0.1), verde, escala=(1, 0.55, 0.16),
               rot=(0.9, 0.3 * i, 0.5 * i))
    renderizar("compra")


MODELOS = {
    "inicio": inicio, "perfil": perfil, "informes": informes, "dietaActual": dieta,
    "misDietas": mis_dietas, "suplementacion": suplementos, "evolucion": evolucion,
    "escaner": escaner, "compra": compra,
}

if __name__ == "__main__":
    elegidos = os.environ.get("ICONOS", ",".join(MODELOS)).split(",")
    fallos = []
    for n in elegidos:
        escena_nueva()
        try:
            MODELOS[n]()
        except Exception as e:  # sigue con los demás y lo informa
            import traceback
            traceback.print_exc()
            fallos.append(f"{n}: {e}")
    print("FALLOS:", fallos)
    sys.exit(1 if fallos else 0)
