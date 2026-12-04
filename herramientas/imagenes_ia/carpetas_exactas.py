"""Carpetas, ilustraciones y plataforma IA EXACTAS de las imágenes del usuario.

- herramientas/referencia/carpetas_vacias.jpg (768 × 1376): las 7 carpetas
  vacías con sus enredaderas y la plataforma IA, sobre fondo liso.
- herramientas/referencia/ilustraciones_sueltas.jpg (768 × 1376): las 7
  ilustraciones sobre fondo azul noche.

Cada pieza se recorta, se amplía ×4 con Real-ESRGAN (BSD-3) y se separa del
fondo por diferencia de color (clave de color con «des-premultiplicado»): el
cristal y los brillos conservan su transparencia natural. Salen PNG con
canal alfa listos para la app.

Uso: python carpetas_exactas.py <salida>
"""
import os
import sys

import cv2
import numpy as np
import torch
from PIL import Image
from spandrel import ModelLoader

CARPETAS = {
    # recorte (con enredaderas y adornos) en carpetas_vacias.jpg
    "perfil": (22, 40, 370, 409),
    "informes": (386, 36, 765, 409),
    "suplementacion": (0, 460, 234, 832),
    "dietaActual": (238, 428, 542, 874),
    "misDietas": (534, 502, 747, 813),
    "compra": (20, 873, 340, 1205),
    "evolucion": (421, 871, 753, 1202),
    "plataforma": (185, 1193, 583, 1366),
}
ILUSTRACIONES = {
    "perfil": (13, 74, 379, 469),
    "informes": (400, 121, 742, 399),
    "suplementacion": (2, 597, 271, 872),
    "dietaActual": (237, 502, 532, 769),
    "misDietas": (521, 592, 766, 855),
    "compra": (26, 976, 363, 1314),
    "evolucion": (407, 990, 739, 1364),
}
FONDO_CARPETAS = (61, 45, 33)  # BGR del fondo liso


def ampliar(modelo, bgr):
    rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
    x = torch.from_numpy(rgb.astype("float32") / 255).permute(2, 0, 1)[None]
    with torch.inference_mode():
        y = modelo(x).clamp(0, 1)[0].permute(1, 2, 0).numpy()
    return cv2.cvtColor((y * 255).round().astype("uint8"), cv2.COLOR_RGB2BGR)


def clave(f, fondo, t0, t1):
    d = np.linalg.norm(f - fondo, axis=2)
    a = np.clip((d - t0) / (t1 - t0), 0, 1)
    a = cv2.GaussianBlur(a, (0, 0), 1.2)
    col = np.clip((f - (1 - a[..., None]) * fondo) / np.maximum(a[..., None], 1e-3), 0, 255)
    return np.dstack([col, a * 255]).astype(np.uint8)


def clave_uniforme(bgr, fondo):
    f = bgr.astype(np.float32)
    return clave(f, np.array(fondo, np.float32), 14, 60)


def clave_degradado(bgr):
    """Fondo azul noche con viñeta: se estima por apertura morfológica."""
    f = bgr.astype(np.float32)
    k = max(31, (min(bgr.shape[:2]) // 6) | 1)
    fondo = np.dstack([
        cv2.GaussianBlur(cv2.morphologyEx(f[..., c], cv2.MORPH_OPEN, np.ones((k, k), np.uint8)), (0, 0), k / 3)
        for c in range(3)
    ])
    return clave(f, fondo, 10, 55)


def recortar_alfa(rgba):
    ys, xs = np.where(rgba[..., 3] > 6)
    return rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1], (int(xs.min()), int(ys.min()))


def main():
    salida = sys.argv[1]
    os.makedirs(salida, exist_ok=True)
    torch.set_num_threads(os.cpu_count() or 4)
    up = ModelLoader().load_from_file(os.environ.get("ESRGAN", "RealESRGAN_x4plus.pth")).model.eval()
    car = cv2.imread("herramientas/referencia/carpetas_vacias.jpg")
    ilu = cv2.imread("herramientas/referencia/ilustraciones_sueltas.jpg")
    for nombre, (x0, y0, x1, y1) in CARPETAS.items():
        g = ampliar(up, car[y0:y1, x0:x1])
        rgba = clave_uniforme(g, FONDO_CARPETAS)
        archivo = "plataforma_ia.png" if nombre == "plataforma" else f"carpeta_{nombre}.png"
        cv2.imwrite(os.path.join(salida, archivo), rgba, [cv2.IMWRITE_PNG_COMPRESSION, 9])
        print(archivo, rgba.shape, flush=True)
    for nombre, (x0, y0, x1, y1) in ILUSTRACIONES.items():
        g = ampliar(up, ilu[y0:y1, x0:x1])
        rgba, desp = recortar_alfa(clave_degradado(g))
        cv2.imwrite(os.path.join(salida, f"ilu_{nombre}.png"), rgba, [cv2.IMWRITE_PNG_COMPRESSION, 9])
        print(f"ilu_{nombre}.png", rgba.shape, desp, flush=True)


if __name__ == "__main__":
    main()
