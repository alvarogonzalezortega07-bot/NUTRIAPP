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
    "dietaActual": (238, 428, 538, 874),
    "misDietas": (536, 502, 747, 813),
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
SIN_REFLEJO = {"evolucion": 680 / 908}  # fracción del alto que se conserva
ROBOT = (625, 255, 735, 370)  # robot de INFORMES en ilustraciones_sueltas.jpg
FONDO_CARPETAS = (61, 45, 33)  # BGR del fondo liso


def ampliar(modelo, bgr):
    rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
    x = torch.from_numpy(rgb.astype("float32") / 255).permute(2, 0, 1)[None]
    with torch.inference_mode():
        y = modelo(x).clamp(0, 1)[0].permute(1, 2, 0).numpy()
    return cv2.cvtColor((y * 255).round().astype("uint8"), cv2.COLOR_RGB2BGR)


ESCALA = 2.5  # ×4 con Real-ESRGAN y reducción Lanczos a ×2,5 (nitidez sin peso)


def reducir(img, w, h):
    return cv2.resize(img, (w, h), interpolation=cv2.INTER_LANCZOS4)


def separar(color, fondo, alfa):
    a = alfa[..., None]
    col = np.clip((color - (1 - a) * fondo) / np.maximum(a, 1e-3), 0, 255)
    return np.dstack([col, alfa * 255]).round().astype(np.uint8)


def pluma(alfa, ancho):
    """Lleva el alfa a 0 en los bordes del recorte (sin cortes rectos)."""
    h, w = alfa.shape
    e = np.minimum.outer(np.minimum(np.arange(h), np.arange(h)[::-1]), np.minimum(np.arange(w), np.arange(w)[::-1]))
    return alfa * np.clip(e / ancho, 0, 1)


def recortar_alfa(rgba):
    ys, xs = np.where(rgba[..., 3] > 6)
    return rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def guardar(ruta, rgba):
    cv2.imwrite(ruta, rgba, [cv2.IMWRITE_WEBP_QUALITY, 92])


def main():
    salida = sys.argv[1]
    os.makedirs(salida, exist_ok=True)
    torch.set_num_threads(os.cpu_count() or 4)
    up = ModelLoader().load_from_file(os.environ.get("ESRGAN", "RealESRGAN_x4plus.pth")).model.eval()
    car = cv2.imread("herramientas/referencia/carpetas_vacias.jpg")
    ilu = cv2.imread("herramientas/referencia/ilustraciones_sueltas.jpg")
    fondo_car = np.array(FONDO_CARPETAS, np.float32)
    # Fondo azul noche de las ilustraciones, estimado en toda la imagen.
    fi = ilu.astype(np.float32)
    k = 121
    fondo_ilu = np.dstack([
        cv2.GaussianBlur(cv2.morphologyEx(fi[..., c], cv2.MORPH_OPEN, np.ones((k, k), np.uint8)), (0, 0), 40)
        for c in range(3)
    ])
    alfa_ilu = np.clip((np.linalg.norm(fi - fondo_ilu, axis=2) - 26) / (70 - 26), 0, 1)
    alfa_car = np.clip((np.linalg.norm(car.astype(np.float32) - fondo_car, axis=2) - 14) / (60 - 14), 0, 1)
    for nombre, (x0, y0, x1, y1) in CARPETAS.items():
        w, h = round((x1 - x0) * ESCALA), round((y1 - y0) * ESCALA)
        color = reducir(ampliar(up, car[y0:y1, x0:x1]), w, h).astype(np.float32)
        alfa = cv2.resize(pluma(alfa_car[y0:y1, x0:x1], 4), (w, h), interpolation=cv2.INTER_LINEAR)
        rgba = separar(color, fondo_car, alfa)
        archivo = "plataforma_ia.webp" if nombre == "plataforma" else f"carpeta_{nombre}.webp"
        guardar(os.path.join(salida, archivo), rgba)
        print(archivo, rgba.shape, flush=True)
    for nombre, (x0, y0, x1, y1) in ILUSTRACIONES.items():
        w, h = round((x1 - x0) * ESCALA), round((y1 - y0) * ESCALA)
        color = reducir(ampliar(up, ilu[y0:y1, x0:x1]), w, h).astype(np.float32)
        fondo = cv2.resize(fondo_ilu[y0:y1, x0:x1], (w, h), interpolation=cv2.INTER_CUBIC)
        alfa = cv2.resize(pluma(alfa_ilu[y0:y1, x0:x1], 12), (w, h), interpolation=cv2.INTER_LINEAR)
        rgba = recortar_alfa(separar(color, fondo, alfa))
        if nombre in SIN_REFLEJO:
            # Sin el reflejo bajo la plataforma (no aparece en su diseño).
            corte = round(rgba.shape[0] * SIN_REFLEJO[nombre])
            rgba = rgba[:corte].copy()
            rgba[-12:, :, 3] = (rgba[-12:, :, 3] * np.linspace(1, 0, 12)[:, None]).astype(np.uint8)
        guardar(os.path.join(salida, f"ilu_{nombre}.webp"), rgba)
        print(f"ilu_{nombre}.webp", rgba.shape, flush=True)
    # Robot IA completo (el de INFORMES) para DIETA ACTUAL: forma marcada a
    # mano (cabeza, cuerpo, brazos y antena) para separarlo del monitor y que
    # el visor oscuro quede opaco.
    x0, y0, x1, y1 = ROBOT
    forma = np.zeros(ilu.shape[:2], np.uint8)
    def P(x, y):
        return (int(580 + x / 3), int(260 + y / 3))
    cv2.ellipse(forma, P(330, 92), (int(118 / 3), int(88 / 3)), 0, 0, 360, 255, -1)
    cv2.ellipse(forma, P(305, 240), (int(72 / 3), int(72 / 3)), 0, 0, 360, 255, -1)
    cv2.fillPoly(forma, [np.array([P(145, 115), P(200, 118), P(270, 165), P(255, 200), P(150, 145)])], 255)
    cv2.fillPoly(forma, [np.array([P(360, 165), P(400, 170), P(445, 265), P(415, 285), P(355, 215)])], 255)
    cv2.fillPoly(forma, [np.array([P(405, 0), P(440, 0), P(440, 30), P(425, 70), P(410, 60)])], 255)
    interior = cv2.GaussianBlur(cv2.erode(forma, np.ones((5, 5), np.uint8)).astype(np.float32) / 255, (0, 0), 0.8)
    borde = cv2.GaussianBlur(forma.astype(np.float32) / 255, (0, 0), 1.0)
    alfa_r = np.maximum(alfa_ilu * borde, interior)[y0:y1, x0:x1]
    w, h = round((x1 - x0) * 4), round((y1 - y0) * 4)
    color = ampliar(up, ilu[y0:y1, x0:x1]).astype(np.float32)
    fondo = cv2.resize(fondo_ilu[y0:y1, x0:x1], (w, h), interpolation=cv2.INTER_CUBIC)
    alfa = cv2.resize(alfa_r, (w, h), interpolation=cv2.INTER_LINEAR)
    rgba = recortar_alfa(separar(color, fondo, alfa))
    guardar(os.path.join(salida, "robot_ia.webp"), rgba)
    print("robot_ia.webp", rgba.shape, flush=True)


if __name__ == "__main__":
    main()
