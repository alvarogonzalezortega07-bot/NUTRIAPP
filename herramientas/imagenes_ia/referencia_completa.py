"""Carpetas y fondo EXACTOS del diseño de referencia del usuario
(herramientas/referencia/portada_referencia.jpg, 704 × 1520).

1. Interiores completos de las 7 carpetas (a sangre, también la zona del
   título): el título impreso en la referencia se borra con relleno por IA
   (Stable Diffusion inpainting, DreamShaper 8 inpainting, CreativeML
   OpenRAIL-M) solo en los píxeles de las letras, y el resultado se amplía
   ×4 con Real-ESRGAN (BSD-3). La app vuelve a escribir el título en el mismo
   sitio con su tipografía.
2. Fondo de la portada: la misma imagen con las carpetas, la marca, el robot
   y la plataforma IA borrados y reconstruidos por la IA (invernadero), y
   ampliada ×4.

Todo corre en la CPU del ejecutor de GitHub; en la app solo van las imágenes.
Uso: python referencia_completa.py <salida>
"""
import os
import sys

import cv2
import numpy as np
import torch
from diffusers import StableDiffusionInpaintPipeline
from PIL import Image, ImageFilter
from spandrel import ModelLoader

REF = "herramientas/referencia/portada_referencia.jpg"

# Interior de cada carpeta (dentro del marco de neón) y franja del título.
CARPETAS = {
    "perfil": ((40, 214, 328, 518), (452, 514), "dark blue glossy glass panel with soft cyan glow and tiny sparkles"),
    "informes": ((378, 212, 678, 518), (430, 514), "dark violet purple glossy glass panel with soft glow and sparkles"),
    "suplementacion": ((40, 664, 204, 946), (884, 922), "glossy orange amber glass panel with soft warm glow"),
    "dietaActual": ((244, 588, 460, 940), (858, 932), "dark green glossy glass panel with soft lime glow"),
    "misDietas": ((500, 656, 670, 946), (886, 942), "glossy magenta pink glass panel with soft glow"),
    "compra": ((36, 1002, 328, 1336), (1024, 1088), "blue glossy glass panel with soft glow and tiny sparkles"),
    "evolucion": ((378, 1002, 678, 1336), (1024, 1088), "teal green glossy glass panel with soft glow"),
}

# Zonas que se borran del fondo (carpetas con su halo, marca, robot y
# plataforma IA), en la imagen de referencia.
BORRAR_FONDO = [
    (18, 176, 350, 538), (356, 176, 700, 538),
    (20, 628, 222, 964), (222, 540, 480, 960), (480, 628, 690, 964),
    (14, 966, 348, 1356), (354, 966, 702, 1356),
    (398, 536, 528, 664),
    (140, 0, 566, 156),
    (120, 1340, 590, 1520),
]
FONDO_PROMPT = (
    "futuristic bioluminescent greenhouse laboratory interior at night, glass domes, glowing green plants, "
    "vines and leaves, teal and blue ambient light, circuit lines, digital illustration, highly detailed"
)
NEG = "text, letters, words, watermark, logo, people, person, woman, face, blurry, lowres"


def ampliar(modelo, img):
    x = torch.from_numpy(np.asarray(img.convert("RGB"), dtype="float32") / 255).permute(2, 0, 1)[None]
    with torch.inference_mode():
        y = modelo(x).clamp(0, 1)[0].permute(1, 2, 0).numpy()
    return Image.fromarray((y * 255).round().astype("uint8"))


def rellenar(pipe, img, mascara, prompt, lado_max=512, pasos=30, semilla=7):
    """Rellena con IA las zonas blancas de `mascara` y devuelve la imagen al
    tamaño original, conservando intactos los píxeles fuera de la máscara."""
    w, h = img.size
    esc = lado_max / max(w, h)
    tw, th = max(64, int(round(w * esc / 8)) * 8), max(64, int(round(h * esc / 8)) * 8)
    r = pipe(
        prompt=prompt,
        negative_prompt=NEG,
        image=img.resize((tw, th), Image.LANCZOS),
        mask_image=mascara.resize((tw, th), Image.NEAREST),
        width=tw,
        height=th,
        num_inference_steps=pasos,
        guidance_scale=7.0,
        generator=torch.Generator("cpu").manual_seed(semilla),
    ).images[0].resize((w, h), Image.LANCZOS)
    suave = mascara.filter(ImageFilter.GaussianBlur(2))
    return Image.composite(r, img, suave)


