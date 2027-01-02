#!/bin/sh
# Exporta la versión web (sin hilos, para poder abrirla en cualquier hosting) en ../web.
# El paquete del juego se renombra a juego.wasm porque el hosting de claude.ai no sirve la extensión .pck.
set -e
cd "$(dirname "$0")"
godot --headless --editor --quit --path .
mkdir -p ../web
godot --headless --path . --export-release "Web" ../web/index.html
cd ../web
# nombre distinto en cada versión: así el celular no puede seguir usando el paquete viejo guardado
PAQ="juego-$(date +%s).wasm"
rm -f juego*.wasm
mv index.pck "$PAQ"
export PAQ
python3 - <<'PY'
import re
p = 'index.html'; s = open(p).read()
import os
paq = os.environ["PAQ"]
s = re.sub(r'"fileSizes":\{"index\.pck"', '"fileSizes":{"%s"' % paq, s)
s = s.replace('GODOT_CONFIG = {', 'GODOT_CONFIG = {"mainPack":"%s",' % paq, 1)
s = re.sub(r'<title>.*?</title>', '<title>Ánima prueba 6</title><meta name="claude:search" content="Prueba 6 de Ánima en Godot: Villa Musgo jugable, galería de ataques y desfile de ánimas">', s, 1)
open(p, 'w').write(s)
PY
echo "listo: web/"
