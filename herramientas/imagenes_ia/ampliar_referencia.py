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
    "perfil": (32, 214, 332, 438),
    "informes": (374, 214, 680, 432),
    "suplementacion": (36, 690, 210, 893),
    "dietaActual": (238, 680, 462, 800),
    "misDietas": (500, 680, 672, 880),
    "compra": (40, 1090, 330, 1340),
    "evolucion": (378, 1092, 666, 1340),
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


if __name__ == "__main__":
    main()
