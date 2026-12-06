"""Iconos 3D de la barra inferior de NUTRIAPP (Blender/Cycles en CI).

Mismo diseño que los iconos ilustrados bio-digitales 2.5D (iconos_barra.dart),
modelado en 3D real: el objeto del tema de cada carpeta sobre un islote
flotante de musgo y cristal con raíces de luz, cristales y esporas. Fondo
transparente y sin recuadro (el halo de color al pulsar lo pinta la app).

Uso: python barra3d.py <carpeta_salida> [tamaño]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import render_iconos as R  # noqa: E402

SALIDA = sys.argv[1] if len(sys.argv) > 1 else "salida"
TAM = int(sys.argv[2]) if len(sys.argv) > 2 else 512
os.makedirs(SALIDA, exist_ok=True)

M = R.material


def neon(nombre, hexa, fuerza=2.2):
    return M(nombre, hexa, 0.3, emision=hexa, fuerza=fuerza)


def hoja(pos, rot, tam=0.22, col="#3FCF5A"):
    return R.esfera(tam, pos, M("hoja" + col, col, 0.35, sss=0.3, barniz=0.4), escala=(1, 0.38, 0.08), rot=rot)


def brote(pos, tam=0.2):
    hoja((pos[0] - tam * 0.45, pos[1], pos[2] + tam * 0.35), (0, math.radians(-35), 0), tam, "#7CFF5A")
    hoja((pos[0] + tam * 0.45, pos[1], pos[2] + tam * 0.45), (0, math.radians(35), 0), tam * 0.9, "#3FCF5A")


# ------------------------------------------------------------------ islote

def islote():
    musgo = M("musgo", "#3DBA5C", 0.75, sss=0.25)
    roca = M("roca_cristal", "#1A4B6E", 0.25, barniz=0.6)
    veta = neon("veta", "#5CF2FF", 5)
    raiz = neon("raiz", "#7CFFB2", 6)
    cristal = M("cristal_islote", "#8FF6FF", 0.03, transmision=0.85, emision="#22D8FF", fuerza=0.8)
    hierba = M("hierba", "#9CFF6B", 0.5, sss=0.3)
    R.cilindro(0.86, 0.12, (0, 0, -0.06), musgo, bisel=0.05, vertices=64)
    R.cono(0.86, 0.14, 0.48, (0, 0, -0.36), roca, rot=(math.pi, 0, 0))
    for a in (0.3, 1.9, 3.6, 5.0):
        R.cubo((0.02, 0.02, 0.36), (0.5 * math.cos(a), 0.5 * math.sin(a), -0.3), veta,
               rot=(0.5 * math.sin(a), -0.5 * math.cos(a), 0), bisel=0)
    random.seed(5)
    for k in range(5):
        a = k * math.tau / 5 + 0.4
        r = random.uniform(0.12, 0.3)
        largo = random.uniform(0.12, 0.26)
        x, y = r * math.cos(a), r * math.sin(a)
        R.cilindro(0.016, largo, (x, y, -0.55 - largo / 2), raiz, bisel=0, vertices=12)
        R.esfera(0.035, (x, y, -0.57 - largo), raiz)
    for a in (2.4, 4.2, 5.6):
        R.cono(0.07, 0.0, 0.24, (0.74 * math.cos(a), 0.74 * math.sin(a), 0.08), cristal,
               rot=(0.25 * math.sin(a), -0.25 * math.cos(a), 0))
    for k in range(14):
        a = k * math.tau / 14
        R.cono(0.025, 0.0, 0.12, (0.78 * math.cos(a), 0.78 * math.sin(a), 0.06), hierba,
               rot=(0.3 * math.sin(a), -0.3 * math.cos(a), 0))


def esporas():
    luz = neon("espora", "#9FF8FF", 2.5)
    for (x, y, z) in ((-0.95, 0.2, 1.3), (1.0, 0.1, 1.5), (1.0, -0.2, 0.6), (-1.0, -0.1, 0.5)):
        R.esfera(0.035, (x, y, z), luz)


# ------------------------------------------------------------------ temas

def perfil():
    cuerpo = M("cuerpo_holo", "#4FC8FF", 0.15, barniz=0.8, sss=0.2, emision="#1E8BFF", fuerza=0.9)
    R.esfera(0.46, (0, 0, 0.3), cuerpo, escala=(1.3, 0.6, 0.78))
    R.cilindro(0.12, 0.16, (0, 0, 0.72), cuerpo, bisel=0.02)
    R.esfera(0.26, (0, 0, 1.0), M("cabeza_holo", "#9EEBFF", 0.1, barniz=1.0, sss=0.3, emision="#1E8BFF", fuerza=0.7))
    # Venas bio y corazón.
    vena = neon("vena", "#7CFFB2", 5)
    R.cilindro(0.015, 0.42, (0, -0.29, 0.36), vena, rot=(0.15, 0, 0), bisel=0, vertices=10)
    R.esfera(0.07, (0.08, -0.27, 0.52), neon("corazon_p", "#FF3D7F", 2.5))
    brote((0, 0, 1.26), 0.18)
    # Hélice de ADN.
    rosa, verde, barra = neon("adn_r", "#FF3FC8", 2.4), neon("adn_v", "#2EE68A", 2.4), neon("adn_b", "#22C8FF", 1.6)
    for k in range(11):
        z = 0.2 + k * 0.12
        a = k * 0.75
        p1 = (0.78 + 0.16 * math.cos(a), 0.16 * math.sin(a), z)
        p2 = (0.78 - 0.16 * math.cos(a), -0.16 * math.sin(a), z)
        R.esfera(0.05, p1, rosa)
        R.esfera(0.05, p2, verde)
        R.cilindro(0.012, 0.3, (0.78, 0, z), barra, rot=(math.pi / 2, 0, a + math.pi / 2), bisel=0, vertices=8)
    R.esfera(0.12, (-0.68, 0, 1.0), neon("orbe", "#FFB02E", 2.5))
    islote()
    esporas()


def informes():
    papel = M("pergamino", "#FFF8EA", 0.45, sss=0.15)
    rollo = M("rollo", "#8A4CF0", 0.25, barniz=0.8)
    R.cubo((0.95, 0.06, 1.05), (0, 0, 0.72), papel, bisel=0.02)
    for z in (0.2, 1.25):
        R.cilindro(0.08, 1.1, (0, 0, z), rollo, rot=(0, math.pi / 2, 0), bisel=0.02)
        for x in (-0.58, 0.58):
            R.esfera(0.09, (x, 0, z), M("pomo", "#FFD36B", 0.2, metal=0.9))
    rojo = neon("ecg", "#FF1F5A", 3)
    pts = [(-0.38, 0.8), (-0.2, 0.8), (-0.12, 0.98), (-0.02, 0.58), (0.08, 0.88), (0.16, 0.8), (0.38, 0.8)]
    for (x1, z1), (x2, z2) in zip(pts, pts[1:]):
        d = math.hypot(x2 - x1, z2 - z1)
        R.cubo((d, 0.02, 0.035), ((x1 + x2) / 2, -0.045, (z1 + z2) / 2), rojo,
               rot=(0, -math.atan2(z2 - z1, x2 - x1), 0), bisel=0)
    linea = M("linea", "#A08CE0", 0.4)
    for k, ancho in enumerate((0.62, 0.45)):
        R.cubo((ancho, 0.02, 0.03), (-0.05 - (0.62 - ancho) / 2, -0.045, 0.48 - k * 0.1), linea, bisel=0)
    # Corazón de cristal.
    vidrio = M("corazon_cristal", "#FF4F7F", 0.05, transmision=0.6, emision="#FF2D6B", fuerza=2.2, barniz=1.0)
    R.esfera(0.17, (0.52, -0.25, 0.62), vidrio)
    R.esfera(0.17, (0.76, -0.25, 0.62), vidrio)
    R.cono(0.25, 0.0, 0.34, (0.64, -0.25, 0.42), vidrio, rot=(math.pi, 0, 0))
    islote()
    esporas()


def capsula(pos, rz, ry=0.6):
    roja = M("caps_r", "#E8261C", 0.15, barniz=1.0)
    blanca = M("caps_b", "#F4F8FF", 0.2, barniz=1.0)
    d = Vector((math.cos(rz) * math.cos(ry), math.sin(rz) * math.cos(ry), math.sin(ry)))
    rot = d.to_track_quat("Z", "Y").to_euler()
    for s, m in ((-1, roja), (1, blanca)):
        c = Vector(pos) + d * (0.09 * s)
        R.cilindro(0.08, 0.18, tuple(c), m, rot=tuple(rot), bisel=0)
        R.esfera(0.08, tuple(Vector(pos) + d * (0.18 * s)), m)


def suplementacion():
    vidrio = M("matraz", "#DFF8FF", 0.02, transmision=0.95, ior=1.45)
    R.esfera(0.5, (0, 0, 0.55), vidrio)
    R.cilindro(0.15, 0.5, (0, 0, 1.18), vidrio, bisel=0.01)
    R.esfera(0.45, (0, 0, 0.5), M("elixir", "#FF8A1E", 0.1, transmision=0.4, emision="#FF7A00", fuerza=2.5),
             escala=(1, 1, 0.62))
    burbuja = M("burbuja", "#FFF2C2", 0.05, emision="#FFD36B", fuerza=1.2)
    for (x, y, z, r) in ((-0.12, -0.25, 0.52, 0.05), (0.1, -0.28, 0.62, 0.035), (0.2, -0.2, 0.45, 0.04)):
        R.esfera(r, (x, y, z), burbuja)
    R.cilindro(0.16, 0.16, (0, 0, 1.48), M("corcho", "#C88A55", 0.7), bisel=0.02)
    brote((0, 0, 1.62), 0.2)
    capsula((-0.78, -0.1, 1.1), 0.4)
    capsula((0.8, 0.0, 1.25), 2.6, -0.5)
    islote()
    esporas()


def dieta():
    R.cuenco((0, 0, 0.46), 0.62, "#E9FBF6")
    R.toro(0.6, 0.035, (0, 0, 0.46), neon("filo_cuenco", "#2EE68A", 2.2))
    R.hojas((0, 0.05, 0.42), 8, 0.3, "#4CCB3A")
    R.hojas((0.1, -0.1, 0.5), 5, 0.24, "#8EE84A")
    R.tomate((0.28, -0.12, 0.58), 0.15)
    R.tomate((-0.25, 0.2, 0.56), 0.12)
    R.esfera(0.13, (-0.2, -0.22, 0.58), M("huevo", "#FFFFFF", 0.3, sss=0.2), escala=(1, 1, 0.55))
    R.esfera(0.06, (-0.2, -0.22, 0.64), M("yema", "#FFB800", 0.2, barniz=0.8))
    vapor = M("vapor", "#9FF8FF", 0.1, transmision=0.6, emision="#22C8FF", fuerza=1.4)
    for k, x in enumerate((-0.2, 0.0, 0.2)):
        for j in range(5):
            R.esfera(0.045 - j * 0.005, (x + 0.06 * math.sin(j * 1.3 + k), 0.0, 0.84 + j * 0.13), vapor)
    islote()
    esporas()


def mis_dietas():
    tapa = M("tapa_libro", "#D0178E", 0.25, barniz=0.8)
    hojas_m = M("paginas", "#FFF8EE", 0.5)
    for s in (-1, 1):
        R.cubo((0.62, 0.95, 0.05), (s * 0.31, 0, 0.12 + 0.05), tapa, rot=(0, s * math.radians(-12), 0), bisel=0.02)
        R.cubo((0.58, 0.88, 0.07), (s * 0.3, 0, 0.21), hojas_m, rot=(0, s * math.radians(-12), 0), bisel=0.02)
        for k in range(3):
            R.cubo((0.38, 0.03, 0.01), (s * 0.3, -0.25 + k * 0.18, 0.27), M("renglon", "#E79AC8", 0.4),
                   rot=(0, s * math.radians(-12), 0), bisel=0)
    oro = neon("estela", "#FFB02E", 2.2)
    verde = M("tenedor", "#2AA84A", 0.25, metal=0.3, barniz=1.0, emision="#1E9E3A", fuerza=0.5)
    naranja = M("cuchara", "#FF8A1E", 0.25, metal=0.3, barniz=1.0, emision="#E06A00", fuerza=0.5)
    # Tenedor flotando.
    R.cilindro(0.05, 0.6, (-0.42, 0, 0.95), verde, rot=(0, math.radians(-20), 0), bisel=0)
    R.cubo((0.22, 0.05, 0.06), (-0.32, 0, 1.25), verde, rot=(0, math.radians(-20), 0), bisel=0.01)
    for dx in (-0.08, 0, 0.08):
        R.cilindro(0.022, 0.22, (-0.29 + dx, 0, 1.38), verde, rot=(0, math.radians(-20), 0), bisel=0, vertices=10)
    # Cuchara flotando.
    R.cilindro(0.05, 0.6, (0.42, 0, 0.95), naranja, rot=(0, math.radians(20), 0), bisel=0)
    R.esfera(0.15, (0.31, 0, 1.36), naranja, escala=(1, 0.55, 1.3), rot=(0, math.radians(20), 0))
    for k in range(8):
        t = k / 7
        for s in (-1, 1):
            R.esfera(0.02, (s * (0.05 + 0.3 * t), 0, 0.35 + 0.55 * t), oro)
    R.esfera(0.07, (0, 0, 1.5), neon("destello", "#FFD36B", 3))
    islote()
    esporas()


def evolucion():
    cristal = M("pilar", "#2EE6D0", 0.04, transmision=0.6, emision="#0FA898", fuerza=0.9, barniz=1.0)
    alturas = (0.4, 0.65, 0.9, 1.2)
    for k, h in enumerate(alturas):
        x = -0.6 + k * 0.4
        R.cilindro(0.15, h, (x, 0, h / 2), cristal, bisel=0.01, vertices=6)
        R.cono(0.15, 0.0, 0.2, (x, 0, h + 0.1), cristal)
    # Enredadera que trepa.
    tallo = M("tallo_vid", "#3FCF5A", 0.4, emision="#2AA84A", fuerza=0.8)
    for k in range(26):
        t = k / 25
        R.esfera(0.035, (-0.75 + 1.25 * t, -0.18 + 0.05 * math.sin(t * 9), 0.15 + 1.15 * t ** 1.2), tallo)
    hoja((-0.45, -0.22, 0.45), (0.3, 0.4, 0.5), 0.14)
    hoja((0.05, -0.22, 0.85), (0.3, -0.4, -0.3), 0.14)
    # Flecha dorada.
    oro = M("flecha", "#FFB02E", 0.2, metal=0.7, barniz=1.0, emision="#FF8A00", fuerza=1.2)
    d = Vector((1, 0, 1)).normalized()
    rot = d.to_track_quat("Z", "Y").to_euler()
    R.cilindro(0.05, 0.5, (0.45, -0.1, 1.35), oro, rot=tuple(rot), bisel=0)
    R.cono(0.14, 0.0, 0.28, (0.67, -0.1, 1.57), oro, rot=tuple(rot))
    islote()
    esporas()


def compra():
    mimbre = M("mimbre", "#C88A3A", 0.6)
    for k in range(5):
        R.toro(0.62 - k * 0.03, 0.05, (0, 0, 0.12 + k * 0.1), mimbre)
    R.cilindro(0.5, 0.05, (0, 0, 0.1), mimbre, bisel=0)
    R.toro(0.55, 0.035, (0, 0, 0.6), mimbre, rot=(math.pi / 2, 0, 0))
    R.tomate((0.2, -0.1, 0.62), 0.2)
    R.naranja_entera((-0.22, 0.05, 0.62), 0.24)
    R.esfera(0.2, (0.05, 0.25, 0.6), M("manzana", "#7CD23A", 0.2, barniz=0.8))
    brote((0.05, 0.25, 0.8), 0.12)
    islote()
    esporas()


def inicio():
    vidrio = M("cupula", "#8FDFFF", 0.03, transmision=0.75, emision="#1E6EF0", fuerza=0.5)
    muro = M("muro", "#E8F4FF", 0.35, barniz=0.5)
    R.cilindro(0.66, 0.4, (0, 0, 0.2), muro, bisel=0.03)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.68, location=(0, 0, 0.4), segments=48, ring_count=24)
    o = bpy.context.object
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for v in o.data.vertices:
        v.select = v.co.z < -0.01
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.delete(type="VERT")
    bpy.ops.object.mode_set(mode="OBJECT")
    R.poner(R.suavizar(o), vidrio)
    nervio = neon("nervio", "#2EE68A", 2.0)
    for a in (0, math.pi / 3, 2 * math.pi / 3):
        R.toro(0.69, 0.015, (0, 0, 0.4), nervio, rot=(math.pi / 2, 0, a))
    R.toro(0.69, 0.018, (0, 0, 0.4), nervio)
    puerta = neon("puerta", "#FFA41E", 2.4)
    d = Vector((3.3, -7.0, 0)).normalized()
    ang = math.atan2(d.x, -d.y)
    for (off, tam, m) in ((0.0, (0.3, 0.06, 0.42), puerta),):
        R.cubo(tam, (0.66 * d.x, 0.66 * d.y, 0.24), m, rot=(0, 0, ang), bisel=0.03)
    for da in (-0.75, 0.75):
        a2 = math.atan2(d.y, d.x) + da
        R.esfera(0.09, (0.62 * math.cos(a2), 0.62 * math.sin(a2), 0.27), neon("ventana", "#FFC94A", 2.2),
                 escala=(1, 1, 1), rot=(0, 0, 0))
    brote((0, 0, 1.1), 0.22)
    islote()
    esporas()


MODELOS = {
    "perfil": perfil, "informes": informes, "suplementacion": suplementacion, "dietaActual": dieta,
    "misDietas": mis_dietas, "evolucion": evolucion, "compra": compra, "inicio": inicio,
}


def renderizar(nombre):
    R.normalizar(2.1)
    R.estudio()
    sc = bpy.context.scene
    sc.render.film_transparent = True
    sc.render.resolution_x = TAM
    sc.render.resolution_y = TAM
    # Cámara algo más frontal y cercana para que el icono llene el cuadro.
    cam = sc.camera
    cam.location = (3.3, -7.0, 3.2)
    cam.data.lens = 72
    objetivo = Vector((0, 0, 1.0))
    cam.rotation_euler = (objetivo - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(SALIDA, f"{nombre}.png")
    bpy.ops.render.render(write_still=True)
    print("renderizado", nombre, flush=True)


if __name__ == "__main__":
    elegidos = os.environ.get("ICONOS", ",".join(MODELOS)).split(",")
    fallos = []
    for n in elegidos:
        R.escena_nueva()
        try:
            MODELOS[n]()
            renderizar(n)
        except Exception as e:
            import traceback
            traceback.print_exc()
            fallos.append(f"{n}: {e}")
    print("FALLOS:", fallos)
    sys.exit(1 if fallos else 0)
