# Hoja de revisión: junta PNGs en una grilla ampliada (vecino más cercano).
# Uso: python hoja.py salida.png escala columnas archivo1 archivo2 ...
import sys
from PIL import Image
out, sc, cols, files = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4:]
ims = [Image.open(f).convert('RGBA') for f in files]
w = max(i.width for i in ims); h = max(i.height for i in ims)
rows = (len(ims) + cols - 1) // cols
sheet = Image.new('RGBA', (cols * w, rows * h), (96, 140, 80, 255))
for k, im in enumerate(ims):
    sheet.alpha_composite(im, ((k % cols) * w, (k // cols) * h))
sheet.resize((sheet.width * sc, sheet.height * sc), Image.NEAREST).save(out)
