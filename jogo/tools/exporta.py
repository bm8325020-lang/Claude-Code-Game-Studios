#!/usr/bin/env python3
# Gera o export_presets.cfg (fica fora do git) do Android. Uso: python3 tools/exporta.py <código> <versão>
#   depois: $G --headless --path . --export-release "Android" z.apk ; zipalign ; apksigner (ver CLAUDE.md)
# Fica de fora do pacote: testes, ferramentas, fontes brutas, prédios da cidade antiga que o mapa não usa e clipes do
# Mixamo que nenhum script cita.
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
codigo, versao = sys.argv[1], sys.argv[2]
scripts = "".join(open(f, encoding="utf8").read() for f in glob.glob("scripts/*.gd"))
mapa = open("assets/mapa/cidade.json", encoding="utf8").read()


def nome(f):
    return os.path.basename(f).rsplit(".", 1)[0]


fora = ["tests/*", "tools/*", "*.md", "assets/mundo/brutos/*"]
fora += [f for f in sorted(glob.glob("assets/mixamo/**/*.fbx", recursive=True)) if nome(f) not in scripts]
predios = r"^(casa_|apto_|sobrado_|barraco_|loja_|predio_)"
for f in sorted(glob.glob("assets/ruinas/*.glb")):
    if re.match(predios, nome(f)) and '"%s"' % nome(f) not in mapa and nome(f) not in scripts:
        fora.append(f)
        fora += sorted(glob.glob("assets/ruinas/%s_*.webp" % nome(f)) + glob.glob("assets/ruinas/%s_*.png" % nome(f)))
fora = ",".join(dict.fromkeys(fora))

COMUM = """[preset.{n}]

name="{nome}"
platform="{plat}"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.json,*.txt"
exclude_filter="{fora}"
export_path=""
script_export_mode=2

[preset.{n}.options]

"""
texto = COMUM.format(n=0, nome="Android", plat="Android", fora=fora) + f"""gradle_build/use_gradle_build=false
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
version/code={codigo}
version/name="{versao}"
package/unique_name="com.deaddistrict.jogo"
package/name="Dead District"
package/signed=false
package/app_category=2
launcher_icons/main_192x192="res://assets/ui/icone.png"
screen/immersive_mode=true
permissions/internet=true
permissions/access_network_state=true
permissions/access_wifi_state=true
permissions/change_wifi_multicast_state=true
permissions/vibrate=true

"""
open("export_presets.cfg", "w", encoding="utf8").write(texto)
print("export_presets.cfg pronto;", fora.count(",") + 1, "filtros fora")
