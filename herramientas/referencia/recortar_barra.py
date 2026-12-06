# Recorta los iconos de la barra inferior de la imagen de referencia del usuario
# (herramientas/referencia/barra_iconos_referencia.png) separando el fondo azul
# claro por inundación desde los bordes. Uso: python herramientas/referencia/recortar_barra.py
import os; os.makedirs('salida_barra', exist_ok=True)
import numpy as np
from PIL import Image
from scipy import ndimage

im = np.array(Image.open('herramientas/referencia/barra_iconos_referencia.png').convert('RGB')).astype(np.float32)
H, W, _ = im.shape
# Columnas de cada icono (según los títulos) y franja vertical de iconos+pedestal.
cajas = {
    'perfil': (44, 340), 'informes': (345, 632), 'suplementacion': (636, 912),
    'inicio': (905, 1262), 'dietaActual': (1241, 1548), 'misDietas': (1548, 1840), 'evolucion': (1840, 2132),
}
Y0, Y1 = 107, 500
for n, (x0, x1) in cajas.items():
    c = im[Y0:Y1, x0:x1]
    h, w, _ = c.shape
    # Fondo local: mediana del borde del recorte.
    borde = np.concatenate([c[0], c[-1], c[:, 0], c[:, -1]])
    fondo = np.median(borde, 0)
    d = np.sqrt(((c - fondo) ** 2).sum(2))
    # También es fondo el azul claro poco saturado y muy luminoso (degradado del panel).
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    mn = np.minimum(np.minimum(r, g), b)
    claro = ((b > 238) & (g > 222) & (r > 165) & (r < 215) & (b - r > 30)) | \
            ((mn > 150) & ((r + g + b) / 3 > 205) & (((g - r) > 25) | ((b - r) > 25)))
    if n == 'inicio':
        # Resplandor menta del «activo» de la referencia: fuera (la app pinta
        # su propio halo solo al pulsar).
        claro |= (g > 228) & (b > 195) & (b < 244) & (r > 95) & (r < 215)
    candidato = (d < 26) | claro
    lab, _ = ndimage.label(candidato)
    bordes = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    fondo_m = np.isin(lab, list(bordes))
    # Alfa suave: distancia al fondo.
    dist = ndimage.distance_transform_edt(~fondo_m)
    alfa = np.clip(dist / 2.0, 0, 1)
    # Quita islas diminutas.
    lab2, k = ndimage.label(alfa > 0)
    if k:
        tam = ndimage.sum(np.ones_like(alfa), lab2, range(1, k + 1))
        for i, t in enumerate(tam, 1):
            if t < 40:
                alfa[lab2 == i] = 0
    rgba = np.dstack([c, alfa * 255]).astype(np.uint8)
    out = Image.fromarray(rgba, 'RGBA')
    bb = out.getchannel('A').point(lambda a: 255 if a > 10 else 0).getbbox()
    out = out.crop(bb)
    lado = max(out.size)
    lienzo = Image.new('RGBA', (lado, lado))
    lienzo.alpha_composite(out, ((lado - out.width) // 2, lado - out.height))
    lienzo.resize((320, 320), Image.LANCZOS).save(f'salida_barra/{n}.png', optimize=True)
    print(n, out.size)
# Mosaico de revisión sobre fondo oscuro y claro.
nombres = list(cajas)
m = Image.new('RGBA', (7 * 200, 420), (6, 27, 59, 255))
for i, n in enumerate(nombres):
    t = Image.open(f'salida_barra/{n}.png').resize((190, 190))
    m.alpha_composite(t, (i * 200 + 5, 10))
    claro = Image.new('RGBA', (190, 190), (201, 239, 254, 255)); claro.alpha_composite(t)
    m.alpha_composite(claro, (i * 200 + 5, 220))
m.save('salida_barra/00_mosaico.png')
