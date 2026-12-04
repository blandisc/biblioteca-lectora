#!/usr/bin/env python3
"""Arma un grupo de N libros de una biblioteca de Calibre en otra carpeta, sin tocar el original.

Uso: armar-lote.py <biblioteca-calibre> <número-de-grupo (1, 2, …)> <destino> [--tamano 10]
Copia las carpetas de esos libros (con sus archivos, portada y metadata.opf) y un metadata.db
con solo esos libros, para traerlo con «Traer de Calibre» de Gabinete como lo haría una persona.
"""
import argparse, shutil, sqlite3, sys
from pathlib import Path

p = argparse.ArgumentParser()
p.add_argument("origen"); p.add_argument("grupo", type=int); p.add_argument("destino")
p.add_argument("--tamano", type=int, default=10)
p.add_argument("--inicio", type=int, help="libro desde el que empieza (0 = el más viejo); reemplaza al grupo")
a = p.parse_args()
src, dst = Path(a.origen), Path(a.destino)
if dst.exists():
    sys.exit(f"{dst} ya existe; bórralo o elige otro destino")
dst.mkdir(parents=True)

# Se lee una copia: el metadata.db de Calibre nunca se abre para escribir.
shutil.copy2(src / "metadata.db", dst / "metadata.db")
db = sqlite3.connect(dst / "metadata.db")
rows = db.execute("select id, path from books order by timestamp, id limit ? offset ?",
                  (a.tamano, a.inicio if a.inicio is not None else (a.grupo - 1) * a.tamano)).fetchall()
if not rows:
    sys.exit("No hay libros en ese grupo")
keep = [r[0] for r in rows]

# Los disparadores de Calibre llaman funciones que solo existen dentro de Calibre: en la copia se quitan.
for (name,) in db.execute("select name from sqlite_master where type='trigger'").fetchall():
    db.execute(f'drop trigger "{name}"')
marks = ",".join("?" * len(keep))
db.execute(f"delete from books where id not in ({marks})", keep)
for (table,) in db.execute("select name from sqlite_master where type='table' and name like 'books_%_link'").fetchall():
    db.execute(f"delete from {table} where book not in ({marks})", keep)
for table in ["data", "comments", "identifiers"]:
    db.execute(f"delete from {table} where book not in ({marks})", keep)
db.commit(); db.execute("vacuum"); db.close()

for _, path in rows:
    # Una carpeta que Calibre menciona pero no está: el libro llega sin archivo y se avisa, el lote sigue.
    if not (src / path).is_dir():
        print(f"falta la carpeta {path}", file=sys.stderr); continue
    shutil.copytree(src / path, dst / path)   # leerlo obliga a Google Drive a bajarlo
print(f"Grupo {a.grupo}: libros {keep[0]}–{keep[-1]} ({len(keep)}) en {dst}")
