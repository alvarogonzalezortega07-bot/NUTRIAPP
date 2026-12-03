"""Imágenes de las carpetas de la portada generadas con IA (en CI).

Modelo de difusión de código abierto DreamShaper 8 (Stable Diffusion 1.5,
licencia CreativeML OpenRAIL-M, uso comercial permitido con sus
restricciones de uso) y ampliación ×4 con Real-ESRGAN (BSD-3). Todo se
ejecuta en la CPU del ejecutor de GitHub; nada de esto va dentro de la app,
solo las imágenes resultantes.

Cada escena se compone con el motivo en el centro y un entorno holográfico
alrededor, para que la app pueda recortarla a cualquier proporción de
carpeta (de 0,55 a 2:1) sin perder lo importante.

Uso: python generar.py <carpeta> <salida> [semillas]
"""
import os
import sys

import torch
from diffusers import DPMSolverMultistepScheduler, StableDiffusionPipeline
from PIL import Image, ImageDraw

ESTILO = (
    "futuristic holographic scene, artificial intelligence theme, glowing neon light, "
    "volumetric lighting, cinematic, ultra detailed, sharp focus, 3d render, octane render, "
    "photorealistic materials, dark deep blue background with soft glowing circuit lines and bokeh, "
    "centered composition, subject in the middle"
)
NEGATIVO = (
    "text, letters, words, watermark, logo, signature, caption, numbers, typography, ui text, "
    "blurry, lowres, jpeg artifacts, deformed, distorted, disfigured, ugly, duplicate, cropped, "
    "out of frame, frame, border, nsfw, woman, women, female, girl, breasts, feminine, lady"
)
ESCENAS = {
    "perfil": "a glowing transparent blue holographic male anatomy figure, muscular man body scan, "
              "standing on a round scanner platform, measuring rings of light around the body, floating "
              "holographic health data charts, cyan and blue light",
    "informes": "macro product shot of glass test tubes with red blood samples in a metal rack, next to "
                "a floating transparent holographic medical report sheet with a glowing heartbeat line and "
                "small charts, stethoscope, violet and purple neon light, laboratory",
    "suplementacion": "a glossy supplement bottle surrounded by shiny golden omega 3 softgel capsules, "
                      "vitamin pills and fresh green leaves on a reflective glass table, warm amber "
                      "and orange glow",
    "dietaActual": "a beautiful healthy mediterranean meal on a white plate, grilled salmon fillet, "
                   "sliced avocado, cherry tomatoes, quinoa and fresh green salad, food photography, "
                   "lime green holographic glow around the plate",
    "misDietas": "a colorful healthy salad bowl with vegetables, fork and knife in front of a floating "
                 "transparent holographic screen showing a weekly meal planner calendar grid with food "
                 "icons, magenta and pink neon light, product shot",
    "compra": "a chrome shopping cart full of fresh colorful vegetables and fruits, broccoli, red "
              "peppers, tomatoes, carrots, apples, futuristic supermarket, blue neon light",
    "evolucion": "a glowing 3d neon bar chart with five ascending bars and a big shiny upward arrow "
                 "made of light floating above a round glass platform, holographic progress infographic, "
                 "teal and turquoise neon light, still life, product render",
}


def ampliador():
    """Real-ESRGAN ×4 (spandrel carga los pesos oficiales)."""
    from spandrel import ModelLoader

    ruta = os.environ.get("ESRGAN", "RealESRGAN_x4plus.pth")
    return ModelLoader().load_from_file(ruta).model.eval()


def ampliar(modelo, img: Image.Image) -> Image.Image:
    import numpy as np

    x = torch.from_numpy(np.asarray(img.convert("RGB"), dtype="float32") / 255).permute(2, 0, 1)[None]
    with torch.inference_mode():
        y = modelo(x).clamp(0, 1)[0].permute(1, 2, 0).numpy()
    return Image.fromarray((y * 255).round().astype("uint8"))


def main():
    carpeta = sys.argv[1]
    solo = os.environ.get("SOLO", "")
    if solo and carpeta not in solo.split(","):
        print("omitida", carpeta)
        return
    salida = sys.argv[2]
    semillas = [int(s) for s in (sys.argv[3] if len(sys.argv) > 3 else "11,23,37,51").split(",")]
    os.makedirs(salida, exist_ok=True)
    torch.set_num_threads(os.cpu_count() or 4)
    pipe = StableDiffusionPipeline.from_pretrained(
        os.environ.get("MODELO", "Lykon/dreamshaper-8"), torch_dtype=torch.float32, safety_checker=None
    )
    pipe.scheduler = DPMSolverMultistepScheduler.from_config(
        pipe.scheduler.config, algorithm_type="dpmsolver++", solver_order=2, use_karras_sigmas=True,
        final_sigmas_type="zero",
    )
    pipe.set_progress_bar_config(disable=True)
    up = ampliador()
    lado = int(os.environ.get("LADO", "576"))
    pasos = int(os.environ.get("PASOS", "28"))
    hechas = []
    for s in semillas:
        g = torch.Generator("cpu").manual_seed(s)
        img = pipe(
            prompt=f"{ESCENAS[carpeta]}, {ESTILO}",
            negative_prompt=NEGATIVO + ("" if carpeta == "perfil" else ", people, person, woman, man, face, hands"),
            width=lado,
            height=lado,
            num_inference_steps=pasos,
            guidance_scale=7.0,
            generator=g,
        ).images[0]
        grande = ampliar(up, img).resize((1280, 1280), Image.LANCZOS)
        nombre = f"{carpeta}_{s}.jpg"
        grande.save(os.path.join(salida, nombre), quality=90, optimize=True, progressive=True)
        hechas.append((nombre, grande))
        print("hecha", nombre, flush=True)
    # Hoja de contactos para revisar.
    hoja = Image.new("RGB", (len(hechas) * 400, 430), (8, 14, 30))
    d = ImageDraw.Draw(hoja)
    for k, (n, im) in enumerate(hechas):
        hoja.paste(im.resize((390, 390)), (k * 400 + 5, 5))
        d.text((k * 400 + 10, 405), n, fill=(220, 240, 255))
    hoja.save(os.path.join(salida, f"00_{carpeta}.jpg"), quality=85)


if __name__ == "__main__":
    main()
