#!/bin/zsh
# Trae la biblioteca de Calibre a Gabinete lote por lote, sin pantalla (Gabinete Debug de la Mac).
# Uso: scripts/calibre-lotes/migrar-todo.sh <desde-libro> [tamaño]   (ej. 220 25; 0 = el más viejo)
# Por lote: arma <tamaño> libros (10 si no lo dices) (del más viejo al más nuevo), los trae, espera a que suban a iCloud,
# los suelta de la Mac y borra el lote. Bitácora: /tmp/calibre-lotes.log
set -u
CALIBRE="${CALIBRE:-$HOME/Library/CloudStorage/GoogleDrive-fernando.irachetag@gmail.com/My Drive/Libros y Artículos de Importancia/Biblioteca Calibre}"
APP=/tmp/dd-gabinete-mac/Build/Products/Debug/Gabinete.app
TMP=$HOME/Library/Containers/mx.iracheta.gabinete/Data/tmp
LIB="$HOME/Library/Mobile Documents/iCloud~mx~iracheta~gabinete/Documents/Biblioteca"
LOG=/tmp/calibre-lotes.log
HERE=${0:A:h}

SIZE=${2:-10}
for start in $(seq $1 $SIZE 5000); do
  n="desde $start"
  dir=$TMP/calibre-lote-$start
  rm -rf "$dir"
  out=$(python3 "$HERE/armar-lote.py" "$CALIBRE" 1 "$dir" --inicio $start --tamano $SIZE 2>&1 >/dev/null)
  if [ ! -f "$dir/metadata.db" ] || echo "$out" | grep -q "No hay libros"; then echo "lote $n: se detuvo: ${out:-no hay más libros}" >> $LOG; break; fi
  [ -n "$out" ] && echo "lote $n: $out" >> $LOG
  ids=($(sqlite3 "$dir/metadata.db" "select id from books"))
  # Si la biblioteca no había cargado, la app no trae nada: se reintenta hasta 3 veces.
  for try in 1 2 3; do
    rm -f "$dir/informe.txt"
    open -g -W "$APP" --args -calibre.autoimport "$dir"
    grep -q '^error' "$dir/informe.txt" 2>/dev/null || break
    echo "lote $n: intento $try $(tr '\n' ' ' < "$dir/informe.txt")" >> $LOG
  done
  echo "lote $n: $(tr '\n' ' ' < "$dir/informe.txt" 2>/dev/null || echo SIN INFORME)" >> $LOG
  # Esperar subida y soltar (Spotlight a veces lo tiene abierto unos minutos).
  for round in $(seq 1 40); do
    left=0
    for id in $ids; do
      for f in "$LIB"/*/*"($id)"/*(.N); do
        case "$f" in *.opf|*.jpg) continue;; esac
        ls -lO "$f" | grep -q dataless && continue
        brctl evict "$f" >/dev/null 2>&1
        ls -lO "$f" | grep -q dataless || left=$((left+1))
      done
    done
    [ $left = 0 ] && break
    sleep 30
  done
  echo "lote $n: sin soltar $left" >> $LOG
  rm -rf "$dir"
done
echo "fin $(date)" >> $LOG
