"""Mosaico de revisión: cada icono sobre el recuadro de color de su apartado."""
import os
import sys

from PIL import Image, ImageDraw

carpeta, salida = sys.argv[1], sys.argv[2]
colores = {
    "inicio": ("#7BE0A0", "#2E9E6B"), "perfil": ("#3DDC84", "#11A35A"),
    "informes": ("#5AA8FF", "#2F46D6"), "dietaActual": ("#FF9F6E", "#E8562C"),
    "misDietas": ("#FFC24D", "#E08A00"), "suplementacion": ("#C59BFF", "#7B2FF7"),
    "evolucion": ("#4FD8D0", "#0E8E9E"), "escaner": ("#FF7FA8", "#D43A6E"),
    "compra": ("#FFC56B", "#E5891A"),
}
celdas = []
for n, (a, b) in colores.items():
    p = os.path.join(carpeta, f"{n}.png")
    if not os.path.exists(p):
        continue
    fondo = Image.new("RGBA", (300, 300))
    d = ImageDraw.Draw(fondo)
    ca, cb = (tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in (a, b))
    for y in range(300):
        t = y / 299
        d.line([(0, y), (300, y)], fill=tuple(int(ca[k] + (cb[k] - ca[k]) * t) for k in range(3)) + (255,))
    ic = Image.open(p).convert("RGBA").resize((250, 250), Image.LANCZOS)
    fondo.alpha_composite(ic, (25, 25))
    celdas.append(fondo)
if celdas:
    w = 3
    m = Image.new("RGBA", (300 * w, 300 * ((len(celdas) + w - 1) // w)), (255, 255, 255, 255))
    for i, c in enumerate(celdas):
        m.alpha_composite(c, ((i % w) * 300, (i // w) * 300))
    m.save(salida)
