"""Resume la comparación por página y estima la variación al cambiar de títulos."""
import argparse
import csv
import random
from collections import defaultdict
from pathlib import Path


def diferencia(titulos):
    referencia, antes, ahora, aciertos_antes, aciertos_ahora = map(sum, zip(*titulos))
    return 200 * (aciertos_ahora / (ahora + referencia) - aciertos_antes / (antes + referencia))


def resumir(filas, version):
    por_obra = defaultdict(list)
    cambios = []
    revisar = []
    for fila in filas:
        if not fila["referencia"]:
            continue
        datos = [int(fila[k]) for k in ("referencia", f"pasos_{version-1}", f"pasos_{version}", f"coinciden_{version-1}", f"coinciden_{version}")]
        por_obra[fila["obra"]].append(datos)
        cambios.append(diferencia([datos]))
        _, previos, actuales, aciertos_previos, aciertos = datos
        adicionales = (actuales - aciertos) - (previos - aciertos_previos)
        if adicionales > 0 and cambios[-1] >= 0:
            revisar.append((fila["obra"], fila["hoja"], adicionales))
    if not cambios:
        return
    titulos = [list(map(sum, zip(*paginas))) for paginas in por_obra.values()]
    cantidad, antes, ahora, aciertos_antes, aciertos_ahora = map(sum, zip(*titulos))
    print(f"{len(titulos)} obras, {len(cambios)} páginas anotadas, {cantidad} viñetas")
    for version, pasos, aciertos in [(version - 1, antes, aciertos_antes), (version, ahora, aciertos_ahora)]:
        print(f"v{version} · {aciertos} coincidencias, {pasos - aciertos} sin pareja, precisión {100 * aciertos / pasos:.2f}, cobertura {100 * aciertos / cantidad:.2f}, F1 {200 * aciertos / (cantidad + pasos):.2f}")
    print(f"Páginas con mejora {sum(x > 0 for x in cambios)}, con retroceso {sum(x < 0 for x in cambios)}")
    for obra, hoja, extra in revisar:
        print(f"Revisar {obra} · {hoja} · pasos sin pareja +{extra} aunque el F1 se mantiene o sube")
    azar = random.Random(11)
    muestras = sorted(diferencia(azar.choices(titulos, k=len(titulos))) for _ in range(10000))
    print(f"Cambio en puntos {diferencia(titulos):+.2f} · intervalo exploratorio del 95 % [{muestras[249]:+.2f}, {muestras[9749]:+.2f}]")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("version", type=int, choices=(11, 12), nargs="?", default=11)
    version = parser.parse_args().version
    grupos = defaultdict(list)
    with Path(__file__).resolve().parents[1].joinpath(f"Detector-{version}.tsv").open(encoding="utf-8") as archivo:
        for fila in csv.DictReader(archivo, delimiter="\t"):
            grupos[fila["muestra"]].append(fila)
    for muestra, filas in grupos.items():
        print(f"{muestra} · {len(filas)} páginas procesadas")
        resumir(filas, version)
