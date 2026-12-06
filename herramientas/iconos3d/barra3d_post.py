"""Recorta cada render 3D a su contenido, lo centra en un cuadrado con margen,
lo reduce a 256 px (PNG con alfa) y crea un mosaico de revisión sobre fondo
oscuro (como la barra inferior)."""
import os
import sys

from PIL import Image, ImageDraw

origen, destino = sys.argv[1], sys.argv[2]
os.makedirs(destino, exist_ok=True)
nombres = ["inicio", "perfil", "informes", "suplementacion", "dietaActual", "misDietas", "evolucion", "compra"]
celdas = []
for n in nombres:
    p = os.path.join(origen, f"{n}.png")
    if not os.path.exists(p):
        print("falta", n)
        continue
    im = Image.open(p).convert("RGBA")
    caja = im.getchannel("A").point(lambda a: 255 if a > 6 else 0).getbbox()
    im = im.crop(caja)
    lado = int(max(im.size) * 1.04)
    lienzo = Image.new("RGBA", (lado, lado))
    lienzo.alpha_composite(im, ((lado - im.width) // 2, (lado - im.height) // 2))
    final = lienzo.resize((256, 256), Image.LANCZOS)
    final.save(os.path.join(destino, f"{n}.png"), optimize=True)
    celdas.append((n, final))
if celdas:
    m = Image.new("RGBA", (4 * 280, 2 * 300), (6, 27, 59, 255))
    d = ImageDraw.Draw(m)
    for i, (n, c) in enumerate(celdas):
        x, y = (i % 4) * 280 + 12, (i // 4) * 300 + 10
        m.alpha_composite(c, (x, y))
        d.text((x + 100, y + 262), n, fill=(255, 255, 255, 255))
    m.save(os.path.join(destino, "00_mosaico.png"))
