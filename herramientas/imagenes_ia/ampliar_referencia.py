"""Ilustraciones de las carpetas recortadas del diseño de referencia del
usuario (herramientas/referencia/portada_referencia.jpg) y ampliadas ×4 con
Real-ESRGAN (BSD-3) para que se vean nítidas en tableta.

Los recortes excluyen el marco de la carpeta y el título (la app dibuja el
título encima con su propia tipografía).

Uso: python ampliar_referencia.py <salida>
"""
import os
import sys

import numpy as np
import torch
from PIL import Image
from spandrel import ModelLoader

# (izquierda, arriba, derecha, abajo) en la imagen de referencia (704 × 1520).
RECORTES = {
    # Segunda referencia (invernadero, v26x): solo el dibujo, sin el título.
    "perfil": (34, 203, 334, 452),
    "informes": (372, 213, 682, 432),
    "suplementacion": (36, 688, 212, 887),
    # DIETA ACTUAL: el plato (el robot IA va aparte, recortado con su silueta).
    "dietaActual": (246, 590, 452, 716),
    "misDietas": (495, 680, 676, 882),
    "compra": (40, 1094, 332, 1342),
    "evolucion": (376, 1094, 668, 1342),
}


def main():
    salida = sys.argv[1]
    os.makedirs(salida, exist_ok=True)
    torch.set_num_threads(os.cpu_count() or 4)
    modelo = ModelLoader().load_from_file(os.environ.get("ESRGAN", "RealESRGAN_x4plus.pth")).model.eval()
    ref = Image.open("herramientas/referencia/portada_referencia.jpg").convert("RGB")
    for nombre, caja in RECORTES.items():
        c = ref.crop(caja)
        x = torch.from_numpy(np.asarray(c, dtype="float32") / 255).permute(2, 0, 1)[None]
        with torch.inference_mode():
            y = modelo(x).clamp(0, 1)[0].permute(1, 2, 0).numpy()
        img = Image.fromarray((y * 255).round().astype("uint8"))
        img.save(os.path.join(salida, f"esc_{nombre}.jpg"), quality=92, optimize=True, progressive=True)
        print(nombre, c.size, "->", img.size, flush=True)
    robot(ref, modelo, salida)


def robot(ref, modelo, salida):
    """Robot asistente IA que asoma por la esquina de DIETA ACTUAL: se amplía
    ×4 y se separa del fondo con GrabCut (OpenCV) en un PNG con transparencia."""
    import cv2

    c = ref.crop((408, 545, 514, 652))
    x = torch.from_numpy(np.asarray(c, dtype="float32") / 255).permute(2, 0, 1)[None]
    with torch.inference_mode():
        y = modelo(x).clamp(0, 1)[0].permute(1, 2, 0).numpy()
    rgb = (y * 255).round().astype("uint8")
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    h, w = bgr.shape[:2]
    mascara = np.zeros((h, w), np.uint8)
    rect = (int(0.20 * w), int(0.02 * h), int(0.80 * w), int(0.97 * h))
    bgd = np.zeros((1, 65), np.float64)
    fgd = np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mascara, rect, bgd, fgd, 8, cv2.GC_INIT_WITH_RECT)
    m = np.where((mascara == 1) | (mascara == 3), 255, 0).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(m)
    k = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    m = np.where(lab == k, 255, 0).astype(np.uint8)
    m = cv2.GaussianBlur(m, (9, 9), 0)
    rgba = np.dstack([rgb, m])
    ys, xs = np.where(m > 8)
    rgba = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    Image.fromarray(rgba, "RGBA").save(os.path.join(salida, "robot_ia.png"), optimize=True)
    print("robot", rgba.shape, flush=True)


if __name__ == "__main__":
    main()