def mascara_texto(crop, franja):
    """Letras blancas del título dentro de la franja (filas relativas)."""
    a = np.asarray(crop.convert("RGB"))
    hsv = cv2.cvtColor(a, cv2.COLOR_RGB2HSV)
    y0, y1 = franja
    m = np.zeros(a.shape[:2], np.uint8)
    zona = hsv[y0:y1]
    letras = ((zona[:, :, 2] > 175) & (zona[:, :, 1] < 90)).astype(np.uint8) * 255
    m[y0:y1] = letras
    m = cv2.dilate(m, np.ones((3, 3), np.uint8), iterations=3)
    # Rectángulo de seguridad alrededor del bloque de texto.
    ys, xs = np.where(m > 0)
    if len(xs):
        cv2.rectangle(m, (int(xs.min()) - 3, int(ys.min()) - 3), (int(xs.max()) + 3, int(ys.max()) + 3), 255, -1)
    return Image.fromarray(m)


def main():
    salida = sys.argv[1]
    os.makedirs(salida, exist_ok=True)
    torch.set_num_threads(os.cpu_count() or 4)
    up = ModelLoader().load_from_file(os.environ.get("ESRGAN", "RealESRGAN_x4plus.pth")).model.eval()
    # Interiores ya limpios (título borrado con relleno clásico de OpenCV,
    # que en estas franjas de fondo liso es más fiel que la IA): solo se
    # amplían ×4. Ver herramientas/referencia/limpios/.
    limpios = "herramientas/referencia/limpios"
    if os.environ.get("SOLO_AMPLIAR") and os.path.isdir(limpios):
        for f in sorted(os.listdir(limpios)):
            nombre = os.path.splitext(f)[0]
            grande = ampliar(up, Image.open(os.path.join(limpios, f)))
            grande.save(os.path.join(salida, f"esc_{nombre}.jpg"), quality=92, optimize=True, progressive=True)
            print(nombre, "->", grande.size, flush=True)
        return
    pipe = StableDiffusionInpaintPipeline.from_pretrained(
        os.environ.get("MODELO", "Lykon/dreamshaper-8-inpainting"), torch_dtype=torch.float32, safety_checker=None
    )
    pipe.set_progress_bar_config(disable=True)
    ref = Image.open(REF).convert("RGB")

    for nombre, (caja, (fy0, fy1), prompt) in CARPETAS.items():
        c = ref.crop(caja)
        m = mascara_texto(c, (fy0 - caja[1], fy1 - caja[1]))
        m.save(os.path.join(salida, f"mascara_{nombre}.png"))
        limpio = rellenar(pipe, c, m, prompt, lado_max=512)
        grande = ampliar(up, limpio)
        grande.save(os.path.join(salida, f"esc_{nombre}.jpg"), quality=92, optimize=True, progressive=True)
        print(nombre, c.size, "->", grande.size, flush=True)

    # Fondo: carpetas, marca, robot y plataforma borrados y reconstruidos.
    m = Image.new("L", ref.size, 0)
    a = np.array(m)
    for x0, y0, x1, y1 in BORRAR_FONDO:
        a[y0:y1, x0:x1] = 255
    m = Image.fromarray(a)
    fondo = rellenar(pipe, ref, m, FONDO_PROMPT, lado_max=1104, pasos=34, semilla=11)
    fondo.save(os.path.join(salida, "fondo_previo.jpg"), quality=90)
    grande = ampliar(up, fondo).resize((1408, 3040), Image.LANCZOS)
    grande.save(os.path.join(salida, "fondo_invernadero.jpg"), quality=88, optimize=True, progressive=True)
    print("fondo", grande.size, flush=True)


if __name__ == "__main__":
    main()
